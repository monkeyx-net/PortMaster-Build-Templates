# check_port: cm0102

`check_port.sh cm0102 --fix --fix-license` on 2027-01-02 13:14, commit bb2df6b.

**Result: ok, 4 warning(s)**

## Warnings

- screenshot.png is a generated placeholder: replace it before submitting (test_port.sh --screenshot DEV)
- cover.png is a generated placeholder: replace it before submitting (test_port.sh --screenshot DEV)
- pmcheck images.screenshot-copy (WARN): cm0102/screenshot.png: screenshot.png is the same file as cover.png. The screenshot shows the game running, captured on a device (4:3, 640x480); a copy of the cover tells players nothing about how it plays. Fix: Capture the game on a device and save it as screenshot.png.
- pmcheck legal.recomp (WARN): port.json: port.json calls this port a static recompilation ("recompiled"), and nothing in the package translates the game on the device. PortMaster accepts a recomp only when the player's own copy is translated, on the device or, if that isn't possible, on the player's computer with clear steps in the README. A prebuilt recompiled binary contains the game's translated code, so it can't ship, unless the game itself may be redistributed (freeware, shareware, open source). AI-generated recomps aren't accepted. The crew checks this one. Fix: Translate the player's copy on first launch (the recompiler's config or patch plus PortMaster's Patcher), or say in the PR why the binary may ship.
