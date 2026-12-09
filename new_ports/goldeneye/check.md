# check_port: goldeneye

`check_port.sh goldeneye --fix --fix-license` on 2026-12-09 17:05, commit fcbe0c1.

**Result: ok, 9 warning(s)**

## Warnings

- licenses/ names should be LICENSE.\<component>.txt: NOTICE.goldeneye.txt 
- screenshot.png is a generated placeholder: replace it before submitting (test_port.sh --screenshot DEV)
- cover.png is a generated placeholder: replace it before submitting (test_port.sh --screenshot DEV)
- pmcheck structure.too-many-files (WARN): 548 files in the package (limit 100). Pack the bulk data into a .tar.gz extracted on first launch. Largest folders by file count: prepare-assets. Fix: Leave the binary, the library folder (libs.aarch64/, libs/), licenses/ and the control .ini outside the archive.
- pmcheck port.json.exp (INFO): goldeneye/port.json: exp is true: the port is hidden by default. Only for released ports that should stay hidden.
- pmcheck files.missing-doc (WARN): goldeneye/prepare-assets/d88_emit.py: goldeneye/prepare-assets/d88_emit.py sends the player to internals.md, which the package does not contain. Fix: Point it at README.md, or ship the file.
- pmcheck sh.echo-message (WARN): GoldenEye 007.sh:38: This message goes to the log, the player never sees it before the exit. Fix: pm_show_error "..." --title "..." before the exit (an older PortMaster shows the text alone)
- pmcheck sh.comments (INFO): GoldenEye 007.sh:50: Multi-line comment block; keep comments to one short line per fix.
- pmcheck files.extra-code (WARN): goldeneye/prepare-assets/modprepare.py: The package ships 4889 lines of Python of its own in 10 files (goldeneye/prepare-assets/modprepare.py 1047, goldeneye/prepare-assets/d43_emit.py 947, goldeneye/prepare-assets/d88_emit.py 514). Merged ports of this kind ship at most 614 lines outside the shared patcher helpers (gmKtool.py, GMblob.py ...), and only 26 of 1428 ports ship any, mostly small game tools. Code like this has to be read line by line in review, and it runs on the handheld as root. Fix: Keep the launch in the script and PortMaster's helpers; put game features into the game itself. If a patch step needs a tool, use a shared Patcher helper or a short `tools/patchscript`.

## Fixed by --fix

- GoldenEye 007.sh:22: change "> file" to ": > file" (SC2188)
- set attr.min_glibc from "" to "2.29" (ge007.aarch64 needs GLIBC_2.29)
- add ## Compile section to README.md
