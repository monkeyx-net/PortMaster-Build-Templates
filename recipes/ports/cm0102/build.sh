#!/bin/bash

set -e

PORT_FOLDER="$1"
PORT_BUILD="$2"
PORT_EXE="$3"
ARCH="$4"

# The recompiler translates the original cm0102.exe (3.9.68) into C, so the build needs that file. Take it
# from upstream's Linux AppImage of the same release, checked against the release's SHA256SUMS. Only the
# exe is read; no game file goes into the port.
TAG=$(jq -r .source.port_version "recipes/ports/${PORT_FOLDER}/recipe.json")
REL="https://github.com/maxevans60/cm0102-bosman-edition/releases/download/${TAG}"
APPIMAGE="CM0102-Bosman-Edition-${TAG#v}-x86_64.AppImage"
mkdir -p /tmp/cm0102 && cd /tmp/cm0102
curl -fsSL -o SHA256SUMS "${REL}/SHA256SUMS"
[ -f "${APPIMAGE}" ] || curl -fsSL -o "${APPIMAGE}" "${REL}/${APPIMAGE}"
grep " ${APPIMAGE}\$" SHA256SUMS | sha256sum -c

# The builders have no pip or squashfs-tools (the AppImage is zstd squashfs): a venv with pip from upstream's
# hash-pinned zipapp, capstone for the recompiler, PySquashfsImage and zstandard to read the AppImage.
curl -fsSL -o pip.pyz https://bootstrap.pypa.io/pip/zipapp/pip-24.0.pyz
echo "1af141650f2b1e71bf9d856db74324042b4bfe3a36c37f8c2b3e2d8d6b3da411  pip.pyz" | sha256sum -c
python3 -m venv --without-pip venv
venv/bin/python pip.pyz install --quiet "capstone==5.0.6" PySquashfsImage zstandard
venv/bin/python -I - "${APPIMAGE}" <<'PY'
import struct, sys
from PySquashfsImage import SquashFsImage
with open(sys.argv[1], "rb") as f:
    head = f.read(64)
shoff, = struct.unpack_from("<Q", head, 0x28)
shentsize, shnum = struct.unpack_from("<HH", head, 0x3A)
img = SquashFsImage.from_file(sys.argv[1], offset=shoff + shentsize * shnum)   # the squashfs follows the ELF runtime
with open("cm0102.exe", "wb") as out:
    out.write(img.select("/usr/share/game/cm0102.exe").read_bytes())
PY
grep -P '\tcm0102.exe$' "/workspace/new_ports/${PORT_FOLDER}/source/tools/clean_files/manifest.tsv" | cut -f1 | sed 's/$/  cm0102.exe/' | sha256sum -c

cd "/workspace/new_ports/${PORT_FOLDER}/source"
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DCM0102_EXE=/tmp/cm0102/cm0102.exe \
  -DRECOMP_PYTHON=/tmp/cm0102/venv/bin/python
${PORT_BUILD}

rm -rf dist && mkdir -p dist/licenses
cp build/cm0102_recomp "dist/${PORT_EXE}.${ARCH}"
strip "dist/${PORT_EXE}.${ARCH}"
cp LICENSE dist/licenses/LICENSE.cm0102-bosman-edition.txt
cp packaging/licences/mbedtls-LICENSE.txt dist/licenses/LICENSE.mbedtls.txt

ldd "dist/${PORT_EXE}.${ARCH}" || true
objdump -T "dist/${PORT_EXE}.${ARCH}" | grep -o 'GLIBC_[0-9.]*' | sort -uV | tail -1

tar -czf "/workspace/${PORT_FOLDER}-linux-${ARCH}.tar.gz" -C dist .
ls -lha dist
