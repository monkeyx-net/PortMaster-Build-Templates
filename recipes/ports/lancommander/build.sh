#!/bin/bash

set -e

PORT_FOLDER="$1"
PORT_BUILD="$2"
PORT_EXE="$3"
ARCH="$4"

mkdir -p "new_ports/${PORT_FOLDER}/source/dist"
cd "new_ports/${PORT_FOLDER}/source"

# aarch64 only: the workflow builds both arches, so x86_64 ships an empty tarball.
if [[ "${ARCH}" != "aarch64" ]]; then
  tar -czf "/workspace/${PORT_FOLDER}-linux-${ARCH}.tar.gz" -T /dev/null
  exit 0
fi

# The builder images do not ship .NET, so install the SDK into $HOME (HOME=/tmp in the container).
# The container has no ICU; the published app is built with InvariantGlobalization for the same reason.
export DOTNET_ROOT="${HOME}/.dotnet"
export DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1
export DOTNET_CLI_TELEMETRY_OPTOUT=1
export PATH="${DOTNET_ROOT}:${PATH}"
if ! command -v dotnet >/dev/null 2>&1; then
  curl -sSfL https://dot.net/v1/dotnet-install.sh | bash -s -- --channel 10.0 --install-dir "${DOTNET_ROOT}" --no-path
fi
dotnet --version

${PORT_BUILD}

# Single-file app; its native libraries (SkiaSharp, HarfBuzzSharp, SQLite) are left beside it
# and go to libs.aarch64. libSDL3 (gamepad support) is dropped: SDL must come from the CFW and
# gptokeyb maps the controls to the keys the launcher uses.
mkdir -p "dist/libs.${ARCH}"
cp publish/LANCommander.Launcher "dist/${PORT_EXE}.${ARCH}"
FILES=(libSkiaSharp.so libHarfBuzzSharp.so libe_sqlite3.so)
for f in "${FILES[@]}"; do
  cp "publish/$f" "dist/libs.${ARCH}/"
done
strip "dist/libs.${ARCH}/"*.so || true
ls -la publish
readelf -d "dist/libs.${ARCH}/"*.so | grep NEEDED || true

tar -czf "/workspace/${PORT_FOLDER}-linux-${ARCH}.tar.gz" -C dist .
ls -lhaR dist
