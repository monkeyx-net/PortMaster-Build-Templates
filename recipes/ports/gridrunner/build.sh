#!/bin/bash

set -e

PORT_FOLDER="$1"
PORT_BUILD="$2"
PORT_EXE="$3"
ARCH="$4"

cd "new_ports/${PORT_FOLDER}/source"

# The asset generators need Python 3.10+; the Ubuntu 20.04 aarch64 builder has 3.8.
PYTHON=python3
if ! python3 -c 'import sys; sys.exit(sys.version_info < (3, 10))'; then
  curl -LsSf https://astral.sh/uv/install.sh | env UV_INSTALL_DIR="${HOME}/.local/bin" UV_NO_MODIFY_PATH=1 sh
  "${HOME}/.local/bin/uv" python install 3.12
  PYTHON=$("${HOME}/.local/bin/uv" python find 3.12)
fi

${PORT_BUILD} -DPython3_EXECUTABLE="${PYTHON}"
cmake --build build --target "${PORT_EXE}" -j"$(nproc)"

mkdir -p dist
cp "build/${PORT_EXE}" "dist/${PORT_EXE}.${ARCH}"
strip "dist/${PORT_EXE}.${ARCH}" || true

tar -czf "/workspace/${PORT_FOLDER}-linux-${ARCH}.tar.gz" -C dist .
ls -lha dist
