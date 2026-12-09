#!/bin/bash

set -e

PORT_FOLDER="$1"
PORT_BUILD="$2"
PORT_EXE="$3"
ARCH="$4"

cd "new_ports/${PORT_FOLDER}/source"

# Handheld menus (no window size or controller-device rows) on both arches; aarch64 uses GLES2, x86_64 desktop GL
cmake -S port -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DRALLY_DESKTOP=OFF
${PORT_BUILD}

rm -rf dist && mkdir -p dist/licenses
cp "build/game/${PORT_EXE}" "dist/${PORT_EXE}.${ARCH}"
strip "dist/${PORT_EXE}.${ARCH}"
# Replacement art packs, without the *.orig.png templates (those are original game data)
find overrides -type f ! -name '*.orig.png' ! -name LICENSE -exec cp --parents {} dist/ \;
cp LICENSE dist/licenses/LICENSE.rally-championship-remaster.txt
cp overrides/LICENSE dist/licenses/LICENSE.overrides.txt
cp port/third_party/miniaudio/LICENSE dist/licenses/LICENSE.miniaudio.txt
sed -n '/^This software is available under 2 licenses/,$p' port/third_party/stb/stb_image.h > dist/licenses/LICENSE.stb_image.txt

ldd "dist/${PORT_EXE}.${ARCH}" || true
objdump -T "dist/${PORT_EXE}.${ARCH}" | grep -o 'GLIBC_[0-9.]*' | sort -uV | tail -1

tar -czf "/workspace/${PORT_FOLDER}-linux-${ARCH}.tar.gz" -C dist .
ls -lha dist
