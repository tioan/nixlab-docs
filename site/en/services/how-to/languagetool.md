# Check text with the own LanguageTool server

LanguageTool checks grammar and style in German and English. The lab runs its own server on ursalia, so the editors and the browser extension on the Macs need not send text to the public LanguageTool service (admin/nixlab#1559). This page says how to point the clients at it, what the server does not do, and how it is watched.

## Addresses

| Name | Use |
| --- | --- |
| `https://languagetool.homelab.example` | the name the docs use |
| `https://lt.homelab.example` | shorter second name of the same server |

Both names exist only inside the NetBird mesh (no public record, nginx answers 403 to everyone else). The Mac must be a mesh peer, so use gusto or a Mac with NetBird running. The API has no login: the mesh is the access control.

Test from a mesh peer:

```bash
curl -s --data 'language=de-DE&text=Das ist ein Tset.' https://languagetool.homelab.example/v2/check
```

The answer is JSON with a match for "Tset".

## Editors (LTeX+)

LTeX+ talks to a LanguageTool server through `ltex.languageToolHttpServerUri`. Give the base address, without `/v2`.

VS Code, in `settings.json`:

```json
{
  "ltex.languageToolHttpServerUri": "https://languagetool.homelab.example"
}
```

Zed, in `settings.json`, under the LTeX+ language server (`ltex-ls-plus`):

```json
{
  "lsp": {
    "ltex-ls-plus": {
      "settings": {
        "ltex": {
          "languageToolHttpServerUri": "https://languagetool.homelab.example"
        }
      }
    }
  }
}
```

If the server name in your Zed LTeX+ extension differs, use the name under `lsp` that the extension registers. Without NetBird, LTeX+ gets no answer and reports an error; it does not fall back to the public service.

## Browser extension

In the LanguageTool extension (Chrome, Firefox, Safari): Settings, Advanced settings, turn on the option for a local or other server, and enter `https://languagetool.homelab.example/v2`. The server allows any origin (CORS), so the extension's own origin works. The menu label differs between versions ("Local server", "Other server").

## What the server does not do

- **n-grams**: the data for better detection of confused words is not loaded. nixpkgs has no option for it yet ([NixOS/nixpkgs#530324](https://github.com/NixOS/nixpkgs/issues/530324)). The data is several GB per language; ursalia has the room, so it can follow once there is an option or a fetch.
- **Word list**: the server cannot load a custom word list through nixpkgs ([NixOS/nixpkgs#217318](https://github.com/NixOS/nixpkgs/issues/217318)). The list stays in the clients: the LTeX+ dictionary setting and the extension's own dictionary.
- **Version**: nixpkgs ships LanguageTool 6.6, upstream is at 6.8. The pin watch (`services.pinnedReleases`) raises `PinnedPackageNewerRelease` once upstream has been ahead for a week.

## Where things are and how it is watched

| What | Where |
| --- | --- |
| Host part: unit, heap cap (2 GB), nginx names, probe, pin watch | `hosts/ursalia/languagetool.nix` |
| Mesh DNS zones, certificate names | `lib/host-roles.json`, `terraform/desec-tokens/acme-names.json` (`just host-roles`, `just desec-names`) |
| Probe | local probe of `/v2/languages` on ursalia, dashboard Homelab / Public endpoints (section for local probes) |
| Alert | `LocalProbeDown`, critical after 5 minutes without a successful probe |

The unit listens on `127.0.0.1:8160` only. Memory: the JVM heap is capped at 2 GB. A restart of `languagetool.service` is all a hang needs; there is no state.
