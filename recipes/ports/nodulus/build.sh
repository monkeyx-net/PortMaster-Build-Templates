#!/bin/bash

set -e

PORT_FOLDER="$1"
PORT_BUILD="$2"
PORT_EXE="$3"
ARCH="$4"

# aarch64 only: PortMaster has no x86_64 Mono runtime. The workflow wants an x86_64 tarball,
# so it gets an empty one.
if [[ "${ARCH}" != "aarch64" ]]; then
  mkdir -p "new_ports/${PORT_FOLDER}/source/dist"
  tar -czf "/workspace/${PORT_FOLDER}-linux-${ARCH}.tar.gz" -C "new_ports/${PORT_FOLDER}/source/dist" .
  return 0 2>/dev/null || exit 0
fi

cd "new_ports/${PORT_FOLDER}/source"

# FNA is a submodule, which GitHub's source archives leave out. 24.06 is the commit upstream pins
# (the last release on SDL2 alone).
rm -rf lib/FNA
git clone --quiet --depth 1 --branch 24.06 --recurse-submodules --shallow-submodules \
  https://github.com/FNA-XNA/FNA lib/FNA

# The builder images have no zig (used by build_native.sh) or .NET SDK
TOOLS=$(mktemp -d)
ZIG="zig-$(uname -m)-linux-0.17.1"
declare -A ZIG_SHA256=(
  [zig-aarch64-linux-0.17.1]=a1546d5646eb184437918d6635ca6b762a0e889eac09cef720ee7a1ed3fe7795
  [zig-x86_64-linux-0.17.1]=3581863e3cbcfd0fce0efc682ce7e9e93da96668a977791d356a26d2a7e9b17a
)
curl -fsSL --retry 3 -o "${TOOLS}/zig.tar.xz" "https://ziglang.org/download/0.17.1/${ZIG}.tar.xz"
echo "${ZIG_SHA256[$ZIG]}  ${TOOLS}/zig.tar.xz" | sha256sum -c -
tar -xJf "${TOOLS}/zig.tar.xz" -C "${TOOLS}"

curl -fsSL --retry 3 -o "${TOOLS}/dotnet-install.sh" https://dot.net/v1/dotnet-install.sh
bash "${TOOLS}/dotnet-install.sh" --channel 8.0 --install-dir "${TOOLS}/dotnet" --no-path
export PATH="${TOOLS}/${ZIG}:${TOOLS}/dotnet:${PATH}"
export DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_NOLOGO=1
export DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1   # no ICU needed
# The workflow's user has no /etc/passwd entry in the container, so .NET can't create the named mutex
# NuGet's first-run migration takes. This marker says the migration is done (there is nothing to migrate).
mkdir -p "${HOME}/.local/share/NuGet/Migrations"
touch "${HOME}/.local/share/NuGet/Migrations/1"

# libFNA3D and libFAudio against glibc 2.17, then the game (net48, run by Mono) and its licenses
bash tools/build_native.sh "${ARCH}"
bash ${PORT_BUILD}

# Only what is built: the launcher, metadata and images are in new_ports/
mv dist/nodulus/libs "dist/nodulus/libs.${ARCH}"
tar -czf "/workspace/${PORT_FOLDER}-linux-${ARCH}.tar.gz" -C dist/nodulus gamedata licenses "libs.${ARCH}"
ls -lhaR dist/nodulus/gamedata dist/nodulus/libs.${ARCH}
rm -rf "${TOOLS}"
