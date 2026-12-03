#!/bin/sh
set -eu

root="$(cd "$(dirname "$0")/.." && pwd)"
test_dir="$(mktemp -d)"
trap 'rm -rf -- "$test_dir"' EXIT
mkdir "$test_dir/utils"
cp "$root/Makefile" "$test_dir/"
cp "$root/utils/detect-flm.sh" "$root/utils/detect-gfx1150.sh" "$test_dir/utils/"
cd "$test_dir"

assert_not_enabled() {
  if make -n "$1" 2>/dev/null | grep -q 'docker-compose.flm.yml'; then
    echo "FLM overlay unexpectedly enabled for $1" >&2
    exit 1
  fi
}

assert_not_enabled up-npu
mkdir -p .flm/lib .flm/xclbins
assert_not_enabled up-npu
touch .flm/flm .flm/flm-real .flm/lib/libhrx.so.0
chmod +x .flm/flm .flm/flm-real

for target in up-npu config-npu up-amd-rocm-npu config-amd-rocm-npu \
  up-amd-vulkan-npu config-amd-vulkan-npu up-wsl-rocm-npu \
  config-wsl-rocm-npu up-wsl-vulkan-npu config-wsl-vulkan-npu; do
  if ! make -n "$target" | grep -q 'docker-compose.flm.yml'; then
    echo "FLM overlay missing for $target" >&2
    exit 1
  fi
done
for target in up-cpu config-cpu up-amd-rocm config-amd-rocm \
  up-wsl-rocm config-wsl-rocm; do
  assert_not_enabled "$target"
done
echo "FLM overlay selection passed."
