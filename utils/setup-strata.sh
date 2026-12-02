#!/bin/sh
set -eu

strata_version="0.2.24"

if ! command -v jq >/dev/null 2>&1; then
  echo "Missing required command: jq" >&2
  exit 1
fi

root="$(cd "$(dirname "$0")/.." && pwd)"
destination="$root/.strata"
if [ -e "$destination" ]; then
  echo "$destination already exists; move it aside before preparing the bundle again." >&2
  exit 1
fi

staging="$(mktemp -d "$root/.strata.XXXXXXXX")"
trap 'rm -rf -- "$staging"' EXIT

download_bundle() {
  curl -fL --retry 3 \
    "https://api.github.com/repos/$1/releases/tags/v${strata_version}" \
    -o "$staging/release.json"
  asset="$(jq -ce --arg pattern "$2" '
    [.assets[] | select(.name | test($pattern))]
    | if length == 1 then .[0]
      else error("Expected exactly one release asset matching " + $pattern)
      end
    | if (.digest // "" | test("^sha256:[a-fA-F0-9]{64}$"))
      then .
      else error("Missing or invalid GitHub SHA-256 digest for " + .name)
      end
  ' "$staging/release.json")"
  url="$(printf '%s\n' "$asset" | jq -er '.browser_download_url')"
  checksum="$(printf '%s\n' "$asset" | jq -r '.digest | ltrimstr("sha256:")')"
  curl -fL --retry 3 "$url" -o "$3"
  printf '%s  %s\n' "$checksum" "$3" | sha256sum -c -
}

download_bundle julianxhokaxhiu/StrataCI \
  '^strata-engine-.+-linux-x86_64-hip-gfx1150\.tar\.gz$' "$staging/engine.tar.gz"
download_bundle Niko1221/Strata \
  '^strata-control-.+-linux-x86_64\.tar\.gz$' "$staging/control.tar.gz"
rm "$staging/release.json"

mkdir "$staging/engine" "$staging/control"
tar -xzf "$staging/engine.tar.gz" -C "$staging/engine" --no-same-owner
tar -xzf "$staging/control.tar.gz" -C "$staging/control" --no-same-owner
test -x "$staging/engine/strata"
test -x "$staging/control/python/bin/python3"
printf 'v%s\n' "$strata_version" > "$staging/version.txt"
rm "$staging/engine.tar.gz" "$staging/control.tar.gz"

image="$(docker compose -f "$root/docker-compose.common.yml" config --images lemonade)"
image="$(printf '%s\n' "$image" | sort -u)"
docker run --rm --user 0:0 --entrypoint chown \
  --mount "type=bind,src=$staging/control,dst=/control" \
  "$image" -R 10001:10001 /control
chmod 755 "$staging"
mv "$staging" "$destination"
trap - EXIT
echo "Prepared $destination"
