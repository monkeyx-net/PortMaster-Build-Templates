# check_port: opentennis

`check_port.sh opentennis --fix --fix-license` on 2026-12-16 19:19, commit 8bf369e.

**Result: ok, 3 warning(s)**

## Warnings

- pmcheck images.screenshot-copy (WARN): opentennis/screenshot.png: screenshot.png is the same file as cover.png. The screenshot shows the game running, captured on a device (4:3, 640x480); a copy of the cover tells players nothing about how it plays. Fix: Capture the game on a device and save it as screenshot.png.
- pmcheck port.json.availability (WARN): opentennis/port.json: availability is "full", but the player has to supply their own copy of a game (README.md: "disc image"). A game the player has to own is not free: PortMaster lists these ports as "paid". Fix: "availability": "paid"
- pmcheck legal.upstream (WARN): README.md: The port builds on https://github.com/FIZL0/opentennis: its `CREDITS.md` says "- **What stays local.** Research on the original (decompiler output, memory dumps, recordings, screenshots) stays on"; the repository is 70 days old; it has AI-assistant files (`.claude`, `AGENT.md`, `CLAUDE.md`). The hard rules take only vetted decompilations (public for years, known authors, never taken down), on Multiverse only, and no AI-made or unvetted ones; a reimplementation that takes its game logic from a decompilation counts as one. The crew decides. Fix: Say in the PR where the code comes from and how long the project has been public; the crew decides main, MV or neither.

## Notes

- aarch64 loads from libs.aarch64: libtheoradec.so.1
