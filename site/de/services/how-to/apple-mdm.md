# Apple-Geräte mit dem MDM-Server verwalten

NanoHUB auf grammi verwaltet Apple-Geräte über Apples MDM-Protokoll: Es installiert Profile und liest Geräteinformationen. Es ist ein Pilot mit einem Apple TV, `apple-tv-schlafzimmer` (admin/nixlab#2268).

## Wo was liegt

| Was | Wo |
| --- | --- |
| Paket, Modul | `pkgs/nanohub.nix`, `modules/nanohub` |
| Host-Teil, öffentliche Routen, Probe | `hosts/grammi/nanohub.nix` |
| Öffentliche Pfade | `terraform/netbird/reverse-proxy.tf` (`mdm_paths`) |
| Zertifikate (öffentlich) | `secrets/mdm-ca.crt`, `mdm-intermediate.crt`, `mdm-webhook.crt`, `mdm-push.pem` |
| Schlüssel (sops) | `hosts/grammi/nanohub.yaml`, `secrets/mdm-push.yaml`, `secrets/mdm-ca.yaml` (Root-Schlüssel, nie auf einem Host) |
| Dashboard | Apps / Apple MDM |
| VM-Test | `just test-vm nanohub` |

## Was öffentlich ist

Ein Gerät kann sich nicht am Proxy anmelden, deshalb sind zwei Routen von `mdm.homelab.example` offen:

- `PUT /mdm/`: nimmt nur Nachrichten an, die mit einem Zertifikat unserer CA signiert sind.
- `/scep/mdm`: gibt einem Gerät sein Zertifikat, gegen ein Einmalpasswort, das eine Stunde gilt.

Alles andere ist ein 404, auch nach dem Login und aus dem Mesh. Die API ist nur für root auf grammi.

Der Server darf Profile installieren und Informationen lesen. Sperren oder löschen darf er ein Gerät nicht: Diese Rechte fehlen im Profil, und Apple erlaubt nicht, sie später zu ergänzen.

## Ein Gerät registrieren

1. Auf dem Mac ein Profil erzeugen. Der Name ist der des Geräts in `inventory.json`:

    ```bash
    ssh grammi sudo nanohub-enroll apple-tv-schlafzimmer > ~/Downloads/apple-tv-schlafzimmer.mobileconfig
    ```

2. Innerhalb einer Stunde auf dem Gerät installieren, auf einem Apple TV mit dem Apple Configurator auf dem Mac.
3. Das Dashboard zeigt nach höchstens fünf Minuten ein Gerät mehr.
4. Die Datei löschen. Bis sie benutzt oder eine Stunde alt ist, registriert sich damit jeder, der sie hat.

Zum Abmelden das Profil auf dem Gerät entfernen.

## Wenn ein Zertifikat abläuft

Der Alarm MdmCertificateExpiring kommt 30 Tage vorher und nennt das Zertifikat.

- **push:** im Apple Push Certificates Portal mit demselben Apple Account erneuern, nie ein neues anlegen: Das hätte ein anderes Topic, und jedes Gerät müsste neu registriert werden. `secrets/mdm-push.pem` ersetzen, grammi deployen.
- **device:** mit `nanohub-enroll` ein neues Profil erzeugen und auf dem Gerät installieren. Noch nicht ausprobiert; lehnt das Gerät es ab, vorher das alte Profil entfernen.
- **scep, webhook:** gültig bis 2031, die Root-CA bis 2036. Ein Rezept zum Erneuern gibt es noch nicht. Beide sind von der Root-CA signiert, die Geräte bleiben also registriert.
