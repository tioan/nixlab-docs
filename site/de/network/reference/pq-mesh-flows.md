# Mesh-Flüsse

Jeder Fluss, den die NetBird-Policies erlauben (`terraform/netbird/`, standardmäßig gesperrt), und wie er geschützt ist, nun da das Mesh selbst nur zum Teil post-quanten-sicher ist: Der Handshake von WireGuard kennt nur X25519, Rosenpass ist abgekündigt, und NetBirds Nachfolger, ein hybrider Pre-Shared Key aus X25519 + ML-KEM-1024 (NetBird 0.85), läuft bisher nur auf einigen Peers. Hintergrund: [Post-Quanten-Kryptografie](../explanation/post-quantum.md#mesh).

!!! note "Beispieldaten"
    Diese Seite zeigt den Aufbau der Bestandsaufnahme mit erfundenen Hosts, Diensten und Ports. Die echte Liste des Labs (Hostnamen, Ports, genauer Stand jedes Flusses) steht nur in der privaten Fassung dieser Doku.

Stände: **erledigt** – PQ-Hybrid eine Schicht höher, geprüft; **in Arbeit** – Änderung gemergt oder im Deploy; **geplant** – nicht begonnen; **akzeptiert** – bleibt so, mit Begründung.

| | Quelle → Ziel | Port | Protokoll | Trägt | Sensibilität | Stand |
| --- | --- | --- | --- | --- | --- | --- |
| A | Reverse Proxy (`proxy`) → `apps`: Dokumentenarchiv 8100, Lesezeichen 8101, Später-lesen 8102, Inventar 8103; `media`: Fotobibliothek 8104 | siehe Ziel | HTTP (Backend des Mesh-Reverse-Proxy) → TLS 1.3 | Dokumente, Fotos, Sitzungs-Cookies | hoch | **erledigt**: TLS 1.3 zwischen Proxy und Backend, selbst signiertes Zertifikat pro Host; der Proxy wählt die Mesh-Adresse an und prüft es nicht, WireGuard authentifiziert den Peer |
| B | alle Hosts → Metrik-Ingest auf `metrics` | 8200 → 8201 | HTTP mit Basic Auth → TLS 1.3 | Metriken, Journale, die Basic-Auth-Passwörter | hoch | **erledigt**: TLS-1.3-Listener mit `X25519MLKEM768` und P-384-Zertifikat geprüft; Absender umgestellt; der Klartext-Port ist geschlossen |
| C | Zeitreihendatenbank auf `metrics` → Hausautomation `hub` | 8300 | HTTP mit Long-Lived-Token | Zustände der Hausautomation | mittel | **erledigt**: NetBirds ML-KEM-PSK (hybrid X25519 + ML-KEM-1024) auf dem Paar `metrics` ↔ `hub`, Modus permissive, mit Metrik pro Peer und Alarm bei stillem Rückfall auf klassisches WireGuard; später TLS am Hub selbst als zweite Schicht |
| D | Alertmanager auf `metrics` → Webhook des `hub` | 8300 | HTTP | Alarmtexte (nur kritische), die Webhook-ID | niedrig | **erledigt**, wie C: dasselbe Paar, derselbe PSK |
| E | `hub`, Router → DNS-01-Proxy auf `metrics` | 8400 | HTTPS mit Basic Auth | DNS-01-Anfragen, das Basic-Auth-Passwort | mittel | **erledigt**, Server und beide Clients: der DNS-01-Proxy spricht selbst TLS 1.3 mit `X25519MLKEM768` und geprüftem Zertifikat; der ACME-Client des Routers nutzt curl gegen OpenSSL 3.5 (nicht das Router-Standard-mbedTLS, das kein ML-KEM kann) und handelt `X25519MLKEM768` aus, auf der Leitung geprüft; die ACME-App des Hubs nutzt eine Go-Bibliothek, deren Voreinstellung es anbietet, mit dem Image der App gegen einen lokalen Testserver geprüft |
| F | Admin-Rechner → Automations-API des `hub` | 8500 | HTTP | Aktionen der Hausautomation | mittel | **akzeptiert**: nur vom Admin-Rechner |
| G | Admin → Dashboards am Collector eines entfernten Standorts | 3000 | HTTP | Dashboards, Login | mittel | **akzeptiert**, bis der Collector ein Zertifikat hat |
| H | Admin → Einrichtungsseite eines Testgeräts | 8600 | HTTP | Geräteeinrichtung | niedrig | **akzeptiert** |
| I | `hub` → MQTT-Broker an einem entfernten Standort | 1883 | MQTT ohne TLS | Sensorwerte | niedrig | **akzeptiert** |
| J | `metrics` → Port-80-Proben | 80 | HTTP | nur Weiterleitungen auf HTTPS | keine | **akzeptiert** |
| K | Geräte → SMB auf `apps` und `backup` | 445 | SMB3, Verschlüsselung erzwungen | Dateien | hoch | **akzeptiert**: Der Sitzungsschlüssel kommt aus NTLMv2, nicht aus X25519; eine mitgeschnittene NTLMv2-Antwort lässt sich offline nur bei einem schwachen Passwort knacken |
| L | `hub` → ESPHome-API eines Geräts | 6053 | Noise mit vorab verteiltem Schlüssel | Gerätezustand und Befehle | niedrig | **akzeptiert**: Der Schlüssel hängt nicht an X25519 |
| M | Routen ins Heim- und Standortnetz, Exit-Nodes | – | Nutzerverkehr, meist TLS | was der Nutzer sendet | unterschiedlich | **akzeptiert**: nicht schlechter als ohne Mesh |

## Schon post-quanten-sicher

- SSH überall: nur hybrider Schlüsseltausch (`mlkem768x25519-sha256`, `sntrup761x25519-sha512`).
- Die Web-Fronts auf 443, Relay und Signal von NetBird, MQTT über TLS: TLS 1.3 mit `X25519MLKEM768`.
- Objektspeicher, Identity Provider und Nix-Cache laufen über öffentliches TLS, nicht übers Mesh.
- WireGuard selbst zwischen `apps`, `backup`, `metrics` und `hub`: NetBirds ML-KEM-Pre-Shared-Key, permissive. Jeder Fluss zwischen diesen Peers ist damit auch auf der WireGuard-Schicht geschützt.

## Reihenfolge

1. Hausautomation (C, D): später TLS am Hub als zweite Schicht; der ML-KEM-PSK ist aktiv.

Weiter mit: [Secrets & Schlüssel](../../secrets/index.md).
