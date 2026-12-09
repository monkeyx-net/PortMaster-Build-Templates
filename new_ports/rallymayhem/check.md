# check_port: rallymayhem

`check_port.sh rallymayhem --test` on 2026-12-09 19:05, commit f3ffe9f0f.

**Result: dry run, changes: 1 for --fix; 3 error(s) left, 9 warning(s)**

## Errors

- ready-to-run port (rtr) with no licence for the game itself: add licenses/LICENSE.rallymayhem.txt with the game's licence, or the developer's permission to distribute (an image of it is fine)
- gameinfo.xml \<image> ./rallymayhem/cover.png does not exist
- licenses/ is empty

## Warnings

- no aarch64 binaries in new_ports/rallymayhem/rallymayhem/rallymayhem (not built yet?)
- README.md doesn't follow the template (## Notes / ## Controls / ## Compile): missing ## Compile. https://portmaster.games/tools/markdown-generator/ builds one
- no screenshot.png (make_images.sh creates a placeholder)
- no cover.png (make_images.sh creates a placeholder)
- pmcheck files.missing (WARN): Missing screenshot.png (next to the .sh or in the game folder).
- pmcheck licenses.empty (ERROR): rallymayhem/licenses/ is empty.
- pmcheck gameinfo.image (ERROR): rallymayhem/gameinfo.xml: \<image> points to cover.png, but the package has no cover.png next to the .sh or in the game folder. Fix: Add cover.png, or use \<image>./rallymayhem/screenshot.png\</image>.
- pmcheck images.no-cover (INFO): No cover.png; the screenshot is used in its place. Fix: Make one with https://portmaster.games/tools/cover-generator/
- pmcheck licenses.game (ERROR): rallymayhem/port.json: Ready-to-run port with no licence for the game itself (only library licences found). Fix: Add rallymayhem/licenses/LICENSE.rallymayhem.txt with the game's licence, or the developer's permission to distribute (an image of it is fine).

## To fix with --fix

- add ## Compile section to README.md

## Notes

- shellcheck not installed, launcher lint skipped
