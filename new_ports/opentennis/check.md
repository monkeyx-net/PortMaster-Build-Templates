# check_port: opentennis

`check_port.sh opentennis --fix --fix-license` on 2026-12-16 20:20, commit 57f2ea8.

**Result: ok, 2 warning(s)**

## Warnings

- pmcheck port.json.store (INFO): opentennis/port.json: availability is "paid" but store is empty. The store page of a game that is sold goes in port.json's `store` list (278 of the 292 paid ports in the catalog have one), so players can find where to buy it. Fix: "store": [{"name": "Steam", "gameurl": "https://store.steampowered.com/app/\<id>/", "developerurl": "https://\<developer site>/"}]
- pmcheck legal.upstream (WARN): README.md: The port builds on https://github.com/FIZL0/opentennis: its `CREDITS.md` says "- **What stays local.** Research on the original (decompiler output, memory dumps, recordings, screenshots) stays on"; the repository is 70 days old; it has AI-assistant files (`.claude`, `AGENT.md`, `CLAUDE.md`). The hard rules take only vetted decompilations (public for years, known authors, never taken down), on Multiverse only, and no AI-made or unvetted ones; a reimplementation that takes its game logic from a decompilation counts as one. The crew decides. Fix: Say in the PR where the code comes from and how long the project has been public; the crew decides main, MV or neither.

## Notes

- aarch64 loads from libs.aarch64: libtheoradec.so.1
