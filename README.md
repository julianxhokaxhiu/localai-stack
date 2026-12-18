# localai-stack

Docker Compose stack for Lemonade Server with support for CPUs, AMD, Nvidia, Intel GPUs and NPU hardware.

## Prerequisites

- Docker Engine with Compose plugin (`docker compose`)
- GNU Make (`make`)
- Linux (native or WSL)

## Compose Layering Model

Every command is built from:

- Base (Lemonade): `docker-compose.common.yml`
- Platform (AMD):
  - Native Linux AMD: `docker-compose.gpu.amd.yml`
  - AMD on WSL: `docker-compose.gpu.amd.wsl.yml`
- Backend:
  - CPU: `docker-compose.backend.cpu.yml`
  - ROCm: `docker-compose.backend.rocm.yml`
  - Vulkan: `docker-compose.backend.vulkan.yml`
  - CUDA: `docker-compose.backend.cuda.yml`
- Platform (NVIDIA):
  - Native NVIDIA: `docker-compose.gpu.nvidia.yml`
  - NVIDIA on WSL: `docker-compose.gpu.nvidia.wsl.yml`
- Optional overlay:
  - NPU passthrough: `docker-compose.npu.yml`

The Lemonade image is configured by `LEMONADE_IMAGE` in the Makefile. Override
it for a command with `make LEMONADE_IMAGE=<image> <target>`.

## Device Mapping

Device paths are layered automatically by compose overlay:

- ROCm backend: `/dev/kfd`
- Vulkan backend: `/dev/dri`
- CUDA backend: NVIDIA GPU runtime
- NPU overlay: `/dev/accel/accel0`

## AMD Combinations (All Cases)

### gfx1150 Strata Qwen / Qwen4 engines

On Linux x86_64 ROCm hosts where KFD sysfs reports only gfx1150 GPUs, the
Makefile adds a separate custom Strata overlay only when `.strata/` contains
the prepared engine, Control, and version file. Without a complete bundle,
ROCm starts normally without the addon. To enable it, run before starting ROCm:

```bash
make setup-strata
```

This requires `curl`, `jq`, `sha256sum`, and `tar`, and stores the
verified engine and custom Control bundles in `.strata/`. Setup asks you to
choose Qwen or Qwen4 (Qwen4-lite, the default), using a TUI menu when
`whiptail` is available in an interactive terminal, or a numbered prompt
otherwise.
When the overlay starts, Docker makes Control writable by the Lemonade
container user. Other GPU architectures and non-ROCm targets do not use this
overlay. The LXC must expose
`/sys/class/kfd/kfd/topology/nodes` as well as the GPU devices; if KFD sysfs
is unavailable, or reports mixed GPU architectures, the overlay is not enabled.
If `.strata/` is incomplete, move it aside before running `make setup-strata`.

To update the bundles, edit only `strata_version` at the top of
`utils/setup-strata.sh`. Setup discovers the selected gfx1150 engine and
custom x86_64 Linux Control bundle from the same StrataCI release,
and verifies each download using GitHub's SHA-256 asset digest. Setup fails
if an asset is missing, ambiguous, or has no valid digest. Move the existing
`.strata/` directory aside, then rerun `make setup-strata`.

Strata is an optional addon. You can still change Lemonade settings and install
or manage other backends, including FLM. Set Strata's runtime in Lemonade to
`qwen` for Qwen or `qwen4-lite` for Qwen4. To switch engines or update the
bundles, move `.strata/` aside, rerun setup, and recreate the container with
your usual `make up` target.

Backend JSONs such as `lemonade-configs/rocm.json` provide defaults. Settings
saved in Lemonade take precedence and survive restarts. The Strata addon does
not replace these JSONs or reset your settings.

Backend-cache permissions, including Strata's staging and mount parent
directories, are prepared automatically at startup. After
updating the stack, run your usual `make up` target to apply the changes.
You do not need to delete volumes, models, or settings. Older Strata engine-path
settings are migrated automatically.

While the addon is enabled, it selects the bundled ROCm Strata engine instead
of any engine path or version chosen in Lemonade. The custom Control bundle is
mounted into Lemonade's Strata backend cache, so normal model loading uses it
without downloading upstream Control. Other backends are unaffected.

### Optional FastFlowLM fork

