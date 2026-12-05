#!/bin/bash

set -e

PORT_FOLDER="$1"
PORT_BUILD="$2"
PORT_EXE="$3"
ARCH="$4"

RECIPE_DIR="$(pwd)/recipes/ports/${PORT_FOLDER}"
SQLITE_URL="https://www.sqlite.org/2026/sqlite-amalgamation-3530300.zip"  # the SQLite SQLitePCLRaw 2.1.12 ships
PSL_NATIVE_TAG="v700.0.0"                                                  # Microsoft.PowerShell.Native version

mkdir -p "new_ports/${PORT_FOLDER}/source/dist"
cd "new_ports/${PORT_FOLDER}/source"

# aarch64 only: the workflow builds both arches, so x86_64 ships an empty tarball.
if [[ "${ARCH}" != "aarch64" ]]; then
  tar -czf "/workspace/${PORT_FOLDER}-linux-${ARCH}.tar.gz" -T /dev/null
  exit 0
fi

# Hand games to the launch script instead of running them under the launcher's Westonpack session,
# and implement the headless "Run" verb the script runs them with. GitHub archives have CRLF files.
sed -i 's/\r$//' $(grep '^+++ b/' "${RECIPE_DIR}/handoff.patch" | cut -c7-)
git apply "${RECIPE_DIR}/handoff.patch"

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

# The NuGet builds of e_sqlite3 (SQLite) and psl-native (PowerShell, for game scripts) need glibc 2.34
# and 2.33, so build both here against the builder's older glibc.
mkdir -p native
curl -sSfL -o native/sqlite.zip "${SQLITE_URL}"
unzip -q -o -j native/sqlite.zip '*/sqlite3.c' -d native
gcc -O2 -shared -fPIC -o native/libe_sqlite3.so native/sqlite3.c \
  -DSQLITE_ENABLE_COLUMN_METADATA -DSQLITE_ENABLE_FTS4 -DSQLITE_ENABLE_FTS5 -DSQLITE_ENABLE_RTREE \
  -DSQLITE_ENABLE_MATH_FUNCTIONS -DSQLITE_DEFAULT_FOREIGN_KEYS=1 -lpthread -ldl -lm
git clone -q --depth 1 -b "${PSL_NATIVE_TAG}" https://github.com/PowerShell/PowerShell-Native.git native/psn
cmake -S native/psn/src/libpsl-native/src -B native/psn-build -DCMAKE_BUILD_TYPE=Release
cmake --build native/psn-build -j"$(nproc)"

# Single-file app; native libraries go to libs.aarch64. libSDL3 (gamepad support) is left out: SDL must
# come from the CFW, and gptokeyb maps the controls to the keys the launcher uses. libSkiaSharp NEEDs
# libfontconfig, which not every CFW ships.
mkdir -p "dist/libs.${ARCH}"
cp publish/LANCommander.Launcher "dist/${PORT_EXE}.${ARCH}"
FILES=(
  libSkiaSharp.so
  libHarfBuzzSharp.so
  libe_sqlite3.so
  libpsl-native.so
  libfontconfig.so.1
)
for f in "${FILES[@]}"; do
  src=$(find native/libe_sqlite3.so native/psn-build publish /usr/lib/aarch64-linux-gnu -maxdepth 2 -name "$f" | head -n 1)
  [[ -n "$src" ]] || { echo "Error: $f not found"; exit 1; }
  cp -L "$src" "dist/libs.${ARCH}/"
done
strip "dist/libs.${ARCH}/"*.so* || true
for f in "dist/libs.${ARCH}/"*; do
  echo "== $f: $(readelf -d "$f" | sed -n 's/.*NEEDED.*\[\(.*\)\]/\1/p' | tr '\n' ' ')"
done

tar -czf "/workspace/${PORT_FOLDER}-linux-${ARCH}.tar.gz" -C dist .
ls -lhaR dist
