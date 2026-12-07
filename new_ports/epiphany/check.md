# check_port: epiphany

`check_port.sh epiphany --fix --fix-license` on 2026-12-07 17:21, commit 3f38efe.

**Result: ok, 1 warning(s)**

## Warnings

- pmcheck files.bmp (INFO): epiphany/data/gfx/epifont.bmp: Uncompressed true-colour bitmaps: epiphany/data/gfx/epifont.bmp (330 KB), epiphany/data/gfx/menu_background.bmp (900 KB), epiphany/data/gfx/menu_font.bmp (424 KB). Fix: Use PNG if whatever loads it reads PNG, otherwise an 8-bit indexed BMP.
