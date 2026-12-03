# check_port: gridrunner

`check_port.sh gridrunner --test` on 2026-12-03 06:09, commit c97bde66d.

**Result: dry run, changes: none; 1 error(s) left, 6 warning(s)**

## Errors

- gameinfo.xml \<image> ./gridrunner/cover.png does not exist

## Warnings

- no aarch64 binaries in new_ports/gridrunner/gridrunner/gridrunner (not built yet?)
- no screenshot.png (make_images.sh creates a placeholder)
- no cover.png (make_images.sh creates a placeholder)
- pmcheck files.missing (WARN): Missing screenshot.png (next to the .sh or in the game folder).
- pmcheck gameinfo.image (ERROR): gridrunner/gameinfo.xml: \<image> points to cover.png, but the package has no cover.png next to the .sh or in the game folder. Fix: Add cover.png, or use \<image>./gridrunner/screenshot.png\</image>.
- pmcheck images.no-cover (INFO): No cover.png; the screenshot is used in its place. Fix: Make one with https://portmaster.games/tools/cover-generator/
