#!/bin/bash

set -e

PORT_FOLDER="$1"
PORT_BUILD="$2"
PORT_EXE="$3"
ARCH="$4"
CDIR="${PWD}"
SRC="${CDIR}/new_ports/${PORT_FOLDER}/source"
DEPS="${SRC}/deps.${ARCH}"
LIBDIR="/usr/lib/${ARCH}-linux-gnu"
FLAC_VERSION=1.4.3
ZLIB_VERSION=1.3.1
AVIF_VERSION=v1.1.1
OXIPNG_VERSION=10.2.1
# The Love2D extractor needs libtheoradec, which AmberELEC (aarch64 only) lacks
FILES=()
[[ ${ARCH} == "aarch64" ]] && FILES=(
  "libtheoradec.so.1"
)

# Endless Sky is C++20, which the Ubuntu 20.04 gcc/libstdc++ lacks: on aarch64 use clang
# with libc++ linked statically (also for FLAC++)
CMAKE_ARGS=()
if [[ "${ARCH}" == "aarch64" ]]; then
  export CC=clang-18 CXX=clang++-18 CXXFLAGS="-stdlib=libc++"
  CMAKE_ARGS=(-DCMAKE_EXE_LINKER_FLAGS="-fuse-ld=lld -nostdlib++ -Wl,-Bstatic -lc++ -lc++abi -Wl,-Bdynamic -L${DEPS}/lib")
else
  CMAKE_ARGS=(-DCMAKE_EXE_LINKER_FLAGS="-L${DEPS}/lib")
fi

# FLAC++, minizip and libavif are not in the builder images or on CFWs: build them as static
# libraries. libavif has no codec (the game's own images are PNG/JPEG; AVIF is only for plugins).
if [[ ! -f "${DEPS}/lib/libavif.a" ]]; then
  rm -rf "${DEPS}" && mkdir -p "${DEPS}/src" && cd "${DEPS}/src"
  wget -q "https://github.com/xiph/flac/releases/download/${FLAC_VERSION}/flac-${FLAC_VERSION}.tar.xz"
  wget -q "https://github.com/madler/zlib/releases/download/v${ZLIB_VERSION}/zlib-${ZLIB_VERSION}.tar.gz"
  wget -q -O libavif.tar.gz "https://github.com/AOMediaCodec/libavif/archive/refs/tags/${AVIF_VERSION}.tar.gz"
  tar -xf "flac-${FLAC_VERSION}.tar.xz" && tar -xf "zlib-${ZLIB_VERSION}.tar.gz" && tar -xf libavif.tar.gz

  cmake -S "flac-${FLAC_VERSION}" -B flac-build -G Ninja -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="${DEPS}" -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
    -DBUILD_SHARED_LIBS=OFF -DBUILD_CXXLIBS=ON -DWITH_OGG=OFF -DBUILD_PROGRAMS=OFF \
    -DBUILD_EXAMPLES=OFF -DBUILD_TESTING=OFF -DBUILD_DOCS=OFF -DINSTALL_MANPAGES=OFF
  cmake --build flac-build && cmake --install flac-build

  mkdir -p "${DEPS}/include/minizip" "${DEPS}/lib/pkgconfig"
  for f in ioapi unzip zip; do
    ${CC:-cc} -O2 -fPIC -c "zlib-${ZLIB_VERSION}/contrib/minizip/${f}.c" -o "minizip-${f}.o"
    cp "zlib-${ZLIB_VERSION}/contrib/minizip/${f}.h" "${DEPS}/include/minizip/"
  done
  ar rcs "${DEPS}/lib/libminizip.a" minizip-*.o
  printf '%s\n' "prefix=${DEPS}" 'Name: minizip' 'Description: zlib contrib minizip' \
    "Version: ${ZLIB_VERSION}" "Libs: -L${DEPS}/lib -lminizip -lz" "Cflags: -I${DEPS}/include" \
    > "${DEPS}/lib/pkgconfig/minizip.pc"

  cmake -S "libavif-${AVIF_VERSION#v}" -B avif-build -G Ninja -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="${DEPS}" -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
    -DBUILD_SHARED_LIBS=OFF -DAVIF_LIBYUV=OFF -DAVIF_BUILD_APPS=OFF -DAVIF_BUILD_TESTS=OFF
  cmake --build avif-build && cmake --install avif-build
  # libavif installs its CMake config only for shared or vcpkg builds; the game links target "avif"
  mkdir -p "${DEPS}/lib/cmake/libavif"
  printf '%s\n' 'add_library(avif STATIC IMPORTED)' \
    "set_target_properties(avif PROPERTIES IMPORTED_LOCATION \"${DEPS}/lib/libavif.a\" INTERFACE_INCLUDE_DIRECTORIES \"${DEPS}/include\")" \
    > "${DEPS}/lib/cmake/libavif/libavif-config.cmake"
fi

cd "${SRC}"
# Low memory: decode large images at 1/2 ("Reduce large graphics"), 1/4 or 1/8 size (longest side
# over $ES_IMAGE_MAX_SIZE) instead of shrinking them after loading, and read only the size of
# deferred images (upstream allocates all frames at full size: 276 MB for star/smoke ring).
# Images named "<name>@down<N>" (see assets below) keep N times their size in game.
patch -p1 -N -r - < "${CDIR}/recipes/ports/${PORT_FOLDER}/endless-sky-portmaster.patch" \
  || grep -q "SetReduceOnRead" source/image/ImageBuffer.h
# Draw the mouse cursor in game (no SDL cursor on KMSDRM devices); D-pad moves between buttons in menus
patch -p1 -N -r - < "${CDIR}/recipes/ports/${PORT_FOLDER}/endless-sky-cursor.patch" \
  || grep -q "NavigateZones" source/Panel.h
