#!/bin/bash

set -e

PORT_FOLDER="$1"
PORT_BUILD="$2"
PORT_EXE="$3"
ARCH="$4"

RECIPE_DIR="$(pwd)/recipes/ports/${PORT_FOLDER}"
cd "new_ports/${PORT_FOLDER}/source"

# Upstream is fixed at 640x360 (16:9) and resizes its window to fullscreen after creating it: use the
# display's shape (640x480 on 4:3) and create the window fullscreen
patch -p1 -N -r - < "${RECIPE_DIR}/epiphany-display.patch" || true
grep -q 'SDL_GetDesktopDisplayMode' src/epiconfig.cpp && grep -q 'SDL_WINDOW_FULLSCREEN_DESKTOP;' src/screen.cpp || { echo "Error: display patch did not apply"; exit 1; }

# Sprites are blended pixel by pixel although they are opaque, which drops to a few FPS on slow CPUs: copy
# them, and only draw what is on screen
patch -p1 -N -r - < "${RECIPE_DIR}/epiphany-blit.patch" || true
grep -q 'SDL_BLENDMODE_NONE' src/surface.cpp && grep -q 'SDL_BLENDMODE_NONE' src/fonts/SFont.c && grep -q 'SDL_SetClipRect' src/screen.cpp || { echo "Error: blit patch did not apply"; exit 1; }

# Start fullscreen so the game fills the screen on KMSDRM
sed -i 's/m_fullscreen = false;/m_fullscreen = true;/' src/epiconfig.cpp

# Save directly in the port directory on level advancement and before shutdown.
if ! patch -p1 -R -f --dry-run < "${RECIPE_DIR}/epiphany-save.patch" >/dev/null 2>&1; then
    patch -p1 -N -r - < "${RECIPE_DIR}/epiphany-save.patch"
fi

autoreconf -fi
./configure LDFLAGS="-L/usr/local/lib"
make -j$(nproc)

mkdir -p dist/data
cp "src/${PORT_EXE}" "dist/${PORT_EXE}.${ARCH}"
strip "dist/${PORT_EXE}.${ARCH}" || true
cp -r data/gfx data/sfx data/maps data/epiphany.scr dist/data/
rm -f dist/data/*/Makefile* dist/data/*/.cvsignore

tar -czf "/workspace/${PORT_FOLDER}-linux-${ARCH}.tar.gz" -C dist .
