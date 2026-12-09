#!/bin/bash

set -e

PORT_FOLDER="$1"
PORT_BUILD="$2"
PORT_EXE="$3"
ARCH="$4"

# The builder images do not ship Rust; rustup installs the version pinned in rust-toolchain.toml.
export CARGO_HOME="${HOME}/.cargo"
export RUSTUP_HOME="${HOME}/.rustup"
if ! command -v cargo >/dev/null 2>&1; then
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs \
    | sh -s -- -y --profile minimal --default-toolchain none --no-modify-path
fi
export PATH="${CARGO_HOME}/bin:${PATH}"

cd "new_ports/${PORT_FOLDER}/source"
cargo --version

# The in-game updater replaces the executable with upstream's linux-x86_64 release: PortMaster updates the port.
sed -i 's/if cfg!(all(target_os = "linux", target_arch = "x86_64")) {/if false {/' crates/w2-update/src/lib.rs
grep -q '^    if false {$' crates/w2-update/src/lib.rs || { echo "Error: updater patch did not apply"; exit 1; }

${PORT_BUILD}

mkdir -p dist
cp "target/release/w2-client" "dist/${PORT_EXE}.${ARCH}"
strip "dist/${PORT_EXE}.${ARCH}" || true

tar -czf "/workspace/${PORT_FOLDER}-linux-${ARCH}.tar.gz" -C dist .
ls -lha dist
