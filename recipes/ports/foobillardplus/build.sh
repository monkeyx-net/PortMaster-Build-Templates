#!/bin/bash

set -e

PORT_FOLDER="$1"
PORT_BUILD="$2"
PORT_EXE="$3"
ARCH="$4"
# The Love2D extract screen needs libtheoradec, which AmberELEC (aarch64 only) lacks
FILES=()
[[ ${ARCH} == "aarch64" ]] && FILES=(
  "libtheoradec.so.1"
)

cd "new_ports/${PORT_FOLDER}/source"

${PORT_BUILD}
cmake --build build -j"$(nproc)"

mkdir -p "dist/libs.${ARCH}"
cp "build/${PORT_EXE}" "dist/${PORT_EXE}.${ARCH}"
strip "dist/${PORT_EXE}.${ARCH}" || true

for file in "${FILES[@]}"; do
    cp -L "/usr/lib/${ARCH}-linux-gnu/${file}" "dist/libs.${ARCH}/"
done

# Game data (found next to the binary, <exe dir>/data) goes in one archive that the launcher
# extracts on first run. Sorted, fixed mtime/owner and gzip -n, so both arch builds match.
tar --sort=name --mtime='2020-01-01 00:00Z' --owner=0 --group=0 --numeric-owner \
    --exclude=data/browser.sh -cf - data | gzip -9n > dist/assets.tar.gz

tar -czf "/workspace/${PORT_FOLDER}-linux-${ARCH}.tar.gz" -C dist .
ls -lha dist
