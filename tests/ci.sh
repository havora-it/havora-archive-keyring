#!/bin/sh
# Lint, Paketbau und Installationstest in Debian (als root, verändert das
# System: nur in einem Wegwerf-Container). Aufruf im CI-Container oder
# lokal per podman (siehe README).
# $1: Quellverzeichnis (Standard: dieses Repo)
set -eu
src=$(cd "${1:-$(dirname "$0")/..}" && pwd)
apt-get update -qq
DEBIAN_FRONTEND=noninteractive apt-get install -qq -y --no-install-recommends \
	build-essential shellcheck debhelper devscripts lintian fakeroot gpg >/dev/null
cp -a "$src" /build && cd /build
shellcheck tests/*.sh
# Quelle im Repo
sh tests/check-keyring.sh keys
dpkg-buildpackage -us -uc -b >/dev/null
lintian --fail-on error,warning ../havora-archive-keyring_*.deb
# Gebautes Paket: Inhalt entpacken und prüfen
x=$(mktemp -d)
dpkg-deb -x ../havora-archive-keyring_*.deb "$x"
sh tests/check-keyring.sh "$x/usr/share/keyrings"
# Nur die beiden Schlüsseldateien (und die Doku), nichts unter /etc: der
# Schlüssel gilt nur für Quellen, die ihn per Signed-By nennen
files=$(dpkg-deb -c ../havora-archive-keyring_*.deb | awk '$1 !~ /^d/ { print $NF }' | grep -v '^\./usr/share/doc/')
want=$(printf '%s\n' ./usr/share/keyrings/havora-archive-keyring.asc ./usr/share/keyrings/havora-archive-keyring.gpg)
if [ "$(printf '%s\n' "$files" | sort)" != "$want" ]; then
	echo "FEHLER: unerwarteter Paketinhalt:" >&2
	printf '%s\n' "$files" >&2
	exit 1
fi
rm -rf "${x:?}"
# Installieren und am Zielort prüfen
DEBIAN_FRONTEND=noninteractive apt-get install -qq -y ../havora-archive-keyring_*.deb >/dev/null
sh tests/check-keyring.sh /usr/share/keyrings
test "$(stat -c %a /usr/share/keyrings/havora-archive-keyring.gpg)" = 644
echo "Installationstest OK"
