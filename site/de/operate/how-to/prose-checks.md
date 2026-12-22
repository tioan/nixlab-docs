# Textprüfungen

Die Seiten unter `docs/site` und die Blog-Entwürfe unter `docs/blog-drafts` durchlaufen zwei Textprüfungen, beide offline: Vale blockiert klare Verstöße gegen die Hausregeln, LanguageTool gibt Hinweise zu Grammatik und Rechtschreibung. Nichts geht an einen Drittdienst.

## Was blockiert { #blocks }

Der Flake-Check `prose-style` lässt [Vale](https://vale.sh/) über das Markdown unter `docs/site` und `docs/blog-drafts` laufen. `just merge` baut ihn auf dem Merge-Ergebnis, ein Verstoß stoppt den Merge vor dem Push.

```sh
nix build .#checks.$(nix config show system).prose-style
```

Vale überspringt Frontmatter, Codeblöcke, Code-Spans und URLs. Die Hausregeln liegen in `docs/prose/vale/` (`.vale.ini` und `styles/Lab/*.yml`) und hängen von nichts anderem im Repo ab, ein anderes Repo kann sie unverändert übernehmen.

Aktuelle Regel: „Hackspace“ und „Makespace“ schreiben, nie `Hackerspace`, `Makerspace` oder `Hacker/Maker`. Die Meldung nennt Datei und Zeile und schlägt den Ersatz vor, mitten im Satz klein.

## Was Hinweis ist { #advice }

`just prose` startet `ltex-cli-plus` (LanguageTool) und gibt Hinweise aus. Sie lassen den Aufruf nie scheitern. Die Sprache folgt dem Pfad: `/en/` wird als `en-US` geprüft, `/de/` als `de-DE`.

```sh
just prose                              # gegenüber origin/main geänderte Seiten
just prose docs/site/de/operate/how-to/hotfix.md
```

`just merge` gibt dieselben Hinweise für die Dateien des Branches aus und läuft weiter. Zwischengespeicherte Daten liegen unter `$XDG_CACHE_HOME/ltex`.

Regeln, die auf diesen Seiten nur falsche Treffer lieferten, sind in `docs/prose/prose.sh` abgeschaltet (`UPPERCASE_SENTENCE_START`, `PREPOSITION_VERB`, `ZWISCHEN_BISSTRICH`, `LEERZEICHEN_NACH_VOR_ANFUEHRUNGSZEICHEN`, `DE_CASE`). Attributlisten an Überschriften wie `{ #id }` werden vor der Prüfung entfernt.

## Wort ergänzen { #word }

Eine Wortliste speist die Prüfung. Host-, Provider- und Dienstnamen kommen aus `inventory.json` (mit dem deutschen Genitiv-`s`, etwa `ursalias`). Produkt- und Projektnamen gehören in `docs/prose/words.txt`, eines pro Zeile.

## Regel ergänzen { #rule }

1. Lege eine Datei `docs/prose/vale/styles/Lab/<Name>.yml` an. Eine `substitution`-Regel mit `level: error` blockiert.
2. Schreibe eine Testzeile in eine Docs-Seite, starte die Prüfung und bestätige, dass sie mit Datei und Zeile scheitert.
3. Entferne die Testzeile und behebe echte Treffer im selben Pull Request.

Nur Regeln ohne falsche Treffer bekommen `level: error`. Was unsicher ist, gehört in den Hinweisteil.
