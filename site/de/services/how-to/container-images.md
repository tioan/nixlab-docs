# Container-Image aktualisieren

Die wenigen Dienste, die als Podman-Container laufen (auf ursalia: Bambuddy, HealthLog, Mail-Archiver, miniflux-ai, ph-intercept, Vaultwarden, der ESPHome-Builder; auf grammi: Intruvia), ziehen ihre Images per Digest, nicht per Tag. Ein Tag wie `latest` oder `1.3.1` ist das, was die Registry heute dafür hält; ein Digest ist der Inhalt selbst, so wie der Hash eines Fetchers in Nix. Nichts aktualisiert sich von selbst: kein `podman auto-update` und kein Auto-Update-Label. [`modules/container-pins.nix`](https://github.com/tioan/nixlab-docs/blob/main/modules/container-pins.nix) lässt einen Host mit einem davon nicht auswerten (admin/nixlab#305).

## Wo die Pins liegen

`hosts/<host>/container-images.json`, ein Eintrag je Container:

```json
"healthlog": {
  "image": "ghcr.io/mbombeck/healthlog",
  "tag": "v1.47.6",
  "digest": "sha256:2f88…",
  "source": "https://github.com/MBombeck/HealthLog"
}
```

`tag` sagt nur, von welchem Tag der Digest gelesen wurde. Gezogen wird `image@digest`. In `source` sucht der Version-Check nach Releases.

## Wie eine neue Version auffällt

Der wöchentliche Version-Check auf zorlock führt jeden Pin als Ziel der Art `container`, mit dem Tag als gepinnter Version, und vergleicht ihn mit dem neuesten stabilen GitHub-Release von `source`. Ein neueres Release erscheint dort als `update`, mit Release Notes.

Jeder Pin mit einer GitHub-`source` wird außerdem von [`modules/pinned-releases.nix`](https://github.com/tioan/nixlab-docs/blob/main/modules/pinned-releases.nix) als `container-<name>` beobachtet: Ist ein neueres stabiles Release seit einer Woche draußen, schlägt `PinnedPackageNewerRelease` an ([#553](https://github.com/admin/nixlab/issues/553)). Einmal täglich vergleicht dasselbe Modul (Writer `pinned-advisories`) den Tag außerdem mit den veröffentlichten GitHub-Security-Advisories der `source`; ein betroffener Tag löst ohne Wartezeit `PinnedPackageAdvisory` aus ([#649](https://github.com/admin/nixlab/issues/649)). OpenInvento wird auf dem Host aus dem main-Zweig von Upstream gebaut und hat kein Release zum Vergleichen.

## Wöchentliche Pull Requests { #pull-requests }

Jeden Sonntag um 10:00 sieht sich ursalias Job `bump-prs` ([`modules/bump-prs.nix`](https://github.com/tioan/nixlab-docs/blob/main/modules/bump-prs.nix), [#837](https://github.com/admin/nixlab/issues/837)) jeden Pin in `hosts/*/container-images.json` an. Für jeden mit neuerem Release-Tag pusht er einen Branch `bump/container-<host>-<name>-<tag>` mit geändertem Tag und Digest, baut diesen Host, lässt `nix flake check --no-build` laufen und öffnet einen Pull Request. Der Pull Request zitiert die GitHub-Release-Notes jeder stabilen Version seit der gepinnten; das ist Text von Upstream und steht in Codeblöcken, damit daraus weder Links noch Erwähnungen werden.

Nichts wird automatisch gemergt. Notes lesen, dann `just merge bump/container-<host>-<name>-<tag>`. Der Build zieht das Image nicht, er zeigt also nicht, dass der neue Container startet: nach dem Deploy den Dienst prüfen. Ein neuerer Tag, ein weitergelaufenes `main`, ein gescheiterter Build und ein Branch mit fremdem Commit werden behandelt wie bei den [Flake-Inputs](../../hosts/reference/inputs.md). Zwei Container eines Hosts ändern dieselbe Datei: Nach dem Merge des einen baut `systemctl start bump-prs` auf ursalia den anderen neu.

Renovate wurde erwogen und verworfen: Es könnte Tag und Digest mit einem Custom Manager anheben, braucht aber eine App oder einen eigenen Dienst mit Schreibzugriff auf das Repository und würde den Host nicht bauen.

## Von Hand bumpen { #bump }

```bash
just container-bump ursalia healthlog
```

Das Rezept nimmt den neuesten Release-Tag des Images (dieselbe Auswahl wie der wöchentliche Job, [`modules/container-bump.sh`](https://github.com/tioan/nixlab-docs/blob/main/modules/container-bump.sh)) (`1.2.3` oder `v1.2.3`: keine Betas, Dev-Builds oder Tags je Architektur), liest dessen Digest mit skopeo und schreibt beides in die JSON-Datei. Es zeigt alten und neuen Tag und wo die Release Notes stehen. Einen bestimmten Tag gibt man als drittes Argument an: `just container-bump ursalia bambuddy 1.3.0`. Am Host ändert sich noch nichts.

Dann Release Notes lesen, committen und deployen:

```bash
just deploy ursalia
```

Je Dienst vor dem Deploy:

- **HealthLog**: Migrationen gehen nur vorwärts. Der Container schreibt vor dem Migrieren einen pg_dump nach `/var/lib/healthlog/backups`; der Weg zurück ist, den Bump zurückzunehmen und diesen Dump einzuspielen.
- **Mail-Archiver**: ebenfalls nur vorwärts, und ohne eigenen Dump. Unmittelbar vor dem Deploy ein Backup anlegen, siehe [Mailarchiv](mail-archive.md#bump).
- **Bambuddy**: migriert ebenfalls beim Start; der Weg zurück ist, den Bump zurückzunehmen, plus der nächtliche pg_dump.
- **Intruvia** (grammi): Ein Bump braucht zusätzlich das neue `bundleSha256` in `hosts/grammi/intruvia.json`, aus dem Release-Asset `intruvia-deployment-<version>.tar.gz.sha256`; bis dahin schlägt der Build fehl und der wöchentliche Pull Request bleibt ein Entwurf. Konten und Einstellungen liegen in `/var/lib/intruvia/runtime`, in grammis restic-Job. Version 0.6.0 stellt die Kontenablage einmalig um, und 0.3.0 kann das Ergebnis nicht lesen: Der Weg zurück ist der restic-Snapshot von davor.
- **ESPHome-Builder**: Das Add-on in Home Assistant aktualisiert sich selbst und ist bis zum nächsten Bump voraus. Seine Version-Match-Policy muss auf „release“ bleiben (Settings > Send builds), dann nimmt es jedes stabile Release auf Builder-Seite an.

## Ein neuer Container

Einen Eintrag in `container-images.json` des Hosts anlegen (das Rezept braucht darin `image` und `source`; `tag` und `digest` liefert `just container-bump`), `modules/container-pins.nix` in der Datei des Containers importieren und `image = config.services.containerPins.images.<name>.ref` setzen. Ein auf dem Host selbst gebautes Image setzt stattdessen `pull = "never"` (OpenInvento).

Weiter mit: [Mail-Sortierung für ein Konto einrichten](mail-filters.md).