On Linux x86_64, prepare the optional
[FastFlowLM fork](https://github.com/julianxhokaxhiu/FastFlowLM/releases/tag/v1.0.15-julian.1)
with:

```bash
make setup-flm
make up
```

Setup requires `curl`, `jq`, `sha256sum`, and `tar`. It downloads the HRX
portable release, verifies GitHub's SHA-256 asset digest, and stores the bundle
in `.flm/`. Once prepared, NPU stack targets automatically mount it read-only
and select it for Lemonade's FLM backend, even if another FLM path or runtime
is configured. Other backends and saved settings are unchanged. Without the
bundle, the normal Lemonade-managed FLM behavior remains unchanged. This addon
requires compatible AMD XDNA2 hardware and drivers; HRX is not the XRT build.

To disable the fork, move `.flm/` aside and rerun `make up`. To reinstall or
update it, move that directory aside, adjust `flm_version` in
`utils/setup-flm.sh` if needed, and run `make setup-flm` again. Incomplete
bundles are not enabled.

### 1) Native AMD + ROCm

Start:

```bash
make up-amd-rocm
```

Stop:

```bash
make down-amd-rocm
```

### 2) Native AMD + Vulkan

Start:

```bash
make up-amd-vulkan
```

Stop:

```bash
make down-amd-vulkan
```

### 3) Native AMD + ROCm + NPU

Start:

```bash
make up-amd-rocm-npu
```

Stop:

```bash
make down-amd-rocm-npu
```

### 4) Native AMD + Vulkan + NPU

Start:

```bash
make up-amd-vulkan-npu
```

Stop:

```bash
make down-amd-vulkan-npu
```

### 5) WSL AMD + ROCm

Start:

```bash
make up-wsl-rocm
```

Stop:

```bash
make down-wsl-rocm
```

### 6) WSL AMD + Vulkan

Start:

```bash
make up-wsl-vulkan
```

Stop:

```bash
make down-wsl-vulkan
```

### 7) WSL AMD + ROCm + NPU

Start:

```bash
make up-wsl-rocm-npu
```

Stop:

```bash
make down-wsl-rocm-npu
```

### 8) WSL AMD + Vulkan + NPU

Start:

```bash
make up-wsl-vulkan-npu
```

Stop:

```bash
make down-wsl-vulkan-npu
```

### 9) WSL NVIDIA + CUDA

Start:

```bash
make up-wsl-cuda
```

Stop:

```bash
make down-wsl-cuda
```

### 10) Native NVIDIA + CUDA

Start:

```bash
make up-nvidia
```

Stop:

```bash
make down-nvidia
```

### 11) NPU only

Start:

```bash
make up-npu
```

Stop:

```bash
make down-npu
```

## Useful Operations

Auto-detect and start the best stack for the current host capabilities:

```bash
make up
```

Auto-detect and stop the same stack family:

```bash
make down
```

Auto-detect and tail logs for the best stack:

```bash
make logs
```

Auto-detect and render merged Compose config for the best stack:

```bash
make config
```

Detection priority:

- Native Linux: AMD ROCm + NPU -> AMD ROCm -> NVIDIA CUDA -> AMD Vulkan + NPU -> AMD Vulkan -> NPU only -> CPU
- WSL: NVIDIA CUDA -> AMD ROCm + NPU -> AMD ROCm -> NPU only -> CPU

Show running services:

```bash
make ps
```

Open a Bash shell in the running Lemonade container (custom images must include
Bash):

```bash
make shell
```

Follow logs for active AMD stack:

```bash
make logs-amd-rocm
# or logs-amd-vulkan, logs-amd-rocm-npu, logs-amd-vulkan-npu
# or logs-wsl-rocm, logs-wsl-vulkan, logs-wsl-rocm-npu, logs-wsl-vulkan-npu, logs-npu
```

Follow logs for NVIDIA stack:

```bash
make logs-nvidia
```

Follow logs for WSL CUDA stack:

```bash
make logs-wsl-cuda
```

Render merged Compose config:

```bash
make config-amd-rocm
# same naming pattern for other AMD targets
make config-wsl-cuda
make config-nvidia
```

Stop and remove stack volumes from base project:

```bash
make purge
```

## Service Endpoint

When the stack is up:

- Lemonade UI is exposed on `http://localhost:13305/`
