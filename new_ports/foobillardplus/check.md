# check_port: foobillardplus

`check_port.sh foobillardplus --fix --fix-license` on 2026-12-20 21:25, commit 176afbd.

**Result: ok, 1 warning(s)**

## Warnings

- pmcheck images.screenshot-copy (WARN): foobillardplus/screenshot.png: screenshot.png is the same file as cover.png. The screenshot shows the game running, captured on a device (4:3, 640x480); a copy of the cover tells players nothing about how it plays. Fix: Capture the game on a device and save it as screenshot.png.

## Notes

- aarch64 loads from libs.aarch64: libtheoradec.so.1
