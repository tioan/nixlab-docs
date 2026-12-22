# Texte mit dem eigenen LanguageTool-Server prüfen

LanguageTool prüft Grammatik und Stil auf Deutsch und Englisch. Das Lab betreibt einen eigenen Server auf ursalia, damit die Editoren und die Browser-Erweiterung auf den Macs keinen Text an den öffentlichen LanguageTool-Dienst schicken (admin/nixlab#1559). Diese Seite sagt, wie du die Clients darauf zeigst, was der Server nicht kann und wie er überwacht wird.

## Adressen

| Name | Verwendung |
| --- | --- |
| `https://languagetool.homelab.example` | der Name, den die Doku verwendet |
| `https://lt.homelab.example` | kürzerer zweiter Name desselben Servers |

Beide Namen gibt es nur im NetBird-Mesh (kein öffentlicher Eintrag, nginx antwortet allen anderen mit 403). Der Mac muss ein Mesh-Peer sein, nimm also gusto oder einen Mac mit laufendem NetBird. Die API hat keinen Login: Das Mesh ist die Zugangskontrolle.

Test von einem Mesh-Peer:

```bash
curl -s --data 'language=de-DE&text=Das ist ein Tset.' https://languagetool.homelab.example/v2/check
```

Die Antwort ist JSON mit einem Treffer für „Tset“.

## Editoren (LTeX+)

LTeX+ spricht über `ltex.languageToolHttpServerUri` mit einem LanguageTool-Server. Gib die Basisadresse an, ohne `/v2`.

VS Code, in `settings.json`:

```json
{
  "ltex.languageToolHttpServerUri": "https://languagetool.homelab.example"
}
```

Zed, in `settings.json`, beim LTeX+-Sprachserver (`ltex-ls-plus`):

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

Heißt der Sprachserver in deiner Zed-Erweiterung für LTeX+ anders, nimm den Namen unter `lsp`, den die Erweiterung anlegt. Ohne NetBird bekommt LTeX+ keine Antwort und meldet einen Fehler; auf den öffentlichen Dienst fällt es nicht zurück.

## Browser-Erweiterung

In der LanguageTool-Erweiterung (Chrome, Firefox, Safari): Einstellungen, Erweiterte Einstellungen, die Option für einen lokalen oder anderen Server einschalten und `https://languagetool.homelab.example/v2` eintragen. Der Server lässt jeden Origin zu (CORS), also funktioniert der Origin der Erweiterung. Die Bezeichnung im Menü unterscheidet sich je nach Version („Local server“, „Other server“).

## Was der Server nicht kann

- **n-Gramme**: Die Daten für bessere Erkennung verwechselter Wörter sind nicht geladen. nixpkgs hat dafür noch keine Option ([NixOS/nixpkgs#530324](https://github.com/NixOS/nixpkgs/issues/530324)). Die Daten sind einige GB je Sprache groß; ursalia hat den Platz, es kann also folgen, sobald es eine Option oder einen Abruf gibt.
- **Wortliste**: Der Server kann über nixpkgs keine eigene Wortliste laden ([NixOS/nixpkgs#217318](https://github.com/NixOS/nixpkgs/issues/217318)). Die Liste bleibt in den Clients: die Wörterbuch-Einstellung von LTeX+ und das eigene Wörterbuch der Erweiterung.
- **Version**: nixpkgs liefert LanguageTool 6.6, Upstream steht bei 6.8. Die Pin-Überwachung (`services.pinnedReleases`) löst `PinnedPackageNewerRelease` aus, sobald Upstream eine Woche voraus ist.

## Wo was liegt und wie es überwacht wird

| Was | Wo |
| --- | --- |
| Host-Teil: Dienst, Heap-Grenze (2 GB), nginx-Namen, Prüfung, Pin-Überwachung | `hosts/ursalia/languagetool.nix` |
| Mesh-DNS-Zonen, Zertifikatsnamen | `lib/host-roles.json`, `terraform/desec-tokens/acme-names.json` (`just host-roles`, `just desec-names`) |
| Prüfung | lokale Prüfung von `/v2/languages` auf ursalia, Dashboard Homelab / Public endpoints (Abschnitt für lokale Prüfungen) |
| Alarm | `LocalProbeDown`, kritisch nach 5 Minuten ohne erfolgreiche Prüfung |

Der Dienst lauscht nur auf `127.0.0.1:8160`. Speicher: Der JVM-Heap ist auf 2 GB begrenzt. Hängt der Dienst, genügt ein Neustart von `languagetool.service`; er hat keinen Zustand.
