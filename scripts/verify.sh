#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# Read the detached signature (base64) from stdin. Never read tar members before gpgv.
set -euo pipefail
keyring=$1
archive=$2
name=$3
version=$4
fingerprint=882DCFE48E2051D48E2562ABF3B607488DB35A47

status=$(base64 --decode | gpgv --keyring "$keyring" --status-fd 1 - "$archive")
if ! grep -Fq "[GNUPG:] VALIDSIG $fingerprint " <<< "$status"; then
    echo "Unexpected signing key for $name" >&2
    exit 1
fi

info=$(tar --zstd -xOf "$archive" .PKGINFO)
check_field() {
    local field=$1 expected=$2
    if [[ $(grep "^$field = " <<< "$info") != "$field = $expected" ]]; then
        echo "Unexpected .PKGINFO for $name: expected $field = $expected" >&2
        exit 1
    fi
}
check_field pkgname "$name"
check_field pkgver "$version"
check_field arch x86_64
