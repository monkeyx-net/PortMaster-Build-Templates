#!/bin/bash

set -e

PORT_FOLDER="$1"
PORT_BUILD="$2"
PORT_EXE="$3"
ARCH="$4"

# The port is a Love2D client (launcher/ in the port folder) for the LANCommander server's REST
# API, so nothing is compiled. The upstream source is only fetched to track the server version.
# aarch64 bundles libtheoradec for the love_11.5 runtime on AmberELEC.
FILES=()
[[ ${ARCH} == "aarch64" ]] && FILES+=(
  "libtheoradec.so.1"
)

mkdir -p "new_ports/${PORT_FOLDER}/source/dist/libs.${ARCH}"
cd "new_ports/${PORT_FOLDER}/source"
for file in "${FILES[@]}"; do
  cp -L "/usr/lib/${ARCH}-linux-gnu/${file}" "dist/libs.${ARCH}/"
done

tar -czf "/workspace/${PORT_FOLDER}-linux-${ARCH}.tar.gz" -C dist .
ls -lhaR dist
