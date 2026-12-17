## Notes

This port is dedicated to Martin H.

Endless Sky is a free, GPL-3 space exploration, trading and combat game by
Michael Zahniser and the Endless Sky contributors: https://endless-sky.github.io/
Image and sound credits are in `licenses/LICENSE.endless-sky-assets.txt`.

Built for OpenGL ES 3.0 (the device needs GLES 3). The game was designed for
1024x768 and up; on smaller screens this build shrinks the interface to fit.
The "Handheld layout" plugin narrows the menus and the planet screen so that
less shrinking is needed (80% at 640x480 instead of 60%); the player and ship
info screens are wider and shrink further while they are open. The narrower
layouts are from mandresve's
[EndlessSky-ARM-Port](https://github.com/mandresve/EndlessSky-ARM-Port) and the
compact planet screen from
[endless-mobile](https://github.com/thewierdnut/endless-mobile) by thewierdnut.

A launcher before the game sets the interface and text size, the flight view
and the memory options, and shows the controls; the game starts by itself after
5 seconds unless a button is pressed. The interface size defaults to 150%,
which the game lowers to what fits (80% at 640x480, 90% at 720x720, 140% at
1280x720), and the text size to large (18 px; 14 and 16 px are the other choices,
16 px added by this build; for conversations, descriptions and missions). All
of these are also in the game's Preferences.

The "Readable text" plugin (on by default; Preferences, Plugins) draws the
interface font 10% larger and the grey text brighter.

The game files ship as `assets*.tar.gz` and are extracted on the first run,
which takes a few minutes.

The images are converted at build time to ETC2-compressed textures (`.ktx`,
with [etcpak](https://github.com/wolfpld/etcpak)): they stay compressed on the
GPU, so the game fits in 1 GB of RAM and the download is much smaller. Large
images (stars, backgrounds; not the interface) are stored at half size. The KTX
loader and the conversion rules are from
[endless-mobile](https://github.com/thewierdnut/endless-mobile) by thewierdnut.
"Defer loading images" is on by default, so land, star and planet images load
only when needed.

The startup log (`log.txt`) lists the SDL video driver, screen size, GPU and
RAM. `kill -USR1 $(pidof endless-sky.aarch64)` saves a screenshot of the next
frame as `conf/screenshot-<n>.bmp`.

Saves, pilots, preferences and plugins are kept in `endlesssky/conf/`.
Plugins go in `conf/plugins/`. Plugin images in AVIF format are not supported.

## Controls

| Button | Action |
|--|--|
| Left stick | Steer / Thrust |
| D-pad | Steer / Thrust, menu buttons |
| Right stick | Mouse |
| A | Click |
| B | Enter |
| X | Fire secondary |
| Y | Land |
| L1 | Next target |
| R1 | Fire primary |
| L2 | Afterburner |
| R2 | Hyperspace jump |
| L3 | Map |
| R3 | Player info |
| Start | Menu |
| Select | Hotkey (hold) |
| Select + A | Board |
| Select + B | Hail |
| Select + X | Select secondary |
| Select + Y | Scan |
| Select + L1 | Nearest hostile |
| Select + R1 | Deploy fighters |
| Select + L2 | Cloak |
| Select + R2 | Pause |

Up thrusts, Down turns to reverse, Left and Right turn. In menus the D-pad moves
the cursor to the next button (where the screen does not use the arrow keys itself),
including dialog buttons, preference rows and start scenarios. A new pilot gets a
random name, so it can be accepted with B (Enter). The extra menu navigation, the
random name and the diagnostics come from mandresve's
[EndlessSky-ARM-Port](https://github.com/mandresve/EndlessSky-ARM-Port). The gamepad is mapped to
keyboard and mouse by `endless-sky.gptk`; the keys the buttons send are the
game's defaults, so changing a key in the game's controls menu moves it off the
button.

## Compile

Built with [PortMaster-Build-Templates](https://github.com/monkeyx-net/PortMaster-Build-Templates) from [endless-sky/endless-sky](https://github.com/endless-sky/endless-sky). The recipe folder [recipes/ports/endlesssky](https://github.com/monkeyx-net/PortMaster-Build-Templates/tree/main/recipes/ports/endlesssky) holds `build.sh`, which reads `recipe.json` and applies the patches and files in that folder before running the build command:

```sh
cmake --build build
```
