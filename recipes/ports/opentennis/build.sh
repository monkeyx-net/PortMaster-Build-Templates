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

RECIPE_DIR="/workspace/recipes/ports/${PORT_FOLDER}"
cd "new_ports/${PORT_FOLDER}/source"

# Read the pads through the CFW's libSDL2 (its mappings are written for it) instead of a static SDL3.
patch -p1 --forward < "${RECIPE_DIR}/sdl2-pads.patch"
# Draw through KMS/GBM with DRM page flips on CFWs with no display server whose GPU driver
# can't draw to /dev/fb0 (ArkOS, AmberELEC, ...); upstream only does the Mali fbdev blob. Also keeps the launcher's
# HST_ variables (HST_KMS, HST_PREWARM, HST_WEBGL2), which a ship build otherwise clears at startup (main.rs dev_env).
patch -p1 --forward < "${RECIPE_DIR}/kms-display.patch"
# Under a Wayland compositor (ROCKNIX's sway) with the Mali blob, whose EGL is 1.4: wgpu only takes Wayland through
# EGL 1.5 and wants NATIVE_RENDERABLE configs, so it found no adapter ("Unable to find a GPU")
patch -p1 --forward < "${RECIPE_DIR}/mali-wayland.patch"
# The audio period comes from AUDIO_FRAMES (the launcher's); upstream's fixed 512 frames kill ALSA on AmberELEC.
patch -p1 --forward < "${RECIPE_DIR}/audio-frames.patch"
# Fewer bind groups made per frame (CPU-bound on RK3326): mesh bind groups reused while their buffers are the same
# (426 a frame were made again), and the clouds' materials only changed when their colour does (52 a frame).
patch -p1 --forward < "${RECIPE_DIR}/bind-groups.patch"
# With shadows off, bevy still makes a 1024² x6 point-light cube (the game has no point lights) and a 2048² x2 sun
# map: ~56 MiB of depth textures, system RAM on Mali. Made 1x1 while nothing casts into them.
patch -p1 --forward < "${RECIPE_DIR}/shadow-maps.patch"
# The loading screen waits for render frames under 100 ms or 600 frames (10 s at 60 fps, 90 s at RK3326's 7 fps):
# also down after 10 s of real time.
patch -p1 --forward < "${RECIPE_DIR}/loading-screen.patch"
# The European disc's 50 Hz shot tables are re-solved for 60 Hz at every match start (minutes on RK3326):
# kept in cache/traj60/ so each character pays it once.
patch -p1 --forward < "${RECIPE_DIR}/traj-cache.patch"
# HST_FPS log: the game's memory and the system's available memory every 5 s and per match-loading step (1 GB devices
# run out of memory while a match loads).
patch -p1 --forward < "${RECIPE_DIR}/memory-log.patch"
# 1 GB devices run out of memory while a match loads (RGB30 on ArkOS: ~400 MB free beside EmulationStation and
# fluidsynth): menu and result art redrawn at 2x the disc's instead of 4x (still sharp at 4K; the match's art step
# took +46 MB, now +8 MB), and freed memory handed back to the system at each menu/match switch.
patch -p1 --forward < "${RECIPE_DIR}/low-memory.patch"
# Render thread CPU-bound in the Mali driver (~0.13 ms per draw on RK3566): effect parts hidden with their effect
# instead of drawn shrunk to a point (~60 draws), and with Court Life off a third of the 48 clouds (64 fewer draws).
patch -p1 --forward < "${RECIPE_DIR}/fewer-draws.patch"
# The window's composite skips the HUD's sRGB encode where there is no HUD (most of the screen). HST_LITE_POST=1 (for
# testing; ~2 ms of render time on RK3326, no fps gain) drops the frame persistence/sun glare pass and the bars' glow.
patch -p1 --forward < "${RECIPE_DIR}/post-filters.patch"
# Linked GL programs kept in the folder WGPU_GL_PROGRAM_CACHE names (the launcher's cache/gl/) and loaded with
# glProgramBinary on later runs: the Mali blob has no shader cache, so each pipeline compiled anew (~1 s on a G31),
# which froze the first match of every launch for ~20 s.
patch -p1 --forward < "${RECIPE_DIR}/gl-program-cache.patch"

