# havora-archive-keyring

Öffentlicher OpenPGP-Schlüssel des Paketarchivs von Havora Workspace als Debian-Paket, nach dem Vorbild von `debian-archive-keyring`. Das Paket ist auf jedem Havora-Server installiert (`havora-host` hängt davon ab).

## Zweck

Mit diesem Schlüssel sind signiert:

- die Paketquellen auf `apt.havora-it.de` (Kanäle `testing`, `beta`, später `stable`; `InRelease`/`Release.gpg`),
- die Installations-ISO bzw. ihre Prüfsummen.

Das Paket installiert:

| Datei | Format | Verwendung |
|---|---|---|
| `/usr/share/keyrings/havora-archive-keyring.gpg` | binär | `Signed-By:` in deb822-Quellen (`/etc/apt/sources.list.d/havora.sources`) |
| `/usr/share/keyrings/havora-archive-keyring.asc` | ASCII-armiert | zum Ansehen, Weitergeben und Prüfen von Hand |

Der Schlüssel landet bewusst **nicht** in `/etc/apt/trusted.gpg.d/`: Er gilt nur für die Quellen, die ihn per `Signed-By` nennen, nicht für Debian oder `apt.bashclub.org`. Beispiel:

```
Types: deb
URIs: https://apt.havora-it.de/beta
Suites: trixie-beta
Components: main
Signed-By: /usr/share/keyrings/havora-archive-keyring.gpg
```

Der Schlüssel ist derselbe wie `keys/havora-archive-keyring.asc` in `havora-infra` und unter `https://apt.havora-it.de/keys/havora-archive-keyring.asc`. Der geheime Teil liegt nie in Git oder in Forgejo-Secrets.

## Fingerprints

Primärschlüssel: „Havora Workspace Archive Signing Key <security@havora-it.de>“, ed25519, nur Zertifizieren, gültig bis 2031-12-02.

| Schlüssel | Fingerprint | Fähigkeit | gültig bis |
|---|---|---|---|
| Primärschlüssel | `9537 890B C69E 3419 A2E3  CA0C 6E92 D64E 1128 A6EF` | [C] | 2031-12-02 |
| Unterschlüssel apt | `74F3 3C14 BF4C 1605 B987  512D FA6E F350 F692 78A8` | [S] | 2028-12-02 |
| Unterschlüssel iso | `13D0 33FB BD71 8A1C 8291  6C7D F4D5 6ACF 069D AD6C` | [S] | 2028-12-02 |

Prüfen:

```
gpg --show-keys --with-subkey-fingerprints /usr/share/keyrings/havora-archive-keyring.gpg
```

## Schlüsselwechsel

Jede Änderung am Schlüssel kommt als **neue Paketversion**; die Server holen sie mit den automatischen Updates. Die Quellen (`Signed-By`) bleiben unverändert, nur der Inhalt der Datei ändert sich.

- **Ablauf verlängern** (Unterschlüssel laufen 2028-12-02 ab, der Primärschlüssel 2031-12-02): Ablaufdatum mit dem Primärschlüssel verlängern, öffentlichen Schlüssel neu exportieren (`.asc` und `.gpg`), Paket mit neuer Version veröffentlichen – rechtzeitig, **vor** dem Ablauf, damit jeder Server die neue Version noch mit dem alten Stand prüfen kann. Der Test warnt ab 180 Tagen vor dem Ablauf.
- **Neuer Unterschlüssel** (z. B. Tausch des apt-Unterschlüssels): Unterschlüssel zum selben Primärschlüssel hinzufügen, Paket veröffentlichen, erst danach mit dem neuen Unterschlüssel signieren. Den alten Unterschlüssel erst zurückziehen, wenn alle Server die neue Paketversion haben.
- **Neuer Primärschlüssel**: Eine Zeit lang **beide** Schlüssel im Paket ausliefern (beide Zertifikate in derselben Keyring-Datei), weiter mit dem alten signieren, bis alle Server die Version mit beiden Schlüsseln haben (mindestens ein Update-Zyklus plus Puffer für ausgeschaltete Server), dann auf den neuen umstellen und den alten erst in einer späteren Version entfernen. Die erwarteten Fingerprints in `tests/check-keyring.sh` und in dieser Datei werden in jedem Schritt mit angepasst.

