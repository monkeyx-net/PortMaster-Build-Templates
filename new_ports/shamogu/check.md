# check_port: shamogu

`check_port.sh shamogu --fix` on 2026-12-31 10:02, commit a7aade347.

**Result: ok, 0 warning(s)**

## Fixed by --fix

- port.json: items_opt null -> [], attr.image -> null (as the JSON generator writes them)
