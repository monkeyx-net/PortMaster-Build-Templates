#!/bin/bash

set -e

PORT_FOLDER="$1"
PORT_BUILD="$2"
PORT_EXE="$3"
ARCH="$4"

cd "new_ports/${PORT_FOLDER}/source"

# Upstream refuses build folders inside the source tree
cmake -S . -B /tmp/rallymayhem-build -G Ninja -DCMAKE_BUILD_TYPE=Release
${PORT_BUILD}

rm -rf dist && mkdir -p dist
cp "/tmp/rallymayhem-build/${PORT_EXE}" "dist/${PORT_EXE}.${ARCH}"
strip "dist/${PORT_EXE}.${ARCH}"
# The game loads assets/font.ttf from next to its executable
cp -r assets dist/

ldd "dist/${PORT_EXE}.${ARCH}" || true
objdump -T "dist/${PORT_EXE}.${ARCH}" | grep -o 'GLIBC_[0-9.]*' | sort -uV | tail -1

tar -czf "/workspace/${PORT_FOLDER}-linux-${ARCH}.tar.gz" -C dist .
ls -lha dist
