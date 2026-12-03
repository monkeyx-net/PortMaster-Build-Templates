#!/bin/bash

set -e

PORT_FOLDER="$1"
PORT_BUILD="$2"
PORT_EXE="$3"
ARCH="$4"

# aarch64 only: upstream compiles wgpu's GL ES backend (the one Mali devices need) for
# aarch64 Linux alone. The workflow wants an x86_64 tarball, so it gets an empty one.
mkdir -p "new_ports/${PORT_FOLDER}/source/dist"
if [[ "${ARCH}" != "aarch64" ]]; then
  tar -czf "/workspace/${PORT_FOLDER}-linux-${ARCH}.tar.gz" -C "new_ports/${PORT_FOLDER}/source/dist" .
  return 0 2>/dev/null || exit 0
fi

# The online handshake and the main menu use the release commit; the source tarball has no .git.
VERSION=$(jq -r '.source.port_version' "recipes/ports/${PORT_FOLDER}/recipe.json")
HST_COMMIT=$(git ls-remote https://github.com/FIZL0/opentennis "refs/tags/${VERSION}^{}" "refs/tags/${VERSION}" \
  | sort -k2 -r | head -n1 | cut -c1-7)
export HST_COMMIT

# The builder images do not ship Rust; rustup installs the version pinned in rust-toolchain.toml.
export CARGO_HOME="${HOME}/.cargo"
export RUSTUP_HOME="${HOME}/.rustup"
if ! command -v cargo >/dev/null 2>&1; then
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs \
    | sh -s -- -y --profile minimal --default-toolchain none --no-modify-path
fi
export PATH="${CARGO_HOME}/bin:${PATH}"

RECIPE_DIR="/workspace/recipes/ports/${PORT_FOLDER}"
cd "new_ports/${PORT_FOLDER}/source"

# Read the pads through the CFW's libSDL2 (its mappings are written for it) instead of a static SDL3.
patch -p1 --forward < "${RECIPE_DIR}/sdl2-pads.patch"
# Draw through KMS/GBM with DRM page flips on CFWs with no display server whose GPU driver
# can't draw to /dev/fb0 (ArkOS, AmberELEC, ...); upstream only does the Mali fbdev blob.
patch -p1 --forward < "${RECIPE_DIR}/kms-display.patch"
# The audio period comes from AUDIO_FRAMES (the launcher's); upstream's fixed 512 frames kill ALSA on AmberELEC.
patch -p1 --forward < "${RECIPE_DIR}/audio-frames.patch"
# TEMPORARY (RK3326 profiling): PM_DIAG=1 logs what is rebuilt/re-uploaded each frame; does nothing unset.
patch -p1 --forward < "${RECIPE_DIR}/pm-diag.patch"
# Fewer bind groups made per frame (CPU-bound on RK3326): mesh bind groups reused while their buffers are the same
# (426 a frame were made again), and the clouds' materials only changed when their colour does (52 a frame).
patch -p1 --forward < "${RECIPE_DIR}/bind-groups.patch"

# GitHub rejects files over 100 MB and the default release binary is ~140 MB: link-time
# optimisation in one codegen unit, and abort on panic (no unwind tables), shrink it.
export CARGO_PROFILE_RELEASE_LTO=fat CARGO_PROFILE_RELEASE_CODEGEN_UNITS=1 CARGO_PROFILE_RELEASE_PANIC=abort
# Scheduled for the in-order Cortex-A35/A53 cores (RK3326, H700), where the render thread is CPU-bound; ARMv8.0+CRC,
# which every aarch64 PortMaster device has. Rust never fuses float ops, so the sim stays bit-exact for netplay.
export RUSTFLAGS="-C target-cpu=cortex-a53"

cargo --version
${PORT_BUILD}

cp "target/release/hst" "dist/${PORT_EXE}.${ARCH}"
strip "dist/${PORT_EXE}.${ARCH}" || true

tar -czf "/workspace/${PORT_FOLDER}-linux-${ARCH}.tar.gz" -C dist .
ls -lha dist
