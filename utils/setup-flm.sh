#!/bin/sh
set -eu

flm_version=""

if [ -z "$flm_version" ]; then
  echo "FLM version must not be empty." >&2
  exit 1
fi

if [ "$(uname -s)" != Linux ] || [ "$(uname -m)" != x86_64 ]; then
  echo "The FLM HRX release requires Linux x86_64." >&2
  exit 1
fi
if ! command -v jq >/dev/null 2>&1; then
  echo "Missing required command: jq" >&2
  exit 1
fi

root="$(cd "$(dirname "$0")/.." && pwd)"
destination="$root/.flm"
if [ -e "$destination" ] || [ -L "$destination" ]; then
  echo "$destination already exists; move it aside before preparing the bundle again." >&2
  exit 1
fi

staging="$(mktemp -d "$root/.flm.XXXXXXXX")"
trap 'rm -rf -- "$staging"' EXIT

curl -fL --retry 3 \
  "https://api.github.com/repos/julianxhokaxhiu/FastFlowLM/releases/tags/v${flm_version}" \
  -o "$staging/release.json"
asset="$(jq -ce --arg name "HRX_fastflowlm_${flm_version}_linux.tar.gz" '
  [.assets[] | select(.name == $name)]
  | if length == 1 then .[0]
    else error("Expected exactly one release asset named " + $name)
    end
  | if (.digest // "" | test("^sha256:[a-fA-F0-9]{64}$"))
    then .
    else error("Missing or invalid GitHub SHA-256 digest for " + .name)
    end
' "$staging/release.json")"
url="$(printf '%s\n' "$asset" | jq -er '.browser_download_url')"
checksum="$(printf '%s\n' "$asset" | jq -r '.digest | ltrimstr("sha256:")')"
curl -fL --retry 3 "$url" -o "$staging/flm.tar.gz"
printf '%s  %s\n' "$checksum" "$staging/flm.tar.gz" | sha256sum -c -

mkdir "$staging/bundle"
tar -xzf "$staging/flm.tar.gz" -C "$staging/bundle" --no-same-owner
if [ ! -x "$staging/bundle/flm" ] || [ ! -x "$staging/bundle/flm-real" ] ||
   [ ! -r "$staging/bundle/lib/libhrx.so.0" ] || [ ! -d "$staging/bundle/xclbins" ]; then
  echo "The FLM HRX archive is missing required runtime files." >&2
  exit 1
fi
printf 'v%s\n' "$flm_version" > "$staging/bundle/version.txt"
chmod 755 "$staging/bundle"
mv "$staging/bundle" "$destination"
echo "Prepared $destination; run make up to apply it."
