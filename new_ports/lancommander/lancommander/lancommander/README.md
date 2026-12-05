## Notes
Thanks to the [LANCommander](https://github.com/LANCommander/LANCommander) team for the launcher.

Sign in to a LANCommander server on your network, then install and play its games. Only games with a native Linux aarch64 build can run (mark their actions as Linux on the server); Windows games will not run.

Games are installed to `lancommander/games`. Settings, the database and logs are kept in `lancommander/Data`.

The launcher runs under the Westonpack runtime (Avalonia needs X11) and starts in big-screen mode. When you play a game, the launcher closes and the game runs on its own, so it gets the whole screen. The launcher still downloads and uploads saves, runs the game's scripts and records playtime, then opens again when the game exits. Quit a game from its own menu: Select + Start only closes the launcher.

## Controls

| Button | Action |
|--|--|
| Dpad / Left Analog | Navigate |
| A / Start | Select |
| B | Back |
| X | Context menu |
| Y | Next field (Tab) |
| L1 / R1 | Page up / down |
| Right Analog | Mouse |
| R2 / L2 | Left / right click |
| Select | Esc |
| Select + Start | Quit |

## Compile

GitHub Actions automatic build from [LANCommander/LANCommander](https://github.com/LANCommander/LANCommander): `recipes/ports/lancommander` (aarch64 only), .NET 10 SDK:

`dotnet publish LANCommander.Launcher/LANCommander.Launcher.csproj -c Release -r linux-arm64 --self-contained -p:PublishSingleFile=true -p:EnableCompressionInSingleFile=true -p:InvariantGlobalization=true -p:DebugType=none -o publish`

`handoff.patch` hands games to the launch script and implements the launcher's headless `Run` verb. SQLite (`libe_sqlite3.so`) and PowerShell's `libpsl-native.so` are built from source for an older glibc than the NuGet builds need.
