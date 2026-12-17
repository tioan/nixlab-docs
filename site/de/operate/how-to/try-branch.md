# Branch vor dem Merge auf einem Host testen

Ein Thema wird aus seinem Worktree auf einen Host deployt und erst nach erfolgreichem Test in main gemergt. Ohne Vorkehrung hielte das nur bis 04:00: Das nächtliche Upgrade baut `/etc/nixos` – also main – und schaltet den Host still zurück. Dasselbe passiert bei einem `just deploy` aus einem anderen Thema. `just try` setzt deshalb einen **Halt** auf dem Host, den alle Wege zurück zu main beachten ([`hold.nix`](https://github.com/tioan/nixos-git-deploy/blob/v0.1.0/modules/hold.nix) aus dem Input [git-deploy](https://github.com/tioan/nixos-git-deploy)).

## Ablauf { #flow }

Aus dem Worktree des Themas, in einem echten Terminal – die Rezepte brauchen SSH und funktionieren nicht per `!` in der Claude-App:

```bash
cd .worktrees/<thema>
git rebase origin/main
just try ursalia
```

`just try <host>`:

1. bricht ab bei uncommitteten Änderungen (der Halt nennt einen Commit), auf main oder wenn der Branch nicht auf dem aktuellen `origin/main` aufsetzt – sonst würde der Test zurückdrehen, was andere inzwischen gemergt haben;
2. bricht ab, wenn ein **anderer** Branch den Host schon hält (derselbe Branch darf erneut deployen);
3. baut auf ursalia und schaltet um wie `just deploy-push`;
4. schreibt `/etc/nixos-hold` auf den Host: Branch, Commit, Zeitpunkt, von wo.

Läuft es, mergen und deployen:

```bash
git switch main && git merge --ff-only <thema> && git push
just deploy ursalia
```

`just deploy` (genauer `rebuild`) sieht, dass der gehaltene Commit jetzt in `/etc/nixos` enthalten ist, hebt den Halt auf und baut normal.

Läuft es nicht: zurück zu main mit

```bash
just release ursalia
just deploy ursalia
```

## Mit automatischem Zurückrollen: `just try-confirm` { #confirm }

Für Änderungen, die den Host abschneiden können – Netzwerk, NetBird, SSH, Firewall –, gibt es eine Variante mit Totmannschalter:

```bash
just try-confirm ursalia        # 5 Minuten zum Bestätigen
just try-confirm ursalia 10     # 10 Minuten
```

1. Dieselben Prüfungen und derselbe Build wie bei `just try`, aber nixos-rebuild schaltet nichts um.
2. Auf dem Host wird zuerst ein Timer gestellt: Nach Ablauf schaltet er zurück auf die Generation, die jetzt läuft.
3. Dann wird der Branch mit `switch-to-configuration test` aktiviert, als eigene Unit auf dem Host – die Aktivierung übersteht eine abgerissene SSH-Verbindung. `test` lässt den Boot-Eintrag in Ruhe: Auch ein Neustart oder ein Hänger landet in der alten Generation.
4. Die Workstation wartet, bis sie den Host wieder über das Mesh erreicht und die Aktivierung fertig ist, und fragt **Keep it? [y/N]**.
5. Erst `y` stoppt den Timer, setzt Systemprofil und Boot-Eintrag und schreibt den Halt wie `just try`. Alles andere – `n`, keine Antwort, keine Verbindung – und der Host rollt bei Ablauf von selbst zurück (`n` sofort).

Meldet sich der Host danach unter einem anderen Namen (Umbenennung), nennt `via` die Adresse, an die deployt wird; die Bestätigung geht immer an `<host>.peer.homelab.example`. So war es beim Cut-over von ursalia (2026-10-29), als sich die NUC noch als ursalia-next meldete:

```bash
just try-confirm ursalia 10 root@ursalia-next.peer.homelab.example   # oder via=root@…
```

### Solange die Bestätigung offen ist { #confirm-guard }

Bis zur Bestätigung gibt es keinen Halt, aber der scharfe Rollback schützt den Versuch ([`confirm-guard.sh`](https://github.com/tioan/nixlab-docs/blob/main/modules/confirm-guard.sh)). Solange `nixos-confirm-rollback.timer` auf dem Host aktiv ist:

- `just sync`, `rebuild`, `deploy`, `check`, `try` und `deploy-push` verweigern und geben aus, wann der Rollback feuert. Den offenen `try-confirm` beantworten oder den Rollback abwarten.
- Das nächtliche `nixos-upgrade` und ursalias Push nach cuckoosegg überspringen ihren Lauf.

Vorher ersetzte ein `just deploy` von main einen unbestätigten Versuch kommentarlos, und der Rollback blieb scharf. Die Sperre schaut beim Start eines Befehls: Ein Versuch, der erst scharf wird, während ein Deploy schon baut, fällt nicht auf. Auch `nixos-rebuild` von Hand auf dem Host ist nicht abgedeckt.

### Zurück per Neustart: `rollback=reboot` { #confirm-reboot }

Nach einem Wechsel des Netz-Stacks kann das Zurückschalten Reste beider Generationen hinterlassen – Adressen, Routen, Links, die der neue Verwalter angelegt hat. Dafür gibt es einen zweiten Rückweg ([#664](https://github.com/admin/nixlab/issues/664)):

```bash
just try-confirm tummi 10 rollback=reboot
```

Läuft die Frist ab (oder lautet die Antwort `n`), startet der Host neu, statt zurückzuschalten. Wie beim Zurückschalten wartet der Neustart, bis eine noch laufende Aktivierung fertig ist. Er landet nur deshalb in der alten Generation, weil die Aktivierung mit `switch-to-configuration test` den Boot-Standard nicht anfasst. Deshalb prüft der Host vor dem Scharfstellen, wohin ein Neustart führen würde, und lehnt ab, wenn es nicht die laufende Generation ist:

- `/nix/var/nix/profiles/system` muss die laufende Generation sein (sonst gab es seitdem ein `boot` oder `switch`).
- systemd-boot und lanzaboote (aldrin, grammi, tummi, ursalia): Der Standard-Eintrag laut `bootctl list` – einschließlich One-shot-Eintrag und `bootctl set-default` – muss `init=<laufende Generation>/init` haben.
- GRUB (zummi): `grub.cfg` bootet Eintrag 0, in `grubenv` steht kein `next_entry` (`grub-reboot`), und der erste Eintrag hat `init=<laufende Generation>/init`.
- Ein anderer Bootloader: Ablehnung.

Dass der Neustart ohne Mensch durchläuft, prüft das nicht: Die NUCs entsperren per TPM, die VMs haben kein LUKS. Nach `y` gilt dasselbe wie im Standardmodus – Timer aus, Systemprofil und Boot-Eintrag gesetzt, Halt geschrieben. Bestätigt wird nicht mehr, wenn der Host schon herunterfährt.

Für einen Wechsel des Netz-Stacks `rollback=reboot` nehmen, der Standardmodus reicht nicht. Auf tummi geübt (dhcpcd → networkd, [#664](https://github.com/admin/nixlab/issues/664), 2026-11-27): Zweimal hat das Zurückschalten networkd-Reste hinterlassen, zweimal startete der Neustart sauber.

- Einmal startete systemd `systemd-networkd` direkt nach dem Stoppen durch das Umschalten wieder über seinen Socket, aus einer Unit, die es nicht mehr gab. Dieser networkd läuft ohne `.network`-Datei und mit dem Standard-`networkd.conf`, das auch NetBirds Routen und Regeln verwalten würde.
- Beide Male blieb der Port ohne Kabel mit einer Link-local-Adresse oben, bis zum nächsten Boot.

Endete so ein Versuch versehentlich im Standardmodus, räumt ein normaler Neustart auf.

Die Antwort ist der Beweis, dass ein Mensch den Host nach der Änderung erreicht hat; deshalb startet `try-confirm` ohne Terminal an stdin gar nicht erst – ein durchgereichtes `y` würde blind bestätigen. Vor der Aktivierung und noch einmal vor dem Bestätigen prüft es, ob der Rollback-Timer scharf ist; läuft die neue Generation ohne ihn, bricht es laut ab und nennt den Befehl für den Weg zurück von Hand ([#368](https://github.com/admin/nixlab/issues/368)). Die Host-Seite ist in VMs getestet, der Neustart-Modus mit echtem Bootloader (systemd-boot und GRUB): `just test-vm try-confirm`.

Das Muster – einspielen, von außen prüfen, nur bei Bestätigung innerhalb einer Frist behalten, sonst zurück – stammt von snowball (BBBSnowball): [`firewall-update.sh`](https://github.com/BBBSnowball/nixcfg/blob/35264a74189686e8ce0231b4752f85225d0c9e00/hosts/sonline0/firewall-update.sh) macht das für iptables-Regeln, `try-confirm` für eine ganze NixOS-Generation.

### Zweites Netz: der Watchdog { #confirm-watchdog }

Der Timer greift erst zur Frist. Schneidet ein Versuch den Host ganz ab, nimmt ein zweites Netz denselben Weg zurück früher ([#664](https://github.com/admin/nixlab/issues/664), [`try-confirm-watchdog.nix`](https://github.com/tioan/nixos-git-deploy/blob/v0.1.0/modules/try-confirm-watchdog.nix)). Es steckt in jedem NixOS-Host und läuft nur, solange ein Versuch offen ist:

- **Was er beobachtet:** zwei Server im Mesh (grammi, ursalia, aldrin – nie den Host selbst) und die Next Hops der IPv4- und IPv6-Default-Routen (auf den VMs das On-Link-Gateway und `fe80::1`). Beim Scharfstellen werden die Mesh-Namen aufgelöst und jedes Ziel einmal angepingt. Was dann nicht antwortet, fällt weg (auf cuckoosegg und remote-collector, die im Mesh keinen Server erreichen, bleibt das Gateway); antwortet keins, gibt es keinen Watchdog. Danach pingt er nur noch die Adressen, ein kaputtes DNS allein zählt also nicht als abgeschnitten.
- **Wann er auslöst:** wenn 3 Minuten lang **keins** der Ziele geantwortet hat (alle 10 s eine Runde, 2 s pro Ping). Ein einzelner ausgefallener Peer oder ein kurzer Aussetzer ändert nichts. Ein Versuch mit weniger als 5 Minuten (Schwelle + 2 min) bekommt keinen Watchdog.
- **Was er tut:** eine Zeile im Journal (`journalctl -u nixos-confirm-watchdog`, nach dem Neustart mit `-b -1`) und dann dasselbe wie die Antwort `n`: Er startet `nixos-confirm-rollback.service` und stoppt den Timer. Mit `rollback=reboot` startet der Host in die alte Generation neu, sonst schaltet er zurück – beides erst, wenn eine noch laufende Aktivierung fertig ist.
- **Scharf und entschärft mit dem Timer:** Das Arm-Skript startet den Watchdog der **laufenden** (alten) Generation als transiente Unit `nixos-confirm-watchdog.service`, an den Timer gebunden (`BindsTo=`). Sie endet, wenn der Timer auslöst, bei `n` und bei `y` – das Keep-Skript stoppt sie vor dem Timer ausdrücklich und bestätigt nicht, wenn sie noch läuft. Ein Switch fasst sie nicht an, ein Neustart beendet sie.
- **Nur aus der laufenden Generation:** Ein Host hat ihn erst, wenn dort eine Generation mit dem Modul läuft (nach seinem Deploy); der Versuch eines Branches, der ihn erst mitbringt, läuft ohne.

`just try-confirm` zeigt ihn in seiner ersten Zeile, z. B. `armed (reboot): back to … at 14:02:10 unless confirmed - watchdog on <peer address> … after 180s`; ohne Watchdog sagt es, warum (`no watchdog: …`). Der VM-Test deckt einen offenen, abgeschnittenen Versuch ab (Neustart in die alte Generation vor dem Timer), einen bestätigten (kein Watchdog mehr) und einen Aussetzer unter der Schwelle (nichts passiert).

### Snapshot vorher und nachher: `just net-snapshot` { #net-snapshot }

Bei einem Wechsel des Netz-Stacks ([#664](https://github.com/admin/nixlab/issues/664)) den Netzzustand des Hosts vorher festhalten und mit dem Zustand danach vergleichen:

```bash
just net-snapshot tummi before        # vor try-confirm
just try-confirm tummi 10 rollback=reboot
just net-snapshot tummi after         # im zweiten Terminal, vor dem y
just net-diff tummi before after
```

Ein Snapshot enthält `ip -j addr`, die IPv4- und IPv6-Routen aller Tabellen, beide Regellisten, `resolvectl status` und den NetBird-Status. Er landet unter `.net-snapshots/<host>/<UTC-Zeit>[-label].json` im Haupt-Checkout, auch wenn das Rezept aus einem Worktree läuft. Das Verzeichnis ist per gitignore ausgeschlossen: Die Snapshots enthalten öffentliche Adressen und das IPv6-Präfix des Heimanschlusses.

Von NetBird verlässt nur eine Allowlist den Host: eigene Adresse, Name, Netze und DNS-Server, ob Management und Signal verbunden sind, und pro Peer Name, Adresse, Netze, Zustand und Verbindungsart. Keys, ICE-Endpunkte, Relay-Adressen, Handshake-Zeiten, Zähler, Events und Profilname fallen schon auf dem Host weg (`scripts/net-snapshot.sh`). Was ein neueres NetBird ergänzt, fällt ebenfalls weg.

`just net-diff` vergleicht die beiden Snapshots normalisiert (`scripts/net-snapshot-normalize.jq`). Ist nichts verschieden, gibt es `same state` aus und endet mit 0. Jedes Argument ist eine Datei, ein Dateiname im Verzeichnis des Hosts oder ein Label (der neueste Snapshot damit); ohne Argumente vergleicht es die beiden neuesten. Vor dem Diff steht für jeden Snapshot, wie viele NetBird-Peers verbunden sind. Ausgeblendet, weil es sich ändert, ohne dass sich der Zustand ändert:

- Zeit und Generation des Snapshots, Interface-Indizes (auch in resolvectls `Link N`)
- Lebensdauer und `protocol` der Adressen (`kernel_ll` erscheint, sobald networkd einen Link angefasst hat)
- temporäre IPv6-Adressen und ihre Routen in der Tabelle `local`
- `protocol` der Routen (static, dhcp, ra, kernel – laut #664 darf sich nur das ändern) und ihr `expires`
- das Gateway von Routen aus Router Advertisements (`ra`) außer der Default-Route: Kündigen mehrere Router dasselbe Präfix an (die Border-Router eines Thread-Netzes), ist es der, der zuletzt gesendet hat. Die Route selbst wird weiter verglichen; kurz nach dem Boot kann sie fehlen – dann etwas später noch einen Snapshot ziehen
- `Current DNS Server` von resolved, der zwischen den DoT-Servern wechselt
- Zustand und Verbindungsart der NetBird-Peers (Lazy Connections gehen in Idle)
- die Reihenfolge von Listen

Erwartete Unterschiede, die bleiben: Auf den Hosts, die von dhcpcd kommen (tummi, ursalia), kann sich die SLAAC-Adresse ändern, weil dhcpcd und der Kernel die stabile Adresse unterschiedlich erzeugen. Außerdem setzt dhcpcd `noprefixroute` auf seine Adressen, networkd nicht. Der Check `nix build .#checks.<system>.net-snapshot` lässt das Host-Skript gegen Attrappen laufen (kein NetBird-Feld außerhalb der Allowlist) und die Normalisierung gegen Beispiel-Snapshots.

## Abfragen des Sicherheitsschlüssels { #pin }

Steckt der YubiKey, fragt `ssh` einmal pro Host nach dem Schlüssel und hält danach eine Master-Verbindung eine Stunde offen (`ControlPersist 1h` in `hosts/gusto/ssh.nix`). Seit git-deploy v0.3.5 läuft jeder Deploy darüber ([#1077](https://github.com/admin/nixlab/issues/1077)): Das CLI setzt `NIXOS_REBUILD_SSH_DEFAULT_OPTS` leer, damit nixos-rebuild-ng nicht pro Lauf einen eigenen Master öffnet. Ein `just try` oder `just deploy-push` fragt deshalb einmal für ursalia und einmal für das Ziel, innerhalb der Stunde nicht wieder. `just try-confirm` fragt direkt vor `Keep it?` noch einmal: Es loggt sich über eine eigene Verbindung ein, denn dass der alte Master die Änderung überlebt hat, beweist nicht, dass ein neuer Login noch klappt. Scheitert dieser Login (Schlüssel belegt oder nicht gefunden, Abfrage zu lange offen), bietet es einen neuen Versuch an, solange der Timer Zeit lässt. Eine Abfrage innerhalb von 2 Minuten beantworten – sshd schließt eine Verbindung, die bis dahin nicht angemeldet ist (`LoginGraceTime`), und das Antippen danach endet in „Connection closed“. Ein Master, dessen Verbindung abgerissen ist, merkt das nach spätestens 45 s (`ServerAliveInterval 15`, `ServerAliveCountMax 3`).

## Wer den Halt beachtet { #honoured }

| Weg | Verhalten bei Halt |
| --- | --- |
| nächtliches `nixos-upgrade` | übersprungen (`ExecCondition`, kein Fehlschlag): kein Flake-Update, kein Switch, kein Reboot. Ist der gehaltene Commit inzwischen in `/etc/nixos`, hebt es den Halt auf und läuft. |
| `just rebuild`/`deploy`/`ship`/`deploy-all` | Abbruch, außer der gehaltene Commit ist im frisch gepullten `/etc/nixos` – dann Halt weg und Deploy |
| `just deploy-push <host>` | dieselbe Regel gegen den `HEAD` des lokalen Checkouts; es lehnt uncommittete Änderungen ab, damit `HEAD` auch das ist, was deployt wird, und bricht ab, wenn es den Host nicht nach seinem Halt fragen kann (nur ein Host ganz ohne `nixos-hold`, ein frischer beim Bootstrap, gilt als ungehalten) |
| ursalias nächtlicher Push nach cuckoosegg | übersprungen, außer der gehaltene Commit ist in ursalias `/etc/nixos` |

Die Regel ist überall dieselbe: Ein Halt blockiert, solange das, was deployt werden soll, den gehaltenen Commit nicht enthält. Ein **Rebase-Merge** schreibt den Commit neu – dann erkennt nichts den Merge, und der Halt muss mit `just release <host>` weg.

## cuckoosegg { #cuckoosegg }

`just try cuckoosegg` funktioniert genauso, der Halt liegt auf cuckoosegg. Nach dem Merge gibt es kein `just deploy cuckoosegg`: Entweder ursalias Push um 06:30 übernimmt, sobald ursalias Checkout den Merge hat (`just deploy ursalia` oder `just sync ursalia`), oder sofort aus main mit `just deploy-push cuckoosegg`.

## Sehen, wer was hält { #status }

- `just holds` – alle NixOS-Hosts auf einmal
- Login-Shell auf dem Host – eine Warnzeile, ab 48 h mit Hinweis auf `just release`
- Grafana „Homelab / Hosts Overview“, Panel **Deploy holds (just try)** – Metrik `nixlab_deploy_hold_since_timestamp_seconds{branch,commit}`, orange solange ein Halt besteht, rot ab 48 h. Echte Alarmierung gibt es im Lab nicht; das Panel ist der Hinweis.

## Grenzen { #limits }

- **Tofu** (`netbird-apply`, `desec-apply`, `pocketid-apply`) hat einen State und wird nur aus main angewandt. Ein Thema, das Tofu ändert, lässt sich damit nicht vorab testen.
- **Macs** (gusto, zorlock) sind nicht abgedeckt – sie haben kein nächtliches Upgrade, das zurückdrehen würde.
- **Zwei Themen auf einem Host** gleichzeitig gehen nicht: Das zweite `just try` bricht ab, bis das erste gemergt oder freigegeben ist.
- Ein Host vor dem Halt-Modul kennt keinen Halt; der erste `just try` darauf bringt das Modul mit.
- **`try-confirm` und das nächtliche Upgrade:** Bis zur Bestätigung gibt es keinen Halt. Ein Lauf, der bei scharfem Rollback startet, wird übersprungen ([die Sperre](#confirm-guard)); einer, der beim Scharfstellen schon läuft, wird nicht angehalten – also keinen Versuch um 04:00 starten.

Weiter mit: [Restore testen](restore-test.md).
