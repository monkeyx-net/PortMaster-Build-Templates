#!/bin/bash

set -e

PORT_FOLDER="$1"
PORT_BUILD="$2"
PORT_EXE="$3"
ARCH="$4"

cd "new_ports/${PORT_FOLDER}/source"

${PORT_BUILD}
cmake --build build -j"$(nproc)"

mkdir -p dist
cp "build/${PORT_EXE}" "dist/${PORT_EXE}.${ARCH}"
strip "dist/${PORT_EXE}.${ARCH}" || true

# Game data is found next to the binary (<exe dir>/data).
rm -rf dist/data
cp -r data dist/data
rm -f dist/data/browser.sh

tar -czf "/workspace/${PORT_FOLDER}-linux-${ARCH}.tar.gz" -C dist .
ls -lha dist
