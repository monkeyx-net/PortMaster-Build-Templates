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
# ETC2 compressor for the .ktx textures (es-ktx.cpp)
ETCPAK_VERSION=2.1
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
# Patches (each file's header explains it): ETC2 .ktx loader (from endless-mobile), low-memory
# image loading, controls for gptokeyb's mouse (cursor, D-pad between buttons, from mandresve's
# port: more screens reachable, random pilot name), log diagnostics and SIGUSR1 screenshots,
# UI zoom below 100% for small screens (with the handheld layout plugin below), 16 px UI font.
# (-N and the grep allow re-running on an already patched source)
apply() { patch -p1 -N -r - < "${CDIR}/recipes/ports/${PORT_FOLDER}/$1" || grep -q "$2" "$3"; }
apply endless-sky-ktx.patch "KtxFile.cpp" source/CMakeLists.txt
apply endless-sky-portmaster.patch "SetReduceOnRead" source/image/ImageBuffer.h
apply endless-sky-controls.patch "NavigateZones" source/Panel.h
apply endless-sky-diagnostics.patch "RequestScreenshot" source/GameWindow.cpp
apply endless-sky-zoom.patch "PushFullUI" source/Screen.h
apply endless-sky-font16.patch "FONT_16_NAME" source/GameData.cpp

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

# Game files go in the x86_64 build only (the package step extracts both arch builds into one folder,
# and etcpak's NEON and SSE code give slightly different blocks).
if [[ "${ARCH}" == "x86_64" ]]; then
# Images: ETC2 .ktx textures (compressed on the GPU, large ones halved with their original size stored)
# made from upstream's PNG/JPEG by es-ktx (etcpak), not the PNG/JPEG themselves. Upstream images go in
# only for sprites es-ktx could not convert, and for font/ (loaded as PNG). Sounds stay upstream's WAV.
ETCPAK="${DEPS}/etcpak-${ETCPAK_VERSION}"
if [[ ! -d "${ETCPAK}" ]]; then
  wget -qO- "https://github.com/wolfpld/etcpak/archive/refs/tags/${ETCPAK_VERSION}.tar.gz" | tar -xz -C "${DEPS}"
fi
${CXX:-g++} ${CXXFLAGS} -std=c++20 -O2 -pthread -I"${ETCPAK}" -o "${DEPS}/es-ktx" \
  "${CDIR}/recipes/ports/${PORT_FOLDER}/es-ktx.cpp" "${ETCPAK}"/{ProcessRGB,Tables,Dither}.cpp -lpng -ljpeg
ASSETS="${SRC}/_assets"
rm -rf "${ASSETS}" && mkdir -p "${ASSETS}/images"
cp -r data shaders sounds "${ASSETS}/"
# 16 px UI font (endless-sky-font16.patch): the 18 px one (98 glyphs in a row) scaled to 16/18
fw=$(identify -format '%w' images/font/ubuntu18r.png) fh=$(identify -format '%h' images/font/ubuntu18r.png)
convert images/font/ubuntu18r.png -filter Triangle -resize "$((fw / 98 * 16 / 18 * 98))x$((fh * 16 / 18))!" \
  -define png:exclude-chunks=date,time PNG32:images/font/ubuntu16r.png
"${DEPS}/es-ktx" images "${ASSETS}/images"
# Sprite name + kind (@2x, @sw) of an image file, as the game's ImageFileData reads it
BLEND_FRAME='^(.*)[-+~=^][0-9]*$'
sprite_key() {
  local n="${1%.*}" k=""
  [[ $n == *@2x ]] && n="${n%@2x}" k="2x"
  n="${n%@1x}"
  [[ $n == *@sw ]] && n="${n%@sw}" k="${k}sw"
  [[ $n =~ $BLEND_FRAME ]] && n="${BASH_REMATCH[1]}"
  echo "${n}|${k}"
}
declare -A HAVE_KTX
while IFS= read -r f; do HAVE_KTX["$(sprite_key "$f")"]=1; done \
  < <(cd "${ASSETS}/images" && find . -type f -name '*.ktx' | sed 's|^\./||')
fallback=0
while IFS= read -r f; do
  [[ ${HAVE_KTX["$(sprite_key "$f")"]} ]] && continue
  mkdir -p "${ASSETS}/images/$(dirname "$f")" && cp "images/$f" "${ASSETS}/images/$f"
  fallback=$((fallback + 1))
