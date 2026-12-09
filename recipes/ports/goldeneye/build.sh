#!/bin/bash

#set -e

PORT_FOLDER="$1"
PORT_BUILD="$2"
PORT_EXE="$3"
ARCH="$4"
CDIR=$(pwd)
TAG=$(jq -r '.source.port_version' "${CDIR}/recipes/ports/${PORT_FOLDER}/recipe.json")

cd "new_ports/${PORT_FOLDER}/source"
DIST="$(pwd)/dist"

# gcc 9 (aarch64 builder) has no defaulted comparisons: write TextureCacheKey's == out, and
# replace ColorCombinerKey's <=> (needs <compare>, only used as a std::map key) with < and ==
G=port/fast3d/gfx_pc.h
sed -i 's|bool operator==(const TextureCacheKey&) const noexcept = default;|bool operator==(const TextureCacheKey\& o) const noexcept { return texture_addr == o.texture_addr \&\& palette_addrs[0] == o.palette_addrs[0] \&\& palette_addrs[1] == o.palette_addrs[1] \&\& fmt == o.fmt \&\& siz == o.siz \&\& palette_index == o.palette_index \&\& size_bytes == o.size_bytes \&\& palette_hash == o.palette_hash; }|' "$G"
grep -q 'TextureCacheKey&) const noexcept = default' "$G" && { echo "Error: TextureCacheKey patch did not apply"; exit 1; }
G=port/fast3d/gfx_cc.h
sed -i 's|^#include <compare>$||; s|auto operator<=>(const ColorCombinerKey&) const = default;|bool operator<(const ColorCombinerKey\& o) const { return combine_mode != o.combine_mode ? combine_mode < o.combine_mode : options < o.options; }\n    bool operator==(const ColorCombinerKey\& o) const { return combine_mode == o.combine_mode \&\& options == o.options; }|' "$G"
grep -q 'operator<=>' "$G" && { echo "Error: <compare> patch did not apply"; exit 1; }

# The 64-bit host animation table layout is enabled only for x86_64 and arm64 macOS; Linux aarch64 is 64-bit too
G=assets/animationtable_data.h
sed -i 's/^#if defined(__x86_64__) || (defined(__aarch64__) \&\& defined(__APPLE__))$/#if defined(__x86_64__) || defined(__aarch64__)/' "$G"
grep -q '^#if defined(__x86_64__) || defined(__aarch64__)$' "$G" || { echo "Error: animation table patch did not apply"; exit 1; }

# The tarball has no .git, so pass the version for `--version`.
# GL_LIBRARY=dl: glad loads every GL function through SDL, so don't link libGL (libmali CFWs have only GLES)
python3 scripts/gen_romassets.py u || exit 1
# RelWithDebInfo (-O2) is what upstream ships; the binary is stripped below.
# aarch64: tune for the in-order cores of the oldest supported SoCs (A35/A53, same ARMv8.0 ISA)
[[ ${ARCH} == "aarch64" ]] && CPU_FLAGS=(-DCMAKE_C_FLAGS="-mcpu=cortex-a53" -DCMAKE_CXX_FLAGS="-mcpu=cortex-a53")
${PORT_BUILD} -DCMAKE_BUILD_TYPE=RelWithDebInfo "${CPU_FLAGS[@]}" -DGL_LIBRARY=dl -DGE_BUILD_HASH="${TAG}" || exit 1
cmake --build build-pc -j"$(nproc)" || exit 1

# The game needs model/level data converted from the user's ROM (pure-Python converter).
# Freeze it with PyInstaller as upstream's release does, so devices don't need Python.
# The builders have no pip; bootstrap it from upstream's hash-pinned zipapp.
curl -fsSL -o /tmp/pip.pyz https://bootstrap.pypa.io/pip/zipapp/pip-24.0.pyz || exit 1
echo "1af141650f2b1e71bf9d856db74324042b4bfe3a36c37f8c2b3e2d8d6b3da411  /tmp/pip.pyz" | sha256sum -c || exit 1
python3 /tmp/pip.pyz install --quiet --target /tmp/pyi "pyinstaller<7" || exit 1
PYTHONPATH=/tmp/pyi python3 -m PyInstaller --onefile --noconfirm --clean --name ge007-convert \
  --distpath build-pyinst/dist --workpath build-pyinst --specpath build-pyinst \
  tools_pc/dist/prepare-assets/prepare-assets.py || exit 1

# prepare-assets/: the converter and the files it reads, as tools_pc/bundle-linux.sh lays them out
PREP="${DIST}/prepare-assets"
mkdir -p "$PREP/vendor/scripts" "$PREP/vendor/assets/obseg" "$PREP/vendor/port/src"
cp build-pyinst/dist/ge007-convert "$PREP/ge007-convert.${ARCH}"
cp tools_pc/dist/prepare-assets/prepare-assets.py tools_pc/d43_emit.py tools_pc/d69_emit.py \
  tools_pc/d88_emit.py tools_pc/d88_propdefs.py tools_pc/modprepare.py tools_pc/modtable.py \
  tools_pc/modtextures.py tools_pc/modprops.py "$PREP/"
cp scripts/filelist.u.csv scripts/filelist.e.csv scripts/filelist.j.csv scripts/gen_romassets.py "$PREP/vendor/scripts/"
cp assets/obseg/file_resource_table.inc.c "$PREP/vendor/assets/obseg/"
find assets -iname 'modelfileheader.inc.c' -print0 | xargs -0 -I{} cp --parents {} "$PREP/vendor/"
cp port/src/romassets_u.s port/src/romassets_e.s port/src/romassets_j.s "$PREP/vendor/port/src/"
"$PREP/ge007-convert.${ARCH}" --check-imports || exit 1

cp "build-pc/${PORT_EXE}.${ARCH}" "${DIST}/${PORT_EXE}.${ARCH}" || exit 1
strip "${DIST}/${PORT_EXE}.${ARCH}" || true

tar -czf "/workspace/${PORT_FOLDER}-linux-${ARCH}.tar.gz" -C "${DIST}" .
