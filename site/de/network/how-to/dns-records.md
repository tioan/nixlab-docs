# Öffentliche DNS-Records anlegen

Die öffentlichen Zonen (`homelab.example`, `personal.example`, `family.example`, `short.homelab.example`) liegen bei deSEC und werden aus `dns/` mit DNSControl geschrieben. Ein Teil der Records entsteht aus den Host-Konfigurationen (`dns/generated.js`, seit admin/nixlab#839), der Rest steht von Hand in `dns/dnsconfig.js`. Zuerst entscheiden, wohin ein neuer Record gehört.

## Wohin gehört der Record?

| Der Name … | Wohin | Beispiel |
| --- | --- | --- |
| ist ein Dienst auf einem Host, in dessen Domain | `lab.dnsAliases."<fqdn>"` in der Konfiguration des Hosts (CNAME auf den Host) | `s3.aldrin.homelab.example` in `hosts/aldrin/garage.nix` |
| gehört zu einem Host, ist aber kein CNAME in seiner Domain (Apex, andere Zone, TXT, MX …) | `services.dnscontrol.records` in der Konfiguration des Hosts | `short.homelab.example` A/AAAA in `hosts/aldrin/shortener.nix` |
| ist ein Dienst hinter dem NetBird-Reverse-Proxy | `hosts/grammi/proxy-services.json` bzw. `terraform/netbird/proxy-names.json` | siehe [Neuen Dienst veröffentlichen](../../services/how-to/new-service.md) |
| gehört zu keinem Host (Mail, Verifizierungs-TXT, Delegation, fremder Dienst) | von Hand in `dns/dnsconfig.js` | Mailbox.org, Nabu Casa `home`, `dyn` |

Die A/AAAA-Records eines Hosts selbst kommen aus `lab.publicAddress` (`modules/dns-lab.nix`) und brauchen keinen eigenen Eintrag. CAA-Records ebenfalls nicht: Sie entstehen aus `services.acmeCaa.clients` (`modules/dns-caa.nix`).

Faustregel: Verschwindet der Record, wenn der Host oder Dienst verschwindet, gehört er in die Konfiguration des Hosts. Nur was zu keinem Host gehört, kommt in `dnsconfig.js`.

## Ein Name für einen Dienst auf einem Host

In der Konfiguration des Hosts, zum Beispiel `hosts/aldrin/garage.nix`:

```nix
lab.dnsAliases."s3.aldrin.homelab.example" = { };
# oder mit eigener TTL:
lab.dnsAliases."s3.aldrin.homelab.example".ttl = 3600;
```

Daraus wird `CNAME("s3.aldrin", "aldrin")` in `homelab.example`. Der Name muss in `networking.domain` des Hosts liegen, sonst schlägt eine Assertion fehl.

## Andere Records eines Hosts

Alles, was kein CNAME in der Domain des Hosts ist, über `services.dnscontrol.records` (Option aus `admin/nixos-dnscontrol`). Beispiel aus `hosts/aldrin/shortener.nix`, die Apex einer eigenen Zone auf die öffentliche Adresse des Hosts:

```nix
services.dnscontrol.records = [
  {
    zone = "short.homelab.example";
    name = "@";
    type = "A";
    value = config.lab.publicAddress.ipv4;
  }
];
```

Felder: `zone` (muss in `dnsconfig.js` mit `D()` angelegt sein), `name` (relativ zur Zone, `@` für die Apex), `type`, `value` (Ziel ohne Punkt am Ende ist relativ zur Zone), bei MX `priority`, optional `ttl`. Werte aus der Konfiguration ableiten, nicht abschreiben.

## Records, die zu keinem Host gehören

Direkt in `dns/dnsconfig.js`, im `D()`-Block der Zone, vor `END`:

```js
D("homelab.example", REG_HOSTINGDE,
	// ...
	TXT("_github-pages-challenge-admin", "abc123"),
	CNAME("status", "stats.uptimerobot.com."),
END);
```

Ein Ziel außerhalb der Zone braucht den Punkt am Ende. Kurzer Kommentar darüber, wofür der Record ist – bei Verifizierungs-TXTs vor allem, für welchen Dienst, damit er später gefunden und gelöscht werden kann.

## Zertifikate für Namen in der Zone eines anderen Kontos

Das deSEC-Token eines Hosts gehört zu einem Konto (`terraform/desec-accounts.json`); lego nimmt ein Token pro Host. Ein Zertifikatsname in einer Zone eines anderen Kontos – aldrins `mta-sts.remote.example` im Konto des Remote (admin/nixlab#623) – braucht keinen Handgriff: `modules/acme.nix` delegiert die Challenge in den eigenen Namen des Hosts (`dns01.delegation`, `modules/dns01-names.nix`):

```
_acme-challenge.mta-sts.remote.example  CNAME  _acme-challenge.mta-sts.remote.example.aldrin.homelab.example.
```

Den CNAME erzeugt `just dns-gen`, das TXT am Ziel kommt mit `just desec-names` und `just desec-apply` in den Bereich des Host-Tokens; lego folgt dem CNAME. Der CAA-Pin bleibt unberührt: Er sitzt am Ende der CNAME-Kette des Namens selbst (`aldrin.homelab.example`). Löscht der Inhaber des anderen Kontos den CNAME, scheitert die Erneuerung dieses Namens (der Alarm für ablaufende Zertifikate meldet das) – so sperrt er den Host auch aus.

## Ablauf

1. Record anlegen wie oben.
2. Nur bei Records aus der Konfiguration: `just dns-gen` schreibt `dns/generated.js` neu.
3. Prüfen: `just dns-check` (offline) und `nix build .#checks.aarch64-darwin.dnsconfig .#checks.aarch64-darwin.dns-records` – `dns-records` schlägt fehl, solange `generated.js` nicht aktuell ist.
4. Committen, PR, mergen (`just merge <branch>`).
5. Im Hauptcheckout auf `main`: `just dns-push`. Es zeigt erst die Vorschau (dieselbe wie `just dns-preview`) und fragt dann. Nur bestätigen, wenn die Vorschau genau die erwarteten Änderungen zeigt.

Ein Host-Deploy ist für DNS nicht nötig; die Records gehen nur über `just dns-push` raus.

## Wenn die Prüfung `dnsconfig` fehlschlägt

```text
nixos-dnscontrol: records written by hand break the CAA placement:
  healthlog.homelab.example CNAME …: … - assumed for CAA of …
```

Die CAA-Pins werden ans Ende der CNAME-Kette jedes Namens gelegt. Dafür nimmt der Generator an, dass unter den Namen, die er kennt, nichts von Hand steht. Ein handgeschriebener CNAME oder Wildcard auf einen solchen Namen würde die Pins an die falsche Stelle bringen und Zertifikate verhindern. Lösung: den Record nicht in `dnsconfig.js` schreiben, sondern in die Konfiguration des Hosts (`lab.dnsAliases` oder `services.dnscontrol.records`) – dann sieht der Generator ihn.

## Record entfernen

Zeile in `dnsconfig.js` bzw. Option in der Host-Konfiguration löschen, dann wie oben (`just dns-gen` bei Records aus der Konfiguration). `just dns-push` zeigt die Löschung als `DELETE …`. Beispiel: die alte `_tailscale-challenge`-TXT, entfernt mit admin/nixlab#854.

Weiter mit: [Zertifikat für eine Shelly-Steckerleiste](shelly-strip-certificate.md).