# The UI needs 1000x500 and never scales below 100%: let it shrink to fit 640x480 and 720x720
sed -i '/minZoom = max(minZoom, 100);/d' source/Screen.cpp
if grep -q 'minZoom = max(minZoom, 100);' source/Screen.cpp; then echo "Error: Screen.cpp not patched"; exit 1; fi

# GLEW is only used for desktop OpenGL, but upstream always looks for it
sed -i 's/^if(NOT APPLE)$/if(NOT APPLE AND NOT ES_GLES)/' CMakeLists.txt
grep -q 'if(NOT APPLE AND NOT ES_GLES)' CMakeLists.txt || { echo "Error: GLEW check not patched"; exit 1; }

# GLES 3: link libGLESv2 where upstream links GLVND's libOpenGL (not on libmali CFWs).
# libjpeg, libmad and libuuid are linked statically (CFWs ship other libjpeg sonames or none).
export PKG_CONFIG_PATH="${DEPS}/lib/pkgconfig"
cmake -S . -B build -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_PREFIX_PATH="${DEPS}" \
  -DCMAKE_CXX_FLAGS="${CXXFLAGS} -I${DEPS}/include" \
  -DES_GLES=ON -DBUILD_TESTING=OFF \
  -DOPENGL_opengl_LIBRARY="${LIBDIR}/libGLESv2.so" \
  -DJPEG_LIBRARY="${LIBDIR}/libjpeg.a" \
  -DLIBMAD_LIB_RELEASE="${LIBDIR}/libmad.a" \
  -DUUID_LIB="${LIBDIR}/libuuid.a" \
  "${CMAKE_ARGS[@]}"

${PORT_BUILD}

rm -rf dist && mkdir -p dist/licenses "dist/libs.${ARCH}"
cp "build/${PORT_EXE}" "dist/${PORT_EXE}.${ARCH}"
strip "dist/${PORT_EXE}.${ARCH}"
cp credits.txt keys.txt dist/
for file in "${FILES[@]}"; do
  path=$(ldconfig -p | awk -v l="$file" '$1 == l { print $NF; exit }')
  cp -L "$path" "dist/libs.${ARCH}/" 2>/dev/null || echo "Warning: ${file} not found"
done

# Smaller assets, same look at 1080p: PNGs recompressed losslessly (oxipng, ~25%), and images over
# 2048 px (stars, UI backgrounds) shrunk to fit and renamed "@down<N>" so the game keeps their size.
# Not ship/ and asteroid/ (collision masks are made from the pixels), font/ and icon/ (not sprites),
# or names that already have an "@" marker.
ASSETS="${SRC}/_assets"
rm -rf "${ASSETS}" && mkdir -p "${ASSETS}"
cp -r data shaders sounds images "${ASSETS}/"
OXIPNG="${DEPS}/oxipng-${OXIPNG_VERSION}-${ARCH}-unknown-linux-musl/oxipng"
[[ -x "${OXIPNG}" ]] || wget -qO- "https://github.com/shssoichiro/oxipng/releases/download/v${OXIPNG_VERSION}/oxipng-${OXIPNG_VERSION}-${ARCH}-unknown-linux-musl.tar.gz" \
  | tar -xz -C "${DEPS}"
cd "${ASSETS}"
find images -type f \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' \) ! -name '*@*' \
  ! -path 'images/ship/*' ! -path 'images/asteroid/*' ! -path 'images/font/*' ! -path 'images/icon/*' -print0 \
  | xargs -0 identify -format '%w %h %i\n' 2>/dev/null \
  | while read -r w h f; do
      n=1
      while (( (w > h ? w : h) / n > 2048 )); do n=$((n * 2)); done
      (( n > 1 )) || continue
      convert "$f" -filter Box -resize "$((w / n))x$((h / n))!" -quality 92 "${f%.*}@down${n}.${f##*.}"
      rm "$f"
    done
"${OXIPNG}" -q -o 2 --strip safe -i off -r images

# Game files (7000+ small files install slowly from the zip) go in archives that the launcher
# extracts on first run. ~300 MB in all, so they are split (images/ per subfolder) into
# assets<N>.tar.gz of at most ~90 MB each, under GitHub's 100 MB file limit. Sorted, fixed
# mtime/owner and gzip -n, so both arch builds write the same archives.
part=1 size=0 list=()
pack() {
  tar --sort=name --mtime='2020-01-01 00:00Z' --owner=0 --group=0 --numeric-owner -cf - "${list[@]}" \
    | gzip -9n > "${SRC}/dist/assets${part}.tar.gz"
  part=$((part + 1)) size=0 list=()
}
for d in data shaders sounds images/*; do
  s=$(du -sm "$d" | cut -f1)
  (( size + s > 90 && ${#list[@]} )) && pack
  list+=("$d") size=$((size + s))
done
pack
cd "${SRC}"
cp license.txt dist/licenses/LICENSE.endless-sky.txt
cp copyright dist/licenses/LICENSE.endless-sky-assets.txt
cp "${DEPS}/src/flac-${FLAC_VERSION}/COPYING.Xiph" dist/licenses/LICENSE.flac.txt
cp "${DEPS}/src/libavif-${AVIF_VERSION#v}/LICENSE" dist/licenses/LICENSE.libavif.txt
cp "${DEPS}/src/zlib-${ZLIB_VERSION}/LICENSE" dist/licenses/LICENSE.minizip.txt

ldd "dist/${PORT_EXE}.${ARCH}" || true
objdump -T "dist/${PORT_EXE}.${ARCH}" | grep -o 'GLIBC_[0-9.]*' | sort -uV | tail -1

tar -czf "/workspace/${PORT_FOLDER}-linux-${ARCH}.tar.gz" -C dist .
ls -lha dist
