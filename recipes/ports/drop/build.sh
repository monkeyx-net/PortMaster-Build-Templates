#!/bin/bash

set -e

PORT_FOLDER="$1"
PORT_BUILD="$2"
PORT_EXE="$3"
ARCH="$4"
# The Love2D front end needs libtheoradec, which AmberELEC (aarch64 only) lacks
FILES=()
[[ ${ARCH} == "aarch64" ]] && FILES=(
  "libtheoradec.so.1"
)

# drop-pm (Rust backend + Love2D front end) lives in this repo, in drop-pm/; the Drop source fetched
# to new_ports/drop/source is the server and desktop client whose API it talks to.
# The builder images do not ship Rust (HOME=/tmp in the build container)
export CARGO_HOME="${HOME}/.cargo"
export RUSTUP_HOME="${HOME}/.rustup"
if ! command -v cargo >/dev/null 2>&1; then
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs \
    | sh -s -- -y --profile minimal --default-toolchain stable --no-modify-path
fi
export PATH="${CARGO_HOME}/bin:${PATH}"
export CARGO_TARGET_DIR="${PWD}/new_ports/${PORT_FOLDER}/source/target"

${PORT_BUILD}

DIST="new_ports/${PORT_FOLDER}/source/dist"
rm -rf "${DIST}" && mkdir -p "${DIST}/launcher" "${DIST}/libs.${ARCH}"
cp "${CARGO_TARGET_DIR}/release/${PORT_EXE}" "${DIST}/${PORT_EXE}.${ARCH}"
cp drop-pm/ui/*.lua "${DIST}/launcher/"
# The aarch64 builder image builds its own libtheoradec (without cairo) into this folder
for file in "${FILES[@]}"; do
  cp -L "/usr/lib/${ARCH}-linux-gnu/${file}" "${DIST}/libs.${ARCH}/" || { echo "Error: ${file} not found"; exit 1; }
done

ldd "${DIST}/${PORT_EXE}.${ARCH}" || true
objdump -T "${DIST}/${PORT_EXE}.${ARCH}" | grep -o 'GLIBC_[0-9.]*' | sort -uV | tail -1

tar -czf "/workspace/${PORT_FOLDER}-linux-${ARCH}.tar.gz" -C "${DIST}" .
ls -lhaR "${DIST}"
