#!/bin/bash

PORT_FOLDER="$1"
PORT_BUILD="$2"
PORT_EXE="$3"
ARCH="$4"
# The Love2D extract screen needs libtheoradec, which AmberELEC (aarch64 only) lacks
FILES=()
[[ ${ARCH} == "aarch64" ]] && FILES=(
  "libtheoradec.so.1"
)

cd "new_ports/${PORT_FOLDER}/source"
# Fill the screen at its own resolution and scale the game's frame (1280x720 by default) to fit,
# instead of a 1280x720 window that is cropped on smaller screens
grep -q SDL_RenderSetLogicalSize src/system/draw.c || {
  sed -i 's/^\twindowFlags = 0;/\twindowFlags = SDL_WINDOW_FULLSCREEN_DESKTOP;/' src/system/init.c
  sed -i 's/SDL_WINDOWPOS_UNDEFINED, SDL_WINDOWPOS_UNDEFINED, app.winWidth/0, 0, app.winWidth/' src/system/init.c
  sed -i '/app.window = SDL_CreateWindow/a\	{ SDL_DisplayMode dm; if (SDL_GetDesktopDisplayMode(0, \&dm) == 0) SDL_SetWindowSize(app.window, dm.w, dm.h); }' src/system/init.c
  sed -i 's/app.fullscreen ? SDL_WINDOW_FULLSCREEN : 0/SDL_WINDOW_FULLSCREEN_DESKTOP/' src/game/options.c
  sed -i '/SDL_SetRenderTarget(app.renderer, NULL);/a\	SDL_RenderSetLogicalSize(app.renderer, app.winWidth, app.winHeight);' src/system/draw.c
}
${PORT_BUILD} || exit 1
mkdir -p "dist/libs.${ARCH}"
cp "${PORT_EXE}" "dist/${PORT_EXE}.${ARCH}"
strip "dist/${PORT_EXE}.${ARCH}" || true

for file in "${FILES[@]}"; do
    path=$(ldconfig -p | awk -v l="$file" '$1 == l { print $NF; exit }')
    cp -L "$path" "dist/libs.${ARCH}/" 2>/dev/null || echo "Warning: ${file} not found"
done

# Game data goes in one archive that the launcher extracts on first run. Sorted, fixed
# mtime/owner and gzip -n, so both arch builds write the same assets.tar.gz.
tar --sort=name --mtime='2020-01-01 00:00Z' --owner=0 --group=0 --numeric-owner -cf - data gfx music sound \
    | gzip -9n > dist/assets.tar.gz

tar -czf "/workspace/${PORT_FOLDER}-linux-${ARCH}.tar.gz" -C dist .
