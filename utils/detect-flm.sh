#!/bin/sh
set -eu

root="$(cd "$(dirname "$0")/.." && pwd)"
bundle="$root/.flm"
if [ -x "$bundle/flm" ] && [ -x "$bundle/flm-real" ] &&
   [ -r "$bundle/lib/libhrx.so.0" ] && [ -d "$bundle/xclbins" ]; then
  echo "-f docker-compose.flm.yml"
elif [ -e "$bundle" ] || [ -L "$bundle" ]; then
  echo "Warning: $bundle is incomplete; FLM fork overlay not enabled. Move it aside and run make setup-flm." >&2
fi
