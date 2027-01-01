# check_port: defendguin

`check_port.sh defendguin --fix --fix-license` on 2027-01-01 12:23, commit 1d1d092.

**Result: ok, 27 warning(s)**

## Warnings

- no license for bundled libs.aarch64/libdb-5.3.so libs.x86_64/libdb-5.3.so: add licenses/LICENSE.db.txt (no URL in license_urls)
- no license for bundled libs.aarch64/libreadline.so.8 libs.x86_64/libreadline.so.8: add licenses/LICENSE.readline.txt (no URL in license_urls)
- no license for bundled libs.aarch64/libmad.so.0 libs.x86_64/libmad.so.0: add licenses/LICENSE.mad.txt (no URL in license_urls)
- no license for bundled libs.aarch64/libtinfo.so.6 libs.x86_64/libtinfo.so.6: add licenses/LICENSE.tinfo.txt (no URL in license_urls)
- no license for bundled libs.aarch64/libSDL_mixer-1.2.so.0 libs.x86_64/libSDL_mixer-1.2.so.0: add licenses/LICENSE.SDL_mixer.txt (no URL in license_urls)
- no license for bundled libs.aarch64/libmikmod.so.3 libs.x86_64/libmikmod.so.3: add licenses/LICENSE.mikmod.txt (no URL in license_urls)
- libglib-2.0.so.0 (x86_64) is needed by libs.x86_64/libinstpatch-1.0.so.2 but not bundled or in cfw_provided: check ldd on devices
- libglib-2.0.so.0 (aarch64) is needed by libs.aarch64/libinstpatch-1.0.so.2 libs.aarch64/libfluidsynth.so.2 but not bundled or in cfw_provided: check ldd on devices
- libsndfile.so.1 (aarch64) is needed by libs.aarch64/libinstpatch-1.0.so.2 libs.aarch64/libfluidsynth.so.2 but not bundled or in cfw_provided: check ldd on devices
- libgobject-2.0.so.0 (x86_64) is needed by libs.x86_64/libinstpatch-1.0.so.2 but not bundled or in cfw_provided: check ldd on devices
- libgmodule-2.0.so.0 (aarch64) is needed by libs.aarch64/libfluidsynth.so.2 but not bundled or in cfw_provided: check ldd on devices
- libgobject-2.0.so.0 (aarch64) is needed by libs.aarch64/libinstpatch-1.0.so.2 libs.aarch64/libfluidsynth.so.2 but not bundled or in cfw_provided: check ldd on devices
- libsndfile.so.1 (x86_64) is needed by libs.x86_64/libinstpatch-1.0.so.2 but not bundled or in cfw_provided: check ldd on devices
- libdbus-1.so.3 (aarch64) is needed by libs.aarch64/libfluidsynth.so.2 but not bundled or in cfw_provided: check ldd on devices
- libfluidsynth.so.3 (x86_64) is needed by libs.x86_64/libSDL_mixer-1.2.so.0 but not bundled or in cfw_provided: check ldd on devices
- build.sh FILES copies libfluidsynth.so.2 for x86_64 but libs.x86_64/ has none and only aarch64 loads it: move it to a [[ ${ARCH} == "aarch64" ]] && FILES+=( ) block
- build.sh FILES copies libFLAC.so.8 for x86_64 but libs.x86_64/ has none and only aarch64 loads it: move it to a [[ ${ARCH} == "aarch64" ]] && FILES+=( ) block
- build.sh FILES copies libFLAC.so.12 for aarch64 but libs.aarch64/ has none and only x86_64 loads it: move it to a [[ ${ARCH} == "x86_64" ]] && FILES+=( ) block
- pmcheck structure.too-many-files (WARN): 297 files in the package (limit 100). Pack the bulk data into a .tar.gz extracted on first launch. Largest folders by file count: data. Fix: Leave the binary, the library folder (libs.aarch64/, libs/), licenses/ and the control .ini outside the archive.
- pmcheck files.bmp (INFO): defendguin/data/images/loader/loading.bmp: Uncompressed true-colour bitmap: defendguin/data/images/loader/loading.bmp (1122 KB). Fix: Use PNG if whatever loads it reads PNG, otherwise an 8-bit indexed BMP.
- pmcheck bin.needed (INFO): 5 needed libraries not bundled and not on the known CFW list: libdbus-1.so.3 (defendguin/libs.aarch64/libfluidsynth.so.2), libglib-2.0.so.0 (defendguin/libs.aarch64/libfluidsynth.so.2), libgmodule-2.0.so.0 (defendguin/libs.aarch64/libfluidsynth.so.2), libgobject-2.0.so.0 (defendguin/libs.aarch64/libfluidsynth.so.2), libsndfile.so.1 (defendguin/libs.aarch64/libfluidsynth.so.2). Fix: Check on device; bundle a library only if a device reports it missing.
- pmcheck licenses.component (WARN): defendguin/libs.aarch64/libdb-5.3.so: No licence found mentioning 'db' (defendguin/libs.aarch64/libdb-5.3.so). Fix: Add defendguin/licenses/LICENSE.db.
- pmcheck licenses.component (WARN): defendguin/libs.aarch64/libmikmod.so.3: No licence found mentioning 'mikmod' (defendguin/libs.aarch64/libmikmod.so.3). Fix: Add defendguin/licenses/LICENSE.mikmod.
- pmcheck licenses.component (WARN): defendguin/libs.aarch64/libreadline.so.8: No licence found mentioning 'readline' (defendguin/libs.aarch64/libreadline.so.8). Fix: Add defendguin/licenses/LICENSE.readline.
- pmcheck licenses.component (WARN): defendguin/libs.aarch64/libtinfo.so.6: No licence found mentioning 'tinfo' (defendguin/libs.aarch64/libtinfo.so.6). Fix: Add defendguin/licenses/LICENSE.tinfo.
- pmcheck gptk.button (WARN): defendguin/defendguin.gptk:1: Unknown button/option 'select' (classic gptokeyb ignores it, so f4 is never sent). Fix: back = f4
- pmcheck gptk.button (WARN): defendguin/defendguin.gptk:2: Unknown button/option 'select' (classic gptokeyb ignores it, so add_alt is never sent). Fix: back = add_alt

