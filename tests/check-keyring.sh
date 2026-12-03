#!/bin/sh
# Prüft die Schlüsseldateien des Pakets havora-archive-keyring:
# - genau die erwarteten Fingerprints (Primärschlüssel nur [C], Unterschlüssel
#   apt und iso nur [S]), keine weiteren Schlüssel oder Unterschlüssel,
# - nichts davon zurückgezogen oder abgelaufen (Warnung ab WARN_DAYS Tagen
#   vor dem Ablauf),
# - .gpg ist binär (apt verlangt das für Signed-By mit Endung .gpg) und
#   enthält denselben Schlüssel wie die .asc.
# $1: Verzeichnis mit havora-archive-keyring.gpg und .asc
#     (Standard: /usr/share/keyrings)
set -eu
dir=${1:-/usr/share/keyrings}
warn_days=${WARN_DAYS:-180}

primary=9537890BC69E3419A2E3CA0C6E92D64E1128A6EF
sub_apt=74F33C14BF4C1605B987512DFA6EF350F69278A8
sub_iso=13D033FBBD718A1C82916C7DF4D56ACF069DAD6C

fail() { echo "FEHLER: $*" >&2; exit 1; }

GNUPGHOME=$(mktemp -d)
export GNUPGHOME
trap 'rm -rf "${GNUPGHOME:?}"' EXIT

gpg_file=$dir/havora-archive-keyring.gpg
asc_file=$dir/havora-archive-keyring.asc
test -s "$gpg_file" || fail "$gpg_file fehlt"
test -s "$asc_file" || fail "$asc_file fehlt"

# Binär: erstes Byte ist ein OpenPGP-Paketkopf (Bit 7 gesetzt), kein
# "-----BEGIN"
first=$(od -An -tu1 -N1 "$gpg_file" | tr -d ' ')
[ "$first" -ge 128 ] || fail "$gpg_file ist nicht binär (erstes Byte $first)"
grep -q -- '-----BEGIN PGP PUBLIC KEY BLOCK-----' "$asc_file" \
	|| fail "$asc_file ist kein ASCII-armierter Schlüssel"

# .gpg und .asc enthalten denselben Schlüssel (bitgleich nach dearmor)
gpg --batch --quiet --dearmor <"$asc_file" >"$GNUPGHOME/asc.gpg"
cmp -s "$GNUPGHOME/asc.gpg" "$gpg_file" \
	|| fail ".gpg und .asc enthalten nicht denselben Schlüssel"

now=$(date +%s)
limit=$((now + warn_days * 86400))
cols=$(gpg --batch --quiet --with-colons --with-subkey-fingerprints \
	--fixed-list-mode --show-keys "$gpg_file")

# Erwartete Liste: Typ, Fingerprint, Fähigkeiten
expected=$(printf 'pub %s C\nsub %s S\nsub %s S\n' "$primary" "$sub_apt" "$sub_iso")
actual=$(printf '%s\n' "$cols" | awk -F: '
	$1 == "pub" || $1 == "sub" { typ = $1; cap = $12; val = $2; ex = $7; next }
	$1 == "fpr" && typ != "" {
		# Fähigkeiten ohne Großbuchstaben der Gesamtschlüssel-Zusammenfassung
		c = cap; gsub(/[A-Z]/, "", c); if (c == "") c = cap; else c = toupper(c)
		print typ, $10, c, val, ex; typ = ""
	}')
got=$(printf '%s\n' "$actual" | awk '{ print $1, $2, $3 }')
if [ "$got" != "$expected" ]; then
	echo "erwartet:" >&2; printf '%s\n' "$expected" >&2
	echo "gefunden:" >&2; printf '%s\n' "$got" >&2
	fail "Fingerprints oder Fähigkeiten weichen ab"
fi

printf '%s\n' "$actual" | while read -r typ fpr cap val exp; do
	case $val in
	r) fail "$typ $fpr ist zurückgezogen" ;;
	e) fail "$typ $fpr ist abgelaufen" ;;
	esac
	if [ -n "$exp" ]; then
		[ "$exp" -gt "$now" ] || fail "$typ $fpr ist abgelaufen ($(date -u -d "@$exp" +%F))"
		if [ "$exp" -lt "$limit" ]; then
			echo "::warning::$typ $fpr läuft am $(date -u -d "@$exp" +%F) ab – Ablauf verlängern und neue Paketversion"
		fi
	fi
	echo "OK $typ $fpr [$cap]${exp:+ bis $(date -u -d "@$exp" +%F)}"
done
echo "Schlüsselprüfung OK ($dir)"
