#!/bin/bash

set -e

PORT_FOLDER="$1"
PORT_BUILD="$2"
PORT_EXE="$3"
ARCH="$4"
CDIR=$(pwd)
RECIPE="${CDIR}/recipes/ports/${PORT_FOLDER}"
DIST="${CDIR}/dist"
SRC="${CDIR}/new_ports/${PORT_FOLDER}/source/_work/OpenSWOS"
# The Love2D extract screen needs libtheoradec, which AmberELEC (aarch64 only) lacks
FILES=()
[[ ${ARCH} == "aarch64" ]] && FILES=(
  "libtheoradec.so.1"
)

# The source tarball has no submodules (GGPO-X for online play, swosgfx for swosdata):
# fetch the commit the recipe pins (port_download = archive/<sha>.tar.gz) with git instead
SHA=$(jq -r '.source.port_download' "${RECIPE}/recipe.json" | sed -n 's|.*/archive/\([0-9a-f]\{40\}\)\.tar\.gz$|\1|p')
if [[ -z "${SHA}" ]]; then
  echo "Error: no commit in the recipe's port_download"
  exit 1
fi
rm -rf "$SRC"
git init -q "$SRC"
cd "$SRC"
git remote add origin https://github.com/benbaker76/OpenSWOS.git
git fetch -q --depth 1 origin "$SHA"
git checkout -q FETCH_HEAD
git submodule update --init --depth 1 third_party/ggpo-x third_party/swosgfx

# gcc 9 (Ubuntu 20.04, for the old glibc) rejects a declaration right after a label
sed -i -E 's/^(\s*after_decode:)\s*$/\1;/' src/highlight.c
sed -i -E 's/^(\s*no_event_or_done:)\s*$/\1;/' src/menu_system.c

# The game: ARM64=1 or X86_64=1 picks the 64-bit build (plain make is 32-bit x86).
# -fno-common is gcc 10+'s default, which the game's aliased globals need.
# SHADERCC=0: no shader files (glslang is another submodule; aarch64 has it off anyway).
# SWOS_SAVE_FORMAT_JSON_VERIFY=0: the save verifier is a developer check that reloads the
# career on every save, as upstream's own PortMaster build turns it off.
[[ ${ARCH} == "aarch64" ]] && ARCH_FLAG="ARM64=1" || ARCH_FLAG="X86_64=1"
${PORT_BUILD} "$ARCH_FLAG" CC="gcc -fno-common" -j"$(nproc)"
# swosdata: makes the game data from the player's copy of SWOS on first run
make -C tools/swosdata -j"$(nproc)"

rm -rf "$DIST"
mkdir -p "$DIST/libs.${ARCH}" "$DIST/licenses"
cp "bin/${PORT_EXE}.${ARCH}" "$DIST/${PORT_EXE}.${ARCH}"
cp tools/swosdata/build/swosdata "$DIST/swosdata.${ARCH}"
strip "$DIST/${PORT_EXE}.${ARCH}" "$DIST/swosdata.${ARCH}" || true

# OpenSWOS's own data (menus, mods, the setup's resources), none of the original game's
cp -r bin/data bin/data_json bin/grafs bin/grafs_aga bin/mods bin/setup bin/sound bin/sound_dos "$DIST/"

cp LICENSE "$DIST/licenses/LICENSE.openswos.txt"
for lib in enet ggpo-x miniz opal opl_models pitch_weather pl_mpeg swosgfx; do
  cp third_party/${lib}/LICENSE* "$DIST/licenses/LICENSE.${lib}.txt"
done
cp third_party/fonts/roboto_condensed/LICENSE.txt "$DIST/licenses/LICENSE.roboto_condensed.txt"

for file in "${FILES[@]}"; do
  # The builder image's own libtheoradec (no cairo) is not in ldconfig's cache
  path=$(ldconfig -p | awk -v l="$file" '$1 == l { print $NF; exit }')
  [[ -n "$path" ]] || path="/usr/lib/${ARCH}-linux-gnu/${file}"
  cp -L "$path" "$DIST/libs.${ARCH}/" 2>/dev/null || echo "Warning: ${file} not found"
done

tar -czf "/workspace/${PORT_FOLDER}-linux-${ARCH}.tar.gz" -C "$DIST" .