# Bevy features the game never uses (its own glTF reader, Linear/None tonemapping on every camera, its own font and
# audio decoder): no glTF loader, scenes, animation, gizmos, anti-aliasing, tonemapping/SMAA LUTs, ktx2/zstd,
# sysinfo, default font, vorbis, mesh/sprite picking or HDR images; fewer plugins and LUT uploads at startup.
perl -0pi -e 's/(bevy = \{ version = "0\.20\.1", default-features = false, features = \[).*?(\] \})/$1
    "async_executor", "bevy_asset", "bevy_log", "bevy_state", "reflect_auto_register", "std", "bevy_winit",
    "bevy_clipboard", "multi_threaded", "webgl2", "x11", "wayland", "custom_cursor", "bevy_render",
    "bevy_core_pipeline", "bevy_post_process", "bevy_pbr", "bevy_light", "bevy_mikktspace", "morph", "bevy_camera",
    "bevy_color", "bevy_image", "bevy_mesh", "bevy_shader", "bevy_material", "bevy_text", "bevy_window", "png",
    "bevy_sprite", "bevy_sprite_render", "bevy_ui", "bevy_ui_render", "bevy_input_focus", "bevy_ui_widgets",
    "bevy_picking", "ui_picking", "bevy_audio", "gamepad",
$2/s' Cargo.toml
grep -q '"ui_picking", "bevy_audio", "gamepad",' Cargo.toml || { echo "Error: bevy features patch did not apply"; exit 1; }
# Only wgpu's GL ES backend is used (the launcher sets WGPU_BACKEND=gl): leave Vulkan out
sed -i '/^\[dependencies.wgpu\]/,/^$/{/^ *"vulkan",$/d}' third_party/bevy_render/Cargo.toml
sed -i 's|^wgpu = { version = "30", features = \["gles"\] }$|wgpu = { version = "30", default-features = false, features = ["gles", "wgsl"] }|' crates/hst-base/Cargo.toml
grep -q 'features = \["gles", "wgsl"\]' crates/hst-base/Cargo.toml \
  && ! sed -n '/^\[dependencies.wgpu\]/,/^$/p' third_party/bevy_render/Cargo.toml | grep -q '"vulkan"' \
  || { echo "Error: wgpu gles-only patch did not apply"; exit 1; }
# Upstream's phone memory limits, also on ARM Linux handhelds: the menus' letter sheet at half scale (its baked
# letters-k2 sheet: ~12 MB of GPU memory with its levels instead of ~50; low-memory.patch now picks it on every
# PortMaster device) and texture-pack/mod textures capped at 512 px.
sed -i 's/cfg!(any(target_os = "ios", target_os = "android"))/cfg!(any(target_os = "ios", target_os = "android", all(target_os = "linux", target_arch = "aarch64")))/' crates/hst-base/src/textures.rs
[[ $(grep -c 'all(target_os = "linux", target_arch = "aarch64")))' crates/hst-base/src/textures.rs) == 2 ]] \
  || { echo "Error: low memory patch did not apply"; exit 1; }
# Fewer character-select previews kept loaded (48 PNGs of 384x480 + 6 models allowed, ~35 MB)
sed -i 's/^const KEEP_MODELS: usize = 6;/const KEEP_MODELS: usize = 3;/; s/^const KEEP_PNGS: usize = 48;/const KEEP_PNGS: usize = 12;/' crates/hst/src/play/main_menu/previews.rs
[[ $(grep -cE '^const KEEP_(MODELS|PNGS): usize = (3|12);' crates/hst/src/play/main_menu/previews.rs) == 2 ]] \
  || { echo "Error: preview cache patch did not apply"; exit 1; }
# The dropped features leave crates (bevy_gltf, ktx2, ogg/lewton, ruzstd, sysinfo) that Cargo.lock still lists, which
# --locked rejects: let cargo prune them first (it only removes entries, no version changes).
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
