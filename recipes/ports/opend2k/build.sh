#!/bin/bash

PORT_FOLDER="$1"
PORT_BUILD="$2"
PORT_EXE="$3"
ARCH="$4"
# The Love2D settings launcher needs libtheoradec on AmberELEC
FILES=()
[[ ${ARCH} == "aarch64" ]] && FILES+=(
  "libtheoradec.so.1"
)
CDIR=$(pwd)
DEST_DIR="${CDIR}/dist/libs.${ARCH}"
SOURCE_DIR="/usr/lib/${ARCH}-linux-gnu"

RECIPE="${CDIR}/recipes/ports/${PORT_FOLDER}"
WORK="${CDIR}/new_ports/${PORT_FOLDER}/source/_work"
SHIM="${WORK}/SDL"
SHIM_COMMIT=6057d79baf8321bf190479a699655f06cc2a962f

# SDL3 is bmdhacks' sdl2-backend shim, which runs on the CFW's own SDL2 (as legoisland). Its GPU
# API is off, so the 3D mode is unavailable and the game uses SDL's GLES2 renderer (2D modes).
mkdir -p "$WORK"
[ -d "${SHIM}/.git" ] || git clone -b sdl2-backend https://github.com/bmdhacks/SDL.git "$SHIM" || exit 1
git -C "$SHIM" checkout -q "$SHIM_COMMIT" || exit 1
git -C "$SHIM" apply --reverse --check "${RECIPE}/sdl3-sdl2-backend-fixes.patch" 2>/dev/null \
  || git -C "$SHIM" apply "${RECIPE}/sdl3-sdl2-backend-fixes.patch" || exit 1

# OpenD2K is C++20, which the Ubuntu 20.04 gcc/libstdc++ lacks: on aarch64 use clang with libc++
# linked statically. libSDL3.so links with the system ld (binutils 2.34), which lacks the
# --dependency-file option CMake passes to linkers it thinks support it.
CMAKE_ARGS=()
if [[ "${ARCH}" == "aarch64" ]]; then
  export CC=clang-18 CXX=clang++-18 CXXFLAGS="-stdlib=libc++"
  CMAKE_ARGS=(-DCMAKE_EXE_LINKER_FLAGS="-fuse-ld=lld -nostdlib++ -Wl,-Bstatic -lc++ -lc++abi -Wl,-Bdynamic")
  CMAKE_ARGS+=(-DCMAKE_LINK_DEPENDS_USE_LINKER=OFF)
fi

cd "new_ports/${PORT_FOLDER}/source"
cmake -S . -B build -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DD2K_APP_NAME=OpenD2K \
  -DD2K_SERVER=OFF \
  -DD2K_FETCH_SDL=ON \
  -DFETCHCONTENT_SOURCE_DIR_SDL3="$SHIM" \
  -DSDL_SDL2_BACKEND=ON -DSDL_GPU=OFF -DSDL_RENDER_GPU=OFF \
  -DSDL_X11=OFF -DSDL_WAYLAND=OFF -DSDL_KMSDRM=OFF -DSDL_VULKAN=OFF \
  -DSDL_PIPEWIRE=OFF -DSDL_PULSEAUDIO=OFF -DSDL_ALSA=OFF -DSDL_SNDIO=OFF -DSDL_OSS=OFF -DSDL_JACK=OFF \
  -DSDL_UNIX_CONSOLE_BUILD=ON \
  "${CMAKE_ARGS[@]}" || exit 1
grep -rq '#define SDL_VIDEO_DRIVER_SDL2 1' build/_deps/sdl3-build/include-config-release/build_config/SDL_build_config.h \
  || { echo "Error: SDL3 was configured without the SDL2 backend"; exit 1; }
cmake --build build --target d2k -j$(nproc) || exit 1

# The install rules give the game, libSDL3.so.0, campaigns/ and assets/; the option description
# clips (assets/option-clips, 28 MB) are left out
rm -rf build/stage
cmake --install build --prefix build/stage || exit 1
mkdir -p "${DEST_DIR}"
cp build/stage/d2k "${CDIR}/dist/${PORT_EXE}.${ARCH}"
cp build/stage/libSDL3.so.0 "${DEST_DIR}/"
strip "${CDIR}/dist/${PORT_EXE}.${ARCH}" "${DEST_DIR}/libSDL3.so.0" || true
mkdir -p "${CDIR}/dist/assets"
cp -r build/stage/campaigns "${CDIR}/dist/"
cp -r build/stage/assets/models build/stage/assets/terrain build/stage/assets/previews "${CDIR}/dist/assets/"
for file in "${FILES[@]}"; do
  cp "${SOURCE_DIR}/${file}" "${DEST_DIR}/" || echo "Warning: ${file} not found"
done
ls -lha "${CDIR}/dist" "${DEST_DIR}"

tar -czf "/workspace/${PORT_FOLDER}-linux-${ARCH}.tar.gz" -C "${CDIR}/dist" .
