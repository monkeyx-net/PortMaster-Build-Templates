#!/bin/bash

#set -e

PORT_FOLDER="$1"
PORT_BUILD="$2"
PORT_EXE="$3"
ARCH="$4"
# Paperboat needs libzip and tinyxml2; the rest are libzip's dependencies (ldd)
FILES=(
  "liblzma.so.5"
  "libtinyxml2.so.10"
  "libzip.so.5"
)
[[ ${ARCH} == "aarch64" ]] && FILES+=(
  "libbz2.so.1"
  "libcrypto.so.1.1"
  "libtheoradec.so.1"
)
[[ ${ARCH} == "x86_64" ]] && FILES+=(
  "libbz2.so.1.0"
)
CDIR=$(pwd)
DEST_DIR="${CDIR}/dist/libs.${ARCH}"
RECIPE_DIR="${CDIR}/recipes/ports/${PORT_FOLDER}"
TAG=$(jq -r '.source.port_version' "${RECIPE_DIR}/recipe.json")

if [[ ${ARCH} ==  "aarch64" ]]; then
  SOURCE_DIR="/usr/lib/aarch64-linux-gnu"
  CPU_OPTION="-DCPU_OPTION=-mcpu=cortex-a53"
elif [[ ${ARCH} == "x86_64" ]]; then
  SOURCE_DIR="/usr/lib/x86_64-linux-gnu"
fi

#### PaperBoat ####
git clone --branch "${TAG}" --recursive https://github.com/HarbourMasters/PaperBoat.git || exit 1
cd PaperBoat

# torch builds the whole O2R in RAM (and never frees it), which runs 1GB devices out of memory
# during rom extraction; replace its writer with one that streams entries straight to the file.
cp "${RECIPE_DIR}/torch/ZWrapper.h" "${RECIPE_DIR}/torch/ZWrapper.cpp" external/torch/src/archive/
# It also keeps every parsed asset until the end; free them as they are exported.
git -C external/torch apply "${RECIPE_DIR}/torch/memory.patch" || { echo "Error: torch memory patch did not apply"; exit 1; }

# macros.h defines PACKED, which the builder's fmt 10 (via spdlog in libultraship) uses as a
# template parameter name; include spdlog first so fmt is parsed before the macro exists.
sed -i 's|^#define _MACROS_H_$|&\n#ifdef __cplusplus\n#include <spdlog/spdlog.h>\n#endif|' include/macros.h
grep -q '#include <spdlog/spdlog.h>' include/macros.h || { echo "Error: macros.h patch did not apply"; exit 1; }

# The game only looks for roms next to the binary; also look in baseroms/ like the other HM ports
sed -i 's|{ installPath, Ship::Context::GetAppDirectoryPath("boat") }|{ installPath, installPath + "/baseroms", Ship::Context::GetAppDirectoryPath("boat") }|' src/port/Engine.cpp
grep -q 'installPath + "/baseroms"' src/port/Engine.cpp || { echo "Error: baseroms patch did not apply"; exit 1; }

# Crash fixes merged upstream after 1.0.3 (#263, #269, #278; see the patch header)
git apply "${RECIPE_DIR}/paperboat-upstream-fixes.patch" || { echo "Error: upstream fixes patch did not apply"; exit 1; }

# The log level is hard-coded to info at startup (the Dev Tools menu's gDeveloperTools.LogLevel
# only applies once changed in game); use the CVar so the launcher's Log level setting works.
sed -i 's|^\( *\)spdlog::set_level(spdlog::level::info);|\1spdlog::set_level((spdlog::level::level_enum) CVarGetInteger(CVAR_DEVELOPER_TOOLS("LogLevel"), spdlog::level::info));|' src/port/Engine.cpp
grep -q 'CVAR_DEVELOPER_TOOLS("LogLevel"), spdlog::level::info)' src/port/Engine.cpp || { echo "Error: log level patch did not apply"; exit 1; }

# Verify where clang is or use the default 'clang' which is v18 on 24.04
if ! command -v clang-18 &> /dev/null; then
    export CC=clang
    export CXX=clang++
else
    export CC=clang-18
    export CXX=clang++-18
fi

# The default CPU_OPTION on aarch64 is -mcpu=native (the build machine); target the oldest
# supported SoC instead. libultraship's crash handler needs dladdr (libdl on glibc < 2.34).
cmake -S . -B build-paperboat -GNinja \
    -DUSE_OPENGLES=1 \
    ${CPU_OPTION} \
    -DCMAKE_BUILD_TYPE=${BUILD_TYPE:-Release} \
    -DCMAKE_CXX_FLAGS=-ldl
cmake --build build-paperboat --target GeneratePortO2R -j$(nproc)
cmake --build build-paperboat -j$(nproc)
cd ..
ls -lha PaperBoat/build-paperboat/
if [[ ! -f "PaperBoat/build-paperboat/${PORT_EXE}" ]]; then
  echo "Error: ${PORT_EXE} was not built"
  exit 1
fi
mkdir -p "${CDIR}/dist/assets"
strip "PaperBoat/build-paperboat/${PORT_EXE}" || true
cp "PaperBoat/build-paperboat/${PORT_EXE}" "dist/${PORT_EXE}.${ARCH}"
cp "PaperBoat/build-paperboat/paperboat.o2r" "dist/"
# The game's built-in torch reads config.yml and the asset yamls (assets/) next to the binary;
# ship them as extractor.zip to unpack into the port folder. This also replaces the LFS pointer
# for extractor.zip that the package job checks out with lfs: false.
(cd "${CDIR}/PaperBoat" && zip -qr "${CDIR}/dist/assets/extractor.zip" config.yml assets)
unzip -tq "${CDIR}/dist/assets/extractor.zip" || exit 1
ls -lha dist/ dist/assets/

mkdir -p ${CDIR}/dist/libs.${ARCH}
for file in "${FILES[@]}"; do
    cp "${SOURCE_DIR}/${file}" "${DEST_DIR}/" 2>/dev/null || echo "Warning: ${file} not found"
done

tar -czf "/workspace/${PORT_FOLDER}-linux-${ARCH}.tar.gz" -C ${CDIR}/dist .
pwd
ls -lha
