## Notes
A lightweight client for [LANCommander](https://github.com/LANCommander/LANCommander), written in Love2D for PortMaster. Thanks to the LANCommander team for the server and its API.

Sign in to a LANCommander server on your network (host:port, plain HTTP; the default port is 1337), then install, update, uninstall and play the games in your library. Start > Browse depot lists every game the server offers you; A adds one to your library. Only games with a native Linux build for your device run: give them a Primary action marked for Linux on the server. Windows games, game scripts (PowerShell) and redistributables are not supported.

Games are installed to `lancommander/games`. The server address, sign-in and installed games are kept in `lancommander/conf/state.json`.

Saves use the official launcher's format, so they move between this client and the official launchers. The newest save is downloaded before a game starts and the save is uploaded after it exits. If the server cannot be reached then, the upload is retried the next time the client reaches it.

Without a network or with the server down, the client lists the installed games (marked Offline) and they can still be played; installing and updating need the server. Saves made offline are uploaded once the server is back (press Y to reconnect) and are not replaced by an older copy from the server. Play sessions are recorded on the server (a small helper keeps the session alive while the game runs).

## Controls

| Button | Action |
|--|--|
| Dpad / Left Analog | Navigate |
| L1 / R1 | Page up / down |
| A | Install or play / add to library (depot) / select |
| B | Back (depot: return to library) |
| X | Game menu (play, update, uninstall) |
| Y | Refresh library |
| Start | Menu (browse depot, refresh, sign out, quit) |
| Select | Quit |

On the on-screen keyboard: A types, B deletes, X adds a space, Y toggles shift, Start accepts and Select cancels.

## Compile

Nothing is compiled: the client is Lua and runs on PortMaster's `love_11.5` runtime. Its source is `LANCommander.Launcher.Light/src` in the `light` branch of [monkeyx-net/LANCommander](https://github.com/monkeyx-net/LANCommander/tree/light), a fork of [LANCommander/LANCommander](https://github.com/LANCommander/LANCommander). `recipes/ports/lancommander` copies it to `lancommander/launcher/` and bundles `libtheoradec.so.1` for aarch64 (needed by the runtime on AmberELEC).
