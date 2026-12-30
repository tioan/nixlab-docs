# Dispatch-Mailbox

Die Dispatch-Mailbox lässt Claude Code auf gusto den Zustand von `kiro-dispatch` lesen und den Dispatcher steuern, ohne dass du Logzeilen in einen Chat einfügst. Diese Seite erklärt, wofür sie da ist, in welche Richtung die Verbindung geht, welche Verben es gibt und wie sie abgesichert ist. Die vollständigen Verbtabellen und Befehle stehen in [`scripts/kiro-dispatch/README.md`](https://github.com/admin/nixlab/blob/main/scripts/kiro-dispatch/README.md); der Hintergrund ist [#1452](https://github.com/admin/nixlab/issues/1452). Zum Dispatcher selbst siehe [Übergabe zwischen den Agenten](agent-flow.md).

## Richtung der Verbindung { #direction }

Der Arbeits-Mac, auf dem `kiro-dispatch` läuft, öffnet keinen Port. Stattdessen verbindet sich ein launchd-Agent dort alle 60 Sekunden nach außen zu gusto, mit einem eigenen Schlüssel. Er holt die wartenden Anfragen ab, führt jede aus und lädt die Antworten hoch. Nichts auf gusto kann in den Arbeits-Mac hineingreifen.

1. Claude Code auf gusto legt mit `dispatch-ctl` eine Anfrage ab (nur eine lokale Datei).
2. Alle 60 Sekunden verbindet sich der Arbeits-Mac nach außen und fragt wartende Anfragen ab.
3. Er prüft jedes Verb erneut, führt es aus und lädt die Antwort hoch.
4. `dispatch-ctl` liest die Antwort aus den lokalen Dateien auf gusto.

Sind beide Macs zu Hause, geht die Verbindung direkt übers LAN. Sonst läuft sie über den NetBird-Reverse-Proxy auf grammi, genau wie beim [Agent-Gate](../hosts/reference/gusto.md). Schläft der Arbeits-Mac oder hat er kein Internet, bleibt eine Anfrage unbeantwortet und verfällt nach 10 Minuten.

## Lesen und steuern { #verbs }

Auf gusto nutzt Claude Code `dispatch-ctl`. Es berührt nur lokale Dateien in `$XDG_STATE_HOME/dispatch-mailbox/` und verbindet sich nie selbst irgendwohin. Jede Antwort sagt, wie alt sie ist.

- **Lese-Verben** (`dispatch-ctl ask …`): `log`, `grep`, `runs`, `run`, `status`, `health`, `worktrees`, `denials`, `usage` und `clamshell`. Sie liefern das Log des Dispatchers, die neuesten Läufe, den Zustand von launchd und Worker, den Zustand von Login und Token, die Worktrees der Repos, in denen Kiro arbeitet, die Sandbox-Verweigerungen eines Laufs Kiros Credits pro Issue und den Zustand von Clamshell. Angenommen werden nur feste Namen und Zahlen, nie ein Muster aus der Anfrage.
- **Steuer-Verben** (`dispatch-ctl send …`): `pause` und `resume` (ein pausierter Dispatcher startet nichts, ein laufender Worker wird fertig), `run-now` (jetzt ein Zyklus), `stop-run` (den laufenden Worker beenden), `retry <issue>` (ein Issue an Kiro zurückgeben) und `clean <worktree>` (einen fertigen Worktree entfernen, den der Dispatcher angelegt hat, nur wenn er sauber und gepusht ist und kein Dispatch-Lauf aktiv ist). `clean` lehnt alles andere mit Begründung ab. `clamshell-arm` und `clamshell-disarm` schalten [Clamshell](https://clamshell.dev/) scharf oder ab, das den Arbeits-Mac bei geschlossenem Deckel wach hält.
- **Grenzen der Clamshell-Verben:** Sie wirken nur, solange der Arbeits-Mac wach und online ist; einen schlafenden Mac können sie nicht wecken. Nach `clamshell-disarm` bei geschlossenem Deckel kann der Mac einschlafen und lässt sich dann nicht mehr aus der Ferne scharf schalten.
- **Weitere Befehle:** `dispatch-ctl last` zeigt die Antwort auf die neueste Anfrage oder warum es keine gibt; `dispatch-ctl verbs` listet die Verben.

Exit-Code 0 heißt beantwortet, 1 abgelehnt oder auf dem Arbeits-Mac fehlgeschlagen, 2 noch keine Antwort, 64 falsche Benutzung. Gesteuert wird nur mit dem OK des Nutzers, wie bei den anderen Steuerwerkzeugen.

## Der Schlüssel und seine Grenzen { #key }

Die Mailbox hat einen eigenen Schlüssel, getrennt von den Schlüsseln des Agent-Gates. Es ist ein Secure-Enclave-Schlüssel auf dem Arbeits-Mac in einem eigenen Verzeichnis.

- **Erzwungener Befehl auf gusto:** Der Schlüssel kann genau ein Programm ausführen, den Mailbox-Handler. Der Handler kennt nur `poll` und `put <id>`, startet keine Shell und schreibt nur in sein eigenes Verzeichnis, jeweils eine Datei. Uploads sind in der Größe begrenzt, und nur eine Antwort in der bekannten Form auf eine wartende Anfrage wird gespeichert.
- **An beiden Enden geprüft:** Der Arbeits-Mac prüft jede Anfrage erneut gegen feste Verblisten, eine schlechte Anfrage von gusto bewirkt also nichts. Er begrenzt außerdem die Größe jeder Antwort und verwirft Logzeilen unbekannten Typs.
- **In der Worker-Sandbox unlesbar:** Die Sandbox des Kiro-Laufs ohne Chat verweigert das Lesen des Schlüsselverzeichnisses und kann die Pause-Markierung nicht schreiben. Ein Lauf kann also weder Steuerbefehle senden noch Antworten fälschen.

## Einrichtung { #setup }

Auf dem Arbeits-Mac, nachdem der Schlüssel existiert und gusto seine öffentliche Hälfte hat (wie man den Schlüssel erzeugt, steht am Anfang des Skripts):

```sh
scripts/kiro-dispatch/install-mailbox.sh             # aus dem Haupt-Checkout
scripts/kiro-dispatch/install-mailbox.sh --print-plist
scripts/kiro-dispatch/install-mailbox.sh --uninstall
```

Das Skript installiert den launchd-Agenten `de.admin.dispatch-mailbox`. Sein Log liegt in `$XDG_STATE_HOME/kiro-dispatch/mailbox.log`. Die Seite von gusto ist in `hosts/gusto/dispatch-mailbox.nix` deklariert, das Paket mit `dispatch-ctl` heißt `dispatch-mailbox`.
