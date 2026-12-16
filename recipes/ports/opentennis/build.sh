#!/bin/bash

set -e

PORT_FOLDER="$1"
PORT_BUILD="$2"
PORT_EXE="$3"
ARCH="$4"
# The Love2D launcher needs libtheoradec, which AmberELEC (aarch64 only) lacks
FILES=()
[[ ${ARCH} == "aarch64" ]] && FILES=(
  "libtheoradec.so.1"
)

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

cd "new_ports/${PORT_FOLDER}/source"

# The PortMaster patches this recipe carried (system SDL2 pads, KMS, GL program cache, memory, draws...) are upstream
# in v2.5.1; the pads come from the CFW's SDL2 with port_build's system-sdl2 feature. What is left:
# - a ship build clears HST_ variables at startup (main.rs dev_env): keep the launcher's HST_PREWARM and HST_WEBGL2
sed -i 's/^    const KEEP: \[&str; 4\] = \["HST_FPS", "HST_TRACE", "HST_TEXTURE_RELOAD", "HST_FBDEV"\];$/    const KEEP: [\&str; 6] = ["HST_FPS", "HST_TRACE", "HST_TEXTURE_RELOAD", "HST_FBDEV", "HST_PREWARM", "HST_WEBGL2"];/' crates/hst/src/main.rs
grep -q '"HST_PREWARM", "HST_WEBGL2"\];$' crates/hst/src/main.rs || { echo "Error: dev_env patch did not apply"; exit 1; }
# - KMS also where /dev/fb0 exists: ArkOS and AmberELEC have one their GPU driver can't draw to ("Failed to create
#   wgpu surface"); upstream only tries KMS without one. The probe still falls back to fbdev without a KMS screen (muOS).
sed -i 's/^    let kms = if std::path::Path::new(FB).exists() { None } else { crate::kms::open() };$/    let kms = crate::kms::open();/' crates/hst-base/src/fbdev.rs
grep -q '^    let kms = crate::kms::open();$' crates/hst-base/src/fbdev.rs || { echo "Error: KMS patch did not apply"; exit 1; }

# No built-in font: the game draws its own (upstream trimmed the other Bevy features the game never uses)
sed -i 's/"default_font", //' Cargo.toml
grep -q '"default_font"' Cargo.toml && { echo "Error: bevy features patch did not apply"; exit 1; }
# Only wgpu's GL ES backend is used (the launcher sets WGPU_BACKEND=gl): leave Vulkan out
sed -i '/^\[dependencies.wgpu\]/,/^$/{/^ *"vulkan",$/d}' third_party/bevy_render/Cargo.toml
sed -i 's|^wgpu = { version = "30", features = \["gles"\] }$|wgpu = { version = "30", default-features = false, features = ["gles", "wgsl"] }|' crates/hst-base/Cargo.toml
grep -q 'features = \["gles", "wgsl"\]' crates/hst-base/Cargo.toml \
  && ! sed -n '/^\[dependencies.wgpu\]/,/^$/p' third_party/bevy_render/Cargo.toml | grep -q '"vulkan"' \
  || { echo "Error: wgpu gles-only patch did not apply"; exit 1; }
# Upstream's phone cap on texture-pack/mod textures (512 px), also on ARM Linux handhelds. Devices under 1.5 GB of RAM
# already get upstream's other low-memory limits (half-scale menu art and letters, fewer select-screen previews).
sed -i 's/None => cfg!(any(target_os = "ios", target_os = "android")).then_some(512),/None => cfg!(any(target_os = "ios", target_os = "android", all(target_os = "linux", target_arch = "aarch64"))).then_some(512),/' crates/hst-base/src/textures.rs
grep -q 'target_arch = "aarch64"))).then_some(512),' crates/hst-base/src/textures.rs || { echo "Error: texture cap patch did not apply"; exit 1; }
# The dropped features leave crates (Vulkan's ash, the default font) that Cargo.lock still lists, which --locked
# rejects: let cargo prune them first (it only removes entries, no version changes).
cargo metadata --format-version 1 > /dev/null

# GitHub rejects files over 100 MB and the default release binary is ~140 MB: link-time
# optimisation in one codegen unit, and abort on panic (no unwind tables), shrink it.
export CARGO_PROFILE_RELEASE_LTO=fat CARGO_PROFILE_RELEASE_CODEGEN_UNITS=1 CARGO_PROFILE_RELEASE_PANIC=abort
# Scheduled for the in-order Cortex-A35/A53 cores (RK3326, H700), where the render thread is CPU-bound; ARMv8.0+CRC,
# which every aarch64 PortMaster device has. Rust never fuses float ops, so the sim stays bit-exact for netplay.
# - relocation-model=static: a non-PIE executable, without PIE's 7.6 MB of load-time relocations (318k) and the
#   3.7 MB of pages they dirty in every run
# - -outline-atomics: the A35 has no LSE, so inline the LL/SC atomics instead of a run-time check and call each
# - force-unwind-tables=no: nothing unwinds with panic=abort (~7 MB of tables)
# --target keeps these flags off the proc-macros, which are shared libraries built for the host.
export RUSTFLAGS="-C target-cpu=cortex-a53 -C relocation-model=static -C target-feature=-outline-atomics -C force-unwind-tables=no"

cargo --version
${PORT_BUILD} --target aarch64-unknown-linux-gnu

cp "target/aarch64-unknown-linux-gnu/release/hst" "dist/${PORT_EXE}.${ARCH}"
strip "dist/${PORT_EXE}.${ARCH}" || true

mkdir -p "dist/libs.${ARCH}"
# the builder image's own copy (built without cairo), not Ubuntu's
for file in "${FILES[@]}"; do
  cp -L "/usr/lib/${ARCH}-linux-gnu/${file}" "dist/libs.${ARCH}/" || { echo "Error: ${file} not found"; exit 1; }
done

tar -czf "/workspace/${PORT_FOLDER}-linux-${ARCH}.tar.gz" -C dist .
ls -lha dist
