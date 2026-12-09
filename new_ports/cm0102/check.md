# check_port: cm0102

`check_port.sh cm0102 --fix --fix-license` on 2026-12-09 18:39, commit b930c8f.

**Result: ok, 4 warning(s)**

## Warnings

- screenshot.png is a generated placeholder: replace it before submitting (test_port.sh --screenshot DEV)
- cover.png is a generated placeholder: replace it before submitting (test_port.sh --screenshot DEV)
- pmcheck ini.mouse-config (WARN): cm0102/cm0102.ini: Stick mouse without the standard [config] block (missing deadzone_mode, deadzone_scale, deadzone_x, deadzone_y); the cursor drifts.
- pmcheck ini.mouse-hires (INFO): cm0102/cm0102.ini: The cursor moves the same number of pixels on every screen, so on 1080p devices (RP5, Odin 2 and similar) it crosses the screen about three times slower than on 640x480 and feels sluggish. A speed bump for wide screens in the launch script fixes that. Fix: Before the $GPTOKEYB2 line:

## Fixed by --fix

- set attr.min_glibc from "" to "2.29" (cm0102.aarch64 needs GLIBC_2.29)
- add ## Compile section to README.md
