# WLAN- und DNS-Profile für Apple-Geräte

`just apple-profile` schreibt ein Konfigurationsprofil (`.mobileconfig`) für ein Apple-Gerät: sein WLAN oder mit `--dns` verschlüsseltes DNS für unterwegs. Installiert wird es von Hand, einen MDM-Server gibt es nicht ([admin/nixlab#2267](https://github.com/admin/nixlab/issues/2267)). Code: `scripts/apple-profile.py`.

## WLAN-Datei erzeugen

Auf gusto, im Repo:

```sh
just apple-profile iphone-example ~/Downloads
```

- Das Gerät ist ein Host in `inventory.json`: ein Mac-Laptop, ein iPhone, ein iPad oder ein Apple TV mit genau einer WLAN-Schnittstelle. Sein Netz dort bestimmt die SSID: `home-private` ist `homelab`, `home-iot` ist `gummiglen` (`openwrt/wlans.nix`).
- Das Passwort kommt aus `openwrt/gruffi/secrets.yaml`, nötig ist also der Workstation-Schlüssel (YubiKey oder 1Password).
- Bei einem Gerät mit DHCP-Reservierung schaltet das Profil die private WLAN-Adresse ab, weil die Reservierung für die Hardware-Adresse gilt. Bei allen anderen überlässt es sie dem Gerät. Mit `--private-address` wählst du selbst, siehe unten.
- `--json` gibt stattdessen Pfad, Kennungen und Bausteine aus (`schemaVersion` 1), nie das Passwort.

!!! note "Die Datei enthält das Passwort im Klartext"
    Der Befehl schreibt nicht in einen Git-Checkout. Lösche die Datei nach dem Installieren, auch auf dem Gerät.

## Private WLAN-Adresse

```sh
just apple-profile iphone-example ~/Downloads --private-address off
```

Apples Profilformat hat dafür nur einen Schalter, an oder aus:

| Wert | Was das Profil macht |
| --- | --- |
| `off` | Schaltet die private Adresse ab, das Gerät nutzt seine Hardware-Adresse. |
| `fixed` | Schaltet die private Adresse ein. Bei einem neuen Netz mit starker Verschlüsselung, wie allen unseren, nimmt das Gerät dann von selbst **Fest** (Fixed). |
| `rotating` | Schaltet die private Adresse ein. **Rotierend** (Rotating) kann kein Profil wählen: Stell es nach dem Installieren von Hand auf dem Gerät ein, der Befehl weist darauf hin. |

- Mit `fixed` oder `rotating` greift eine DHCP-Reservierung nicht mehr, das Gerät bekommt eine andere IP-Adresse. Der Befehl warnt davor.
- Kannte das Gerät das WLAN schon, oder ist es ein Mac, prüf den Wert nach dem Installieren: Apple beschreibt das Einschalten nur für iOS, watchOS und visionOS. Auf dem Gerät lässt er sich jederzeit ändern.
- Nicht beim Apple TV: tvOS hat keinen solchen Schalter.
- Gib die Option wieder an, wenn du die Datei neu erzeugst, zum Beispiel für ein neues Passwort.

## DNS-Datei erzeugen { #dns }

```sh
just apple-profile iphone-example ~/Downloads --dns
```

Das schreibt ein zweites, eigenes Profil, `iphone-example-dns.mobileconfig`. Es ist für die Zeit, in der NetBird aus ist: Das Gerät schickt seine DNS-Anfragen dann über TLS an Freifunk München (`resolvers.nix`), ohne die Filter von AdGuard.

- **Geräte:** iPhone, iPad und Mac ab Version 27. Apple TV und Watch haben keine solche Einstellung, der Befehl lehnt sie ab.
- **Kein Geheimnis:** Die Datei braucht keinen Workstation-Schlüssel und enthält kein Passwort.
- **Zu Hause:** Im WLAN `homelab` ist die Einstellung aus, AdGuard antwortet wie bisher. Die Regel richtet sich nach dem WLAN-Namen. Am Kabel oder in einem anderen WLAN zu Hause ist die Einstellung an.
- **Mit NetBird:** Das DNS von NetBird hat Vorrang: Mesh-Namen lösen auf, und AdGuard sieht die Anfragen (getestet auf iphone-example, 2026-12-24). Apples Schema kennt dafür keine Regel, nach einem großen Update von iOS oder NetBird also noch einmal prüfen.
- **Rückfall:** `AllowFailover` ist an. Antwortet Freifunk München nicht, nutzt das Gerät den DNS-Server des Netzes, in dem es ist, unverschlüsselt und ohne Hinweis. Ohne den Rückfall gäbe es in einem Netz, das DNS über TLS sperrt, gar kein DNS, und die Anmeldeseite eines Hotel-WLANs ginge vielleicht nicht auf.

## Installieren

### iPhone, iPad

1. Die Datei per AirDrop schicken und annehmen.
2. Einstellungen öffnen, **Profil geladen** antippen (oder Allgemein > VPN und Geräteverwaltung).
3. **Installieren** antippen, den Code eingeben und die Warnung bestätigen: Das Profil ist nicht signiert.

### Mac

1. Die Datei doppelklicken.
2. System Settings > General > Device Management öffnen, das Profil doppelklicken und installieren.

### Apple TV

Die Datei mit Apple Configurator auf dem Mac installieren, mit dem das Apple TV gekoppelt ist. Nicht **Prepare** wählen: Das löscht das Gerät.

## Ändern oder entfernen

- **Neues Passwort oder neuer DNS-Server:** Datei neu erzeugen und genauso installieren. Die Kennungen bleiben gleich, sie ersetzt also das installierte Profil.
- **Entfernen:** Das Profil dort löschen, wo es aufgeführt ist. WLAN und DNS sind eigene Profile, eins kann also ohne das andere weg. Ohne das WLAN-Profil vergisst das Gerät dieses WLAN, außer es kennt es auch vom Verbinden von Hand.

## Arbeitsgeräte

Der Befehl funktioniert auch für die Geräte unter dem MDM des Arbeitgebers. Dieses MDM kann von Hand installierte Profile verbieten und die installierten mit Namen auflisten. Sind sie verboten, das WLAN von Hand verbinden (`just wifi-qr homelab`).

Das DNS-Profil kann dem VPN des Arbeitgebers in die Quere kommen: Namen, die es nur dort gibt, lösen dann vielleicht nicht auf. Der Befehl gibt dazu einen Hinweis aus. Passiert das, das DNS-Profil entfernen.
