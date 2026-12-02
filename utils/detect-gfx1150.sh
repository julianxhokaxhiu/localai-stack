#!/bin/sh
set -eu

root="$(cd "$(dirname "$0")/.." && pwd)"
bundle="$root/.strata"
if [ ! -d "$bundle/engine" ] || [ ! -x "$bundle/engine/strata" ] ||
   [ ! -d "$bundle/control" ] || [ ! -x "$bundle/control/python/bin/python3" ] ||
   [ ! -f "$bundle/version.txt" ] || [ ! -r "$bundle/version.txt" ]; then
  if [ -e "$bundle" ] || [ -L "$bundle" ]; then
    echo "Warning: $bundle is incomplete; gfx1150 Strata overlay not enabled. Move it aside and run make setup-strata to enable the addon." >&2
  fi
  exit 0
fi

nodes="${1:-/sys/class/kfd/kfd/topology/nodes}"
if ! result="$(awk '
  $1 == "gfx_target_version" && $2 != "0" {
    count++
    if ($2 != "110500") other++
  }
  END { if (count > 0 && other == 0) print "-f docker-compose.strata.gfx1150.yml" }
' "$nodes"/*/properties 2>/dev/null)"; then
  echo "Warning: KFD GPU topology unavailable; gfx1150 Strata overlay not enabled." >&2
  exit 0
fi
if [ -n "$result" ]; then
  printf '%s\n' "$result"
fi
