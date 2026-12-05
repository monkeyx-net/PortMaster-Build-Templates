## Notes
A small client for [Drop](https://droposs.org), the open-source, self-hosted game distribution platform. Drop's own desktop client needs WebKitGTK, which handhelds do not have, so this port has its own front end that talks to Drop's client API.

Enter the address of your Drop server (for example `drop.lan:3000`; turn on HTTPS for servers behind TLS). The port shows a code: open Drop in a browser on another device, choose "Authorize client" in your account menu and enter it. The device then shows your library and collections with their covers.

This first version only browses the library. Installing and playing games comes next; only Linux games built for the device's CPU will run.

The server address, this device's sign-in key and the cover cache are kept in `drop/Data`. Sign out from the menu to remove the key.

## Controls

| Button | Action |
|--|--|
| Dpad / Left Analog | Navigate |
| A | Select / details |
| B | Back |
| Y | Refresh library |
| L1 / R1 | Page up / down |
| Start | Menu |
| Select + Start | Quit |

## Compile

GitHub Actions automatic build of `drop-pm` from this repo (`drop-pm/`: Rust backend and Love2D front end), which talks to the API of [Drop-OSS/drop](https://github.com/Drop-OSS/drop): `recipes/ports/drop`, Rust stable:

`cargo build --release --locked --manifest-path drop-pm/Cargo.toml`
