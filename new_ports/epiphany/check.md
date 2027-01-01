# check_port: epiphany

`check_port.sh epiphany --fix --fix-license` on 2027-01-01 10:02, commit c2e648a.

**Result: ok, 3 warning(s)**

## Warnings

- pmcheck files.bmp (INFO): epiphany/data/gfx/epifont.bmp: Uncompressed true-colour bitmaps: epiphany/data/gfx/epifont.bmp (330 KB), epiphany/data/gfx/menu_background.bmp (900 KB), epiphany/data/gfx/menu_font.bmp (424 KB). Fix: Use PNG if whatever loads it reads PNG, otherwise an 8-bit indexed BMP.
- pmcheck sh.mkdir-guard (WARN): Epiphany.sh:25: `mkdir -p conf || exit 1` treats `mkdir` inside the port's own folder as something that can fail. The template calls `mkdir -p` on its own line. Fix: mkdir -p "$GAMEDIR/conf"
- pmcheck sh.cd-exit (INFO): Epiphany.sh:24: `cd "$GAMEDIR" || exit` is not the template (11 of 1536 merged ports); `$GAMEDIR` is the port's own folder and always exists. Fix: `cd $GAMEDIR`