Bei Verdacht auf Kompromittierung des geheimen Schlüssels: sofort melden (security@havora-it.de) und den Schlüsselwechsel wie oben, aber ohne Übergangszeit für den betroffenen Schlüssel.

## Version

Paketversion nach dem Schema der übrigen Havora-Pakete (`0.<minor>.<patch>`, `debian/changelog`), nicht als Datum wie bei `debian-archive-keyring`: `version-bump.sh` und `publish` aus freehold-ci und die Freigabe nach `beta` arbeiten mit dieser Form, und Tags `v<version>` setzt die CI wie bei havora-core. Ein späterer Wechsel auf eine Datumsversion (`2027.x`) wäre ohne Epoche möglich, weil sie höher sortiert.

## Aufbau und Tests

```
keys/havora-archive-keyring.asc   Schlüssel ASCII-armiert (bitgleich havora-infra)
keys/havora-archive-keyring.gpg   derselbe Schlüssel binär (gpg --dearmor)
tests/check-keyring.sh [dir]      Fingerprints, Fähigkeiten, Ablauf, .gpg == dearmor(.asc)
tests/ci.sh                       shellcheck, Paketbau, lintian, Prüfung im gebauten Paket und nach der Installation
```

Lokal (Wegwerf-Container): `podman run --rm -v "$PWD":/src:ro,Z debian:trixie sh /src/tests/ci.sh /src`

Die CI (`.forgejo/workflows/test.yml`) veröffentlicht bei Push auf `main` nach `havora-testing` (freehold-ci `publish`) und setzt den Tag `v<version>`.

## Zielgruppe und bestimmungsgemäße Verwendung

Havora Workspace ist eine Software für Unternehmen, Selbstständige und Organisationen (Unternehmer im Sinne von § 14 BGB). Sie ist dafür bestimmt, von fachkundigem Personal oder einem IT-Dienstleister auf einem eigenen Server installiert und betrieben zu werden, und ausschließlich für berufliche Zwecke gedacht. Ein Angebot an Verbraucher besteht nicht.

Der Quellcode in diesem Repository wird unentgeltlich unter der AGPL-3.0-or-later veröffentlicht, ohne Gewährleistung im Rahmen dieser Lizenz. Wer die Software aus diesem Repository selbst installiert und betreibt, tut das in eigener Verantwortung; Support, Updates und Betrieb sind nur Gegenstand eines gesonderten Vertrags mit Spille IT Solutions oder einem anderen Dienstleister.

Eine Haftung ist ausgeschlossen, soweit dies gesetzlich zulässig ist; die zwingende gesetzliche Haftung, insbesondere nach dem Produkthaftungsgesetz, bleibt unberührt.

### Sicherheitsregeln

Der Betrieb setzt voraus, dass der Betreiber diese Regeln einhält:

- Betrieb nur mit eingerichteter und regelmäßig geprüfter Datensicherung.
- Automatische Updates und Snapshots nicht abschalten.
- Dienste nur bewusst nach außen freigeben.

Einzelheiten stehen im Handbuch für Administratoren unter „Sicherheitskonzept“ (freehold-docs: `handbuch/admin/sicherheitskonzept.md`).

### Sicherheitslücken melden

Vermutete Sicherheitslücken bitte vertraulich an security@havora-it.de melden, nicht als öffentliches Ticket. Ablauf und unterstützte Versionen stehen in [SECURITY.md](SECURITY.md).

### Intended use

Havora Workspace is intended for businesses, self-employed professionals and organisations, for professional use only, installed and operated by qualified staff or an IT service provider. It is not offered to consumers. The source code is published free of charge under AGPL-3.0-or-later without warranty as set out in that licence; self-installation from this repository is at your own responsibility. Liability is excluded to the extent permitted by law; mandatory statutory liability, in particular under product liability law, remains unaffected.

Security rules for operators: run the server only with a configured and regularly tested backup; do not disable automatic updates and snapshots; expose services to the internet only deliberately. Details: administrator handbook, “Security concept” (freehold-docs: `handbuch/admin/sicherheitskonzept.md`).

Please report suspected vulnerabilities privately to security@havora-it.de, not as a public issue; see [SECURITY.md](SECURITY.md).

## Lizenz

AGPL-3.0-or-later
