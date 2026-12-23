# Zertifikat für das LuCI eines OpenWrt-Geräts

Das LuCI der OpenWrt-Geräte im Verwaltungsnetz (APs, Switches) bekommt ein Let's-Encrypt-Zertifikat von ursalia (nixlab#389). Die Geräte betreiben keinen ACME-Client: `hosts/ursalia/luci-cert-push.nix` bestellt je Gerät ein Zertifikat über dns01proxy auf grammi und schiebt es per SSH hinein. Die Namen sind die Gerätenamen unter der Lab-Domain (`ap-dachboden.homelab.example`), nur von gruffis dnsmasq beantwortet; sie stehen in den CT-Logs. Ausnahme ist cubbi: Ihn erreicht ursalia über das Mesh, sein Name ist der NetBird-Peer-Name (`cubbi.peer.homelab.example`).

## So funktioniert es { #how }

- **Bestellung:** `security.acme.certs.<Name>` auf ursalia, mit legos `httpreq`-Provider gegen `https://acme.homelab.example:8446` (dns01proxy-Konto `luci`, nur für die Gerätenamen erlaubt). Es ist ursalias eigenes ACME-Konto, sein CAA-Pin deckt die Namen also schon ab. Ursalias deSEC-Token wird nicht größer: Die Zertifikate nutzen den Provider `desec` nicht.
- **Push:** Der Textfile-Writer `luci-cert-push` läuft alle 6 Stunden. Er vergleicht das Zertifikat, das ursalia hält, mit dem, das das Gerät auf 443 ausliefert. Weichen sie ab, schickt er Kette und Schlüssel per SSH an den erzwungenen Befehl `/usr/libexec/luci-cert-install` (`openwrt/luci-cert-install.sh`); der schreibt uhttpds Zertifikatsdateien (`uhttpd.main.cert` und `.key`, standardmäßig `/etc/uhttpd.crt` und `.key`) und startet uhttpd neu. Ein Werksreset oder ein neues Image wird vom nächsten Lauf repariert.
- **Der SSH-Schlüssel** ist in der `authorized_keys` des Geräts eingeschränkt (`restrict,command=...`, `openwrt/ap/gen-files.sh`): Er kann ein Zertifikat installieren und sonst nichts. Der Host-Key des Geräts ist aus dem Inventar festgenagelt.
- **Zugriff:** gruffis Firewall-Regeln ursalia → Gerät auf tcp 22 und 443 (aus denselben Inventar-Diensten); für ein Gerät mit `mesh`-Endpunkt stattdessen eine NetBird-Policy (cubbi: `ursalia-to-cubbi`). Der Proxy ist über die NetBird-Policy `shelly-runner-acme` erreichbar, die ursalia abdeckt.
- **Metriken und Alarme:** `nixlab_luci_cert_push_synced`, `_push_success`, `_not_after_timestamp_seconds`; Alarm `LuciCertNotSynced`. Die Erneuerung des Zertifikats selbst überwacht `CertExpiring`, einen stillen Timer `TextfileWriterStale`.

## Ein neues Gerät { #new-device }

1. Inventar: ein Dienst `luci-<Host>-web` mit einem `lan`-Endpunkt (dem Namen) und `"hosts": ["<Host>"]`; der Host braucht `sshHostKeys` und eine feste IPv4-Adresse. Über das Mesh erreicht: stattdessen ein `mesh`-Endpunkt mit dem Peer-Namen, keine feste Adresse, eine NetBird-Policy ursalia → Gerät auf 22 und 443; `just gruffi-dns-apply` und gruffis Regeln entfallen dann.
2. `just desec-names` (der Name kommt in grammis Token), `just desec-apply`, `just dns-gen` (der CAA-Pin), `just dns-push`, `just gruffi-dns-apply` (der A-Record).
3. grammi (Allow-Liste des Kontos), gruffi (Firewall-Regeln) und ursalia ausrollen.
4. Das Gerät braucht den Installer und den öffentlichen Schlüssel des Runners: ein neues Image (für die Access Points und cubbi: `openwrt/ap/gen-files.sh` und `openwrt/cubbi/gen-files.sh` legen `/usr/libexec/luci-cert-install` und die `authorized_keys`-Zeile an; `openwrt/gs1900-8hp/gen-files.sh` tut das nicht, Switches brauchen vorerst den manuellen Weg) oder von Hand: `openwrt/luci-cert-install.sh` nach `/usr/libexec/luci-cert-install` kopieren (Modus 755) und `restrict,command="/usr/libexec/luci-cert-install" <Inhalt von hosts/ursalia/luci-cert-push.pub>` in `/root/.ssh/authorized_keys` eintragen.
5. Prüfen: `systemctl start luci-cert-push` auf ursalia, dann verifiziert `curl -sv https://<Name>/`, und `nixlab_luci_cert_push_synced` ist 1.

## Erste Einrichtung { #setup }

`just luci-cert-push-setup` erzeugt das Proxy-Passwort und den SSH-Schlüssel und schreibt `hosts/ursalia/luci-cert-push.yaml`, `hosts/ursalia/luci-cert-push.pub` und `hosts/grammi/dns01proxy-luci.yaml`. Solange die erste Datei fehlt, tut das ursalia-Modul nichts. Danach: grammi ausrollen (das Konto), `just dns-gen` und `just dns-push` (der CAA-Pin zuerst), ursalia ausrollen.

Weiter mit: [Netzwerk](../explanation/network.md).
