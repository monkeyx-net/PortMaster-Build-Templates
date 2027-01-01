# check_port: stuntcarracer

`check_port.sh stuntcarracer --fix --fix-license` on 2027-01-01 12:23, commit 1d1d092.

**Result: ok, 0 warning(s)**

## Fixed by --fix

- port.json: items_opt null -> [], attr.image -> null (as the JSON generator writes them)
- Stunt Car Racer.sh:21: change "> file" to ": > file" (SC2188)
- set attr.min_glibc from "" to "2.29" (stuntcarracer.aarch64 needs GLIBC_2.29)
- shrink screenshot.png from 143 to 46 kB (256 colours)
