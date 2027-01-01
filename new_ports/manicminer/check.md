# check_port: manicminer

`check_port.sh manicminer --fix --fix-license` on 2027-01-01 12:12, commit 09f8703.

**Result: ok, 0 warning(s)**

## Fixed by --fix

- port.json: items_opt null -> [], attr.image -> null (as the JSON generator writes them)
- set Manic Miner.sh to 644 (staged in git)
- Manic Miner.sh:22: change "> file" to ": > file" (SC2188)
- letterbox cover.png from 400x300 to 640x480
- shrink cover.png from 218 to 55 kB (256 colours)
