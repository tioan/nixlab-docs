# Troubleshooting

- Nach einem `nixos-rebuild` sagt `systemctl --failed` nichts über die Vergangenheit – der Switch räumt Failed-States ab. Stattdessen `journalctl -u <unit>`.
- Mesh weg (grammi ausgefallen, gusto nicht im Mesh): root auf aldrin, grammi, sunni und zummi nur über die Provider-Konsole mit `just root-password-show <host>`. Die Konsole von IONOS (zummi) nimmt kein Einfügen an: erst in das schwarze Bild klicken, dann tippt `just root-password-type zummi` das Passwort – siehe [Notzugang](../../network/explanation/network.md).
- Netz eines NixOS-Hosts (systemd-networkd seit #664): `networkctl` listet die Links – verwaltete `routable (configured)`, `nb-mesh`, `ve-*`, `podman*` absichtlich `unmanaged`; `networkctl status <if>` zeigt Adressen, Routen und die `.network`-Datei, `journalctl -u systemd-networkd` den Verlauf. Routen und Policy-Regeln von NetBird sind fremder Zustand, den networkd in Ruhe lässt (`ManageForeign* = false`). Das Netz nur mit `just try-confirm <host> 10 rollback=reboot` ändern ([Branch vor dem Merge testen](../how-to/try-branch.md)); kommt ein Host nicht zurück, im Boot-Menü die vorige Generation, dann Provider-Konsole (VMs) oder lokale Konsole (NUCs).
- Tofu-Rezepte verweigern den Lauf gegen leeren State, damit keine zweite `servers`-Gruppe oder Token-Garnitur entsteht.
- WLAN auf tummi: `iw dev wlo1 link` zeigt Band, Signal und PHY-Modus. Das 5-GHz-Netz des Routers liegt auf Kanal 36–48 ohne DFS mit 100 TU Beacon-Intervall; Band, Signal, Raten und PHY-Modus gehen auch an VictoriaMetrics (node_exporter-Collector `wifi` plus `wifi_link_*`), Grafana-Dashboard „Network / Wi-Fi“.
- Nach einem Netzwechsel kann NetBird minutenlang an einem toten P2P-Weg festhalten und trotzdem `Connected` zeigen (gesehen auf ursalia, 2026-10-19). Abhilfe: `systemctl restart netbird-mesh` auf dem Host; bei totem Mesh auf aldrin, grammi, sunni und zummi über die Provider-Konsole, auf den Heim-Hosts (ursalia, tummi) nur aus dem Heim-LAN oder vor Ort.
- Ein Proxy-Dienst hängt im NetBird-Dashboard bei „Issuing certificate…“ oder liefert von außen einen TLS-Fehler („internal error“): `just netbird-proxy-certs` – fragt die Namen ohne Zertifikat von außen ab und startet `netbird-proxy` auf grammi neu (NetBird-Diskussion #7118). Läuft auch am Ende von `just netbird-apply`.
- Ein Host ist ohne Shutdown im Journal neu gestartet: im vorigen Boot nach dem Hardware-Watchdog suchen, `journalctl -b -1 -k | grep -i watchdog` („watchdog did not stop!“ heißt, ein Prozess hat ihn scharf geschaltet und ohne Magic Close losgelassen). Wo `services.hardwareWatchdog` an ist, hält systemd das Gerät, jeder andere Prozess bekommt EBUSY; `fuser -v /dev/watchdog0` zeigt den Halter, `wdctl` den Timeout. Test: `kill -SEGV 1` muss den Host innerhalb eines Timeouts zurücksetzen (#117).

## Ein Client verliert einen Host: Sperre oder Ausfall { #crowdsec-ban }

Eine CrowdSec-Sperre sieht von der gesperrten Adresse aus wie ein Ausfall, und nur von dort. Zuerst von einem anderen Host aus fragen:

```bash
ssh aldrin 'ping -c 2 grammi.homelab.example; curl -sm 8 -o /dev/null -w "%{http_code}\n" https://mesh.homelab.example/'
```

Antwortet grammi dort (`200`), läuft es, und der Client ist gesperrt. Auf grammi behält ein gesperrter Client das Mesh ([was offen bleibt](../../network/explanation/access.md#crowdsec-ban)), darüber lässt sich die Sperre finden und aufheben. `decisions list` zeigt die eigenen Sperren des Hosts mit Adresse, Szenario und Restzeit:

```bash
ssh grammi cscli decisions list
```

```bash
ssh grammi cscli decisions delete --ip <address>
```

Ganz ohne Mesh kommt `admin` über die öffentlichen Adressen hinein, von der gesperrten Adresse aber nicht direkt auf grammi: über aldrin, mit Agent-Forwarding, denn sshd erlaubt auf der öffentlichen Adresse kein TCP-Forwarding (`-J` geht nur, solange die Mesh-Verbindung zu aldrin steht). sudo fragt nach dem Passwort:

```bash
ssh -A -t -o User=admin -o HostName=aldrin.homelab.example -o HostKeyAlias=aldrin.peer.homelab.example aldrin ssh -t -o HostKeyAlias=grammi admin@grammi.homelab.example sudo cscli decisions list
```

```bash
ssh -A -t -o User=admin -o HostName=aldrin.homelab.example -o HostKeyAlias=aldrin.peer.homelab.example aldrin ssh -t -o HostKeyAlias=grammi admin@grammi.homelab.example sudo cscli decisions delete --ip <address>
```

Eine Sperre durch ein Szenario endet nach 4 Stunden von selbst.

Weiter mit: [Netzwerk & Zugriff](../../network/index.md).
