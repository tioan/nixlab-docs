# Mesh flows

Every flow the NetBird policies allow (`terraform/netbird/`, default deny), and how each one is protected now that the mesh itself is post-quantum only in part: WireGuard's handshake is X25519 only, Rosenpass is deprecated, and NetBird's successor, a hybrid X25519 + ML-KEM-1024 pre-shared key (NetBird 0.85), runs only on some peers so far. Background: [Post-quantum cryptography](../explanation/post-quantum.md#mesh).

!!! note "Example data"
    This page shows the structure of the inventory with invented hosts, services and ports. The lab's real list (host names, ports, the exact state of each flow) is kept on the private version of these docs only.

States: **done** – PQ hybrid one layer up, checked; **in progress** – change merged or being deployed; **planned** – not started; **accepted** – stays as it is, with the reason given.

| | Source → target | Port | Protocol | Carries | Sensitivity | State |
| --- | --- | --- | --- | --- | --- | --- |
| A | reverse proxy (`proxy`) → `apps`: document archive 8100, bookmarks 8101, read-later 8102, inventory 8103; `media`: photo library 8104 | see target | HTTP (backend of the mesh reverse proxy) → TLS 1.3 | documents, photos, session cookies | high | **done**: TLS 1.3 between proxy and backend, self-signed certificate per host; the proxy dials the mesh address and does not verify it, WireGuard authenticates the peer |
| B | every host → metrics ingest on `metrics` | 8200 → 8201 | HTTP with basic auth → TLS 1.3 | metrics, journals, the basic-auth passwords | high | **done**: TLS 1.3 listener with `X25519MLKEM768` and a P-384 certificate checked; senders switched; the plain port is closed |
| C | time-series database on `metrics` → home automation `hub` | 8300 | HTTP with a long-lived token | home automation states | medium | **done**: NetBird's ML-KEM PSK (hybrid X25519 + ML-KEM-1024) on the pair `metrics` ↔ `hub`, permissive, with a per-peer metric and an alert on a silent fallback to classic WireGuard; later TLS on the hub itself as a second layer |
| D | alert manager on `metrics` → `hub` webhook | 8300 | HTTP | alert texts (critical alerts only), the webhook ID | low | **done**, like C: same pair, same PSK |
| E | `hub`, router → DNS-01 proxy on `metrics` | 8400 | HTTPS with basic auth | DNS-01 challenge requests, the basic-auth password | medium | **done**, server and both clients: the DNS-01 proxy serves TLS 1.3 itself with `X25519MLKEM768` and a verified certificate; the router's ACME client uses curl built against OpenSSL 3.5 (not the router's default mbedTLS, which has no ML-KEM) and negotiates `X25519MLKEM768`, checked on the wire; the hub's ACME app uses a Go library whose defaults offer it, checked with the app's own image against a local test server |
| F | admin workstation → `hub` automation API | 8500 | HTTP | home automation actions | medium | **accepted**: only from the admin workstation |
| G | admin → dashboards on a remote site's collector | 3000 | HTTP | dashboards, login | medium | **accepted** until the collector has a certificate |
| H | admin → setup page of a test device | 8600 | HTTP | device setup | low | **accepted** |
| I | `hub` → MQTT broker at a remote site | 1883 | MQTT without TLS | sensor values | low | **accepted** |
| J | `metrics` → port-80 probes | 80 | HTTP | redirects to HTTPS only | none | **accepted** |
| K | devices → SMB on `apps` and `backup` | 445 | SMB3, encryption enforced | files | high | **accepted**: the session key comes from NTLMv2, not from X25519; a recorded NTLMv2 response can be cracked offline only if the password is weak |
| L | `hub` → ESPHome API of a device | 6053 | Noise with a pre-shared key | device state and commands | low | **accepted**: the key does not depend on X25519 |
| M | routes into the home and site networks, exit nodes | – | user traffic, mostly TLS | whatever the user sends | varies | **accepted**: no worse than without the mesh |

## Already post-quantum

- SSH everywhere: hybrid key exchange only (`mlkem768x25519-sha256`, `sntrup761x25519-sha512`).
- The web fronts on 443, the NetBird relay and signal, MQTT over TLS: TLS 1.3 with `X25519MLKEM768`.
- Object storage, the identity provider and the Nix cache use public TLS, not the mesh.
- WireGuard itself between `apps`, `backup`, `metrics` and `hub`: NetBird's ML-KEM pre-shared key, permissive. Every flow between these peers is covered at the WireGuard layer as well.

## Order

1. Home automation (C, D): later TLS on the hub as a second layer; the ML-KEM PSK is in place.

Next: [Secrets & keys](../../secrets/index.md).
