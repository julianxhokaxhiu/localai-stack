#!/bin/sh
set -eu

strata_version="0.2.34"

if [ -z "$strata_version" ]; then
  echo "Strata version must not be empty." >&2
  exit 1
fi

if ! command -v jq >/dev/null 2>&1; then
  echo "Missing required command: jq" >&2
  exit 1
fi

root="$(cd "$(dirname "$0")/.." && pwd)"
destination="$root/.strata"
if [ -e "$destination" ] || [ -L "$destination" ]; then
  echo "$destination already exists; move it aside before preparing the bundle again." >&2
  exit 1
fi

if [ -t 0 ] && [ -t 1 ] && command -v whiptail >/dev/null 2>&1; then
  if ! engine="$(whiptail --title "Strata engine" --default-item qwen4 --menu \
    "Choose the gfx1150 engine to install:" 12 60 2 \
    qwen "Qwen" qwen4 "Qwen4 (Qwen4-lite)" 3>&1 1>&2 2>&3)"; then
    echo "Strata setup cancelled." >&2
    exit 1
  fi
else
  printf 'Choose the gfx1150 Strata engine:\n  1) Qwen\n  2) Qwen4 (Qwen4-lite)\n' >&2
  while :; do
    printf 'Selection [1/2, default 2]: ' >&2
    if ! IFS= read -r engine; then
      echo "No engine selected; Strata setup cancelled." >&2
      exit 1
    fi
    case "$engine" in
      1|qwen) engine=qwen; break ;;
      2|qwen4|"") engine=qwen4; break ;;
      *) echo "Invalid selection; enter 1 or 2." >&2 ;;
    esac
  done
fi

case "$engine" in
  qwen) component=strata-engine; runtime=qwen ;;
  qwen4) component=strata-q4-lite; runtime=qwen4-lite ;;
  *) echo "Invalid Strata engine: $engine" >&2; exit 1 ;;
esac

staging="$(mktemp -d "$root/.strata.XXXXXXXX")"
trap 'rm -rf -- "$staging"' EXIT

curl -fL --retry 3 \
  "https://api.github.com/repos/julianxhokaxhiu/StrataCI/releases/tags/v${strata_version}" \
  -o "$staging/release.json"

download_bundle() {
  asset="$(jq -ce --arg pattern "$1" '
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
  curl -fL --retry 3 "$url" -o "$2"
  printf '%s  %s\n' "$checksum" "$2" | sha256sum -c -
}

download_bundle \
  "^${component}-.+-linux-x86_64-hip-gfx1150\\.tar\\.gz$" "$staging/engine.tar.gz"
download_bundle \
  '^strata-control-.+-linux-x86_64\.tar\.gz$' "$staging/control.tar.gz"
rm "$staging/release.json"

mkdir "$staging/engine" "$staging/control"
tar -xzf "$staging/engine.tar.gz" -C "$staging/engine" --no-same-owner
tar -xzf "$staging/control.tar.gz" -C "$staging/control" --no-same-owner
for executable in "$staging/engine/strata" "$staging/control/python/bin/python3"; do
  if [ ! -x "$executable" ]; then
    echo "Missing or non-executable bundle file: $executable" >&2
    exit 1
  fi
done
printf 'v%s\n' "$strata_version" > "$staging/version.txt"
rm "$staging/engine.tar.gz" "$staging/control.tar.gz"

chmod 755 "$staging"
mv "$staging" "$destination"
trap - EXIT
echo "Prepared $destination; run make up to apply it."
echo "Set Lemonade's Strata runtime to $runtime when using this engine."