## Fixed by --fix

- port.json: items_opt null -> [], attr.image -> null (as the JSON generator writes them)
- set Defendguin.sh to 644 (staged in git)
- set attr.min_glibc from "" to "2.29" (libs.aarch64/libSDL_mixer-1.2.so.0 needs GLIBC_2.29)
- shrink cover.png from 104 to 86 kB (64 colours)

## Fixed by --fix-license

- fetch licenses/LICENSE.flac.txt for libs.aarch64/libFLAC.so.8 libs.x86_64/libFLAC.so.12 from https://raw.githubusercontent.com/xiph/flac/master/COPYING.Xiph
- fetch licenses/LICENSE.fluidsynth.txt for libs.aarch64/libfluidsynth.so.2 from https://raw.githubusercontent.com/FluidSynth/fluidsynth/master/LICENSE
- fetch licenses/LICENSE.SDL2_image.txt for libs.aarch64/libSDL-1.2.so.0 libs.x86_64/libSDL-1.2.so.0 from https://raw.githubusercontent.com/libsdl-org/SDL_image/SDL2/LICENSE.txt
- fetch licenses/LICENSE.jack.txt for libs.aarch64/libjack.so.0 libs.x86_64/libjack.so.0 from https://raw.githubusercontent.com/jackaudio/jack2/develop/COPYING
- fetch licenses/LICENSE.libinstpatch.txt for libs.aarch64/libinstpatch-1.0.so.2 libs.x86_64/libinstpatch-1.0.so.2 from https://raw.githubusercontent.com/swami/libinstpatch/master/COPYING

## Notes

- aarch64 loads from libs.aarch64: libFLAC.so.8 libSDL-1.2.so.0 libSDL_mixer-1.2.so.0 libdb-5.3.so libfluidsynth.so.2 libinstpatch-1.0.so.2 libjack.so.0 libmad.so.0 libmikmod.so.3 libreadline.so.8 libtinfo.so.6
- x86_64 loads from libs.x86_64: libFLAC.so.12 libSDL-1.2.so.0 libSDL_mixer-1.2.so.0 libdb-5.3.so libinstpatch-1.0.so.2 libjack.so.0 libmad.so.0 libmikmod.so.3 libreadline.so.8 libtinfo.so.6
