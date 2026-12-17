# Zertifikat für eine Shelly-Steckerleiste

`shelly-strip-og-flur` (Flur 1. OG, Name `shelly-strip-og-flur.homelab.example`) ist für ein Let's-Encrypt-Zertifikat von `services.shelly-cert-push` auf ursalia vorbereitet (nixlab#386), hat aber noch keins. **Jede Erneuerung startet die Leiste neu**, und ihre Ausgänge versorgen homeassistant, die Hue-Bridge, ursalia selbst (Ausgang 1), gruffi (2) und glasfasermodem-2 (3). Darum ein Wartungsfenster, von Hand gestartet: Der Geräteeintrag `og-flur` steht bis dahin **nicht** in `hosts/ursalia/shelly-cert-push.nix` (das Modul hat keinen Schalter pro Gerät, ein eingetragenes Gerät erneuert der nächste Timerlauf).

Entscheidung 2026-12-11: `enhanced_security` wird auch für diese Leiste eingeschaltet, wie bei der ersten (ohne Werksreset nicht rückgängig zu machen; zuerst blieb es wegen der Rolle der Leiste aus). Port 80 antwortet dann mit 307 auf `https://<Name>/`, und `web.http` wird `redirect`. Das Tool setzt es nur beim Einspielen eines Zertifikats, die Leiste bekommt es also mit einer erzwungenen Erneuerung (`renew -force -device og-flur`, ein zweiter Neustart).

## Schon vorbereitet { #prepared }

Inventar-Service `shelly-strip-og-flur-web` (der A-Record auf 203.0.113.19 auf gruffi, `just gruffi-dns-apply`), der Name in `terraform/desec-tokens/acme-names.json` (`just desec-apply`), die Allow-Liste des dns01proxy-Kontos `shelly` auf grammi, der CAA-Pin auf das Produktions-ACME-Konto (`just dns-push`), gruffis Firewall-Regel ursalia → Leiste auf tcp 80 und 443 (aus denselben Services abgeleitet, `lib/shelly-strip-services.nix`).

## Fenster { #window }

Vorher, im Terminal mit dem YubiKey (Ghostty):

```bash
ssh ursalia 'sudo systemctl stop shelly-cert-push.timer'
```

1. Den PR mergen, der den Geräteeintrag ergänzt (`name = "og-flur"`, Adresse aus dem Inventar, `hostnames = [ "shelly-strip-og-flur.homelab.example" ]`, `renew.enhanced_security` und `set-auth` bleiben aus), ursalia deployen. Der Timer bleibt gestoppt.
2. Zuerst nur lesen (kein Push, kein Neustart):

```bash
ssh ursalia 'sudo $(systemctl cat shelly-cert-push | sed -n "s/^ExecStart=//p") -dry-run -device og-flur'
```

   Der Befehl hängt die Flags an den `ExecStart` der Unit an (Binary und Konfig im Store) und läuft als root; ein Trockenlauf ändert nichts und fragt die CA nie.
3. In einem zweiten Fenster beobachten: `ping` auf ursalia, gruffi und homeassistant.
4. Der echte Lauf über `systemd-run`, damit er einen abgerissenen SSH-Zugang übersteht (ursalia hängt an Ausgang 1 dieser Leiste und kann beim Relais kurz weg sein):

```bash
ssh ursalia 'sudo systemd-run --unit=shelly-cert-og-flur --property=Type=oneshot systemctl start shelly-cert-push.service'
```

   Der Dienst erneuert jedes Gerät ohne gültiges Zertifikat; braucht nur diese Leiste eins, ist sie es. Mit `journalctl -u shelly-cert-push -f` mitlesen.
5. Danach: `shelly-cert-push status`, TLS über den Namen (`curl -sv https://shelly-strip-og-flur.homelab.example/rpc/Shelly.GetStatus` muss verifizieren), alle vier Ausgänge an, die Home-Assistant-Entitäten der Leiste verfügbar, die `ShellyCert*`-Alarme auf grammi ruhig.
6. Timer wieder starten: `ssh ursalia 'sudo systemctl start shelly-cert-push.timer'`.

Danach in einem Folge-PR: `web.http` von `shelly-strip-og-flur` auf `redirect` mit neuem `gap`-Text (wie bei der ersten Leiste). Fallstricke aus dem ersten Fenster: grammi **vor** dem ersten Lauf deployen (sonst antwortet die Allow-Liste mit 403, es wird nichts angefasst), und ein Deploy von ursalia startet den Timer wieder – gleich nach dem Switch erneut stoppen.

## Rückweg { #rollback }

`shelly-cert-push remove -device og-flur` nimmt das Zertifikat von der Leiste (zweiter Neustart), danach den Geräteeintrag wieder entfernen.

## Wenn ursalia nicht zurückkommt { #stuck }

Der Strom an Ausgang 1 bleibt über den Neustart an (`initial_state` restore_last, alle Ausgänge an). Ist ursalia nach einigen Minuten nicht wieder da: `gruffi-power-watchdog` ist nur ein Trockenlauf, also die Seite der Leiste selbst öffnen (`http://203.0.113.19/`, aus dem privaten Netz oder dem Mesh) und die Ausgänge von Hand schalten.

Weiter mit: [Netzwerk](../explanation/network.md).
