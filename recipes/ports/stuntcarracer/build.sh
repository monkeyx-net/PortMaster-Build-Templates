#!/bin/bash

set -e

PORT_FOLDER="$1"
PORT_BUILD="$2"
PORT_EXE="$3"
ARCH="$4"

cd "new_ports/${PORT_FOLDER}/source"

# SDL2 and desktop GL (gl4es on the devices, loaded by the launcher's libgl_*.txt). LEGACY links
# libGL.so.1 itself: the default GLVND split (libOpenGL/libGLX) bypasses gl4es.
cmake -S . -B build \
    -DCMAKE_BUILD_TYPE=Release \
    -DSTUNT_SDL2=ON \
    -DOpenGL_GL_PREFERENCE=LEGACY
cmake --build build -j"$(nproc)"

mkdir -p dist
cp "build/${PORT_EXE}" "dist/${PORT_EXE}.${ARCH}"
strip "dist/${PORT_EXE}.${ARCH}" || true
cp -r Bitmap Sounds Tracks DejaVuSans-Bold.ttf dist/

tar -czf "/workspace/${PORT_FOLDER}-linux-${ARCH}.tar.gz" -C dist .