done < <(cd images && find . -type f | sed 's|^\./||')
echo "images: $(find "${ASSETS}/images" -name '*.ktx' | wc -l) .ktx, ${fallback} upstream files without a .ktx"

# Plugin "Readable text" for small screens (the UI is drawn at 80% on 640x480): each glyph of the
# UI fonts enlarged to 110% about its baseline in a wider cell (the game measures glyph widths
# from the image, so text wraps by the new size), and brighter grey text colours.
READABLE="${ASSETS}/plugins/readable"
mkdir -p "${READABLE}/data" "${READABLE}/images/font"
printf '%s\n' 'name "Readable text"' \
  'about "Larger UI font and brighter grey text for small handheld screens (PortMaster port)."' \
  > "${READABLE}/plugin.txt"
printf '%s\n' 'color "bright" .88 .88 .88 0.' 'color "medium" .65 .65 .65 0.' 'color "dim" .42 .42 .42 0.' \
  > "${READABLE}/data/colors.txt"
for font in images/font/ubuntu14r.png images/font/ubuntu16r.png images/font/ubuntu18r.png; do
  fw=$(identify -format '%w' "$font") fh=$(identify -format '%h' "$font")
  cw=$((fw / 98)) ncw=$(((fw / 98 * 110 + 99) / 100))
  # baseline: the bottom of "x"
  base=$(convert "$font" -crop "${cw}x${fh}+$((cw * 88))+0" +repage -alpha extract -trim -format '%[fx:page.y+h]' info:)
  args=()
  for i in $(seq 0 97); do
    args+=( '(' "$font" -crop "${cw}x${fh}+$((i * cw))+0" +repage -resize 110% ')' \
      -geometry "+$((i * ncw))$(printf '%+d' $(((base * 100 - base * 110 - 50) / 100)))" -composite )
  done
  convert -size "$((ncw * 98))x${fh}" xc:none "${args[@]}" "PNG32:${READABLE}/${font}"
done
# Plugin "Handheld layout": menus and planet screen narrowed to 780 logical pixels (endless-sky-zoom.patch)
bash "${CDIR}/recipes/ports/${PORT_FOLDER}/handheld_layout/handheld-layout.sh" data/_ui/interfaces.txt \
  "${ASSETS}/plugins/handheld_layout"
cd "${ASSETS}"

# Game files (thousands of small files install slowly from the zip) go in archives that the launcher
# extracts on first run. They are split (images/ per subfolder) into
# assets<N>.tar.gz of at most ~90 MB each, under GitHub's 100 MB file limit. Sorted, fixed
# mtime/owner and gzip -n, so rebuilds write the same archives.
part=1 size=0 list=()
pack() {
  tar --sort=name --mtime='2020-01-01 00:00Z' --owner=0 --group=0 --numeric-owner -cf - "${list[@]}" \
    | gzip -9n > "${SRC}/dist/assets${part}.tar.gz"
  part=$((part + 1)) size=0 list=()
}
for d in data shaders sounds plugins images/*; do
  s=$(du -sm "$d" | cut -f1)
  (( size + s > 90 && ${#list[@]} )) && pack
  list+=("$d") size=$((size + s))
done
pack
cd "${SRC}"
fi
cp license.txt dist/licenses/LICENSE.endless-sky.txt
cp copyright dist/licenses/LICENSE.endless-sky-assets.txt
cp "${DEPS}/src/flac-${FLAC_VERSION}/COPYING.Xiph" dist/licenses/LICENSE.flac.txt
cp "${DEPS}/src/libavif-${AVIF_VERSION#v}/LICENSE" dist/licenses/LICENSE.libavif.txt
cp "${DEPS}/src/zlib-${ZLIB_VERSION}/LICENSE" dist/licenses/LICENSE.minizip.txt
[[ "${ARCH}" == "x86_64" ]] && cp "${ETCPAK}/LICENSE.txt" dist/licenses/LICENSE.etcpak.txt

ldd "dist/${PORT_EXE}.${ARCH}" || true
objdump -T "dist/${PORT_EXE}.${ARCH}" | grep -o 'GLIBC_[0-9.]*' | sort -uV | tail -1

tar -czf "/workspace/${PORT_FOLDER}-linux-${ARCH}.tar.gz" -C dist .
ls -lha dist
