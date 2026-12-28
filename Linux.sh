#!/bin/sh
set -eu
cd "$(dirname "$0")"
out=live_forever_v1.23.0_linux_x64.zip
expected=e4a3156a6c385f8f5d9a3951943df9bde19dfff7b8e73ebf27c8b87312831fdc
if [ ! -e "$out" ]; then
    tmp=$(mktemp "./$out.XXXXXX")
    trap 'rm -f -- "$tmp"' EXIT
    cat live_forever_v1.23.0_linux_x64.zip.part00 live_forever_v1.23.0_linux_x64.zip.part01 live_forever_v1.23.0_linux_x64.zip.part02 live_forever_v1.23.0_linux_x64.zip.part03 live_forever_v1.23.0_linux_x64.zip.part04 live_forever_v1.23.0_linux_x64.zip.part05 live_forever_v1.23.0_linux_x64.zip.part06 live_forever_v1.23.0_linux_x64.zip.part07 live_forever_v1.23.0_linux_x64.zip.part08 > "$tmp"
    printf '%s  %s\n' "$expected" "$tmp" | sha256sum -c -
    ln "$tmp" "$out"
fi
printf '%s  %s\n' "$expected" "$out" | sha256sum -c -
printf 'Extract %s to a new directory and run ./LiveForever.x86_64\n' "$out"
