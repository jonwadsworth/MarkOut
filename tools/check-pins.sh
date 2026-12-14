#!/usr/bin/env bash
# Checks that the release pins match the files they describe. Run before tagging a release;
# CI runs it on every push. Usage: tools/check-pins.sh [tag]
set -euo pipefail
cd "$(dirname "$0")/.."
fail=0

script_hash=$(sha256sum markout.ps1 | cut -d' ' -f1)
pinned_hash=$(sed -n "s/^\$ScriptSha256 *= *'\([0-9a-f]\{64\}\)'.*/\1/p" install.ps1)
if [[ "$script_hash" != "$pinned_hash" ]]; then
  echo "install.ps1 \$ScriptSha256 is '$pinned_hash' but markout.ps1 hashes to '$script_hash'"; fail=1
fi

script_version=$(sed -n 's/^# Version: *\([0-9][0-9.]*\).*/\1/p' markout.ps1)
pinned_version=$(sed -n "s/^\$Version *= *'\([0-9][0-9.]*\)'.*/\1/p" install.ps1)
if [[ -z "$script_version" || "$script_version" != "$pinned_version" ]]; then
  echo "markout.ps1 version '$script_version' does not match install.ps1 \$Version '$pinned_version'"; fail=1
fi

if [[ $# -ge 1 && "$1" != "v$pinned_version" ]]; then
  echo "Tag '$1' does not match install.ps1 \$Version '$pinned_version'"; fail=1
fi

# The install page shows the same release and hash.
if ! grep -q "releases/download/v$pinned_version/install.ps1" install.html || ! grep -q "$script_hash" install.html; then
  echo "install.html does not show release v$pinned_version and SHA-256 $script_hash"; fail=1
fi

# Every local script with an integrity attribute must match its file.
while read -r src sri; do
  [[ -f "$src" ]] || { echo "index.html loads $src, which does not exist"; fail=1; continue; }
  actual="sha384-$(openssl dgst -sha384 -binary "$src" | base64 -w0)"
  if [[ "$actual" != "$sri" ]]; then echo "$src integrity is $sri but the file is $actual"; fail=1; fi
done < <(grep -o '<script src="[^"]*" integrity="[^"]*"' index.html | sed 's/<script src="\([^"]*\)" integrity="\([^"]*\)"/\1 \2/')

if [[ $fail -ne 0 ]]; then exit 1; fi
echo "Pins OK: markout.ps1 v$pinned_version sha256 $pinned_hash"
