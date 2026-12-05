## Notes
Thanks to the [LANCommander](https://github.com/LANCommander/LANCommander) team for the launcher.

This port only runs the launcher: sign in to a LANCommander server on your network and browse its library. Installing and running the server's (mostly Windows) games from a handheld is not supported.

Runs under the Westonpack runtime (Avalonia needs X11). Starts in big-screen mode. Settings and data are kept in `lancommander/Data`.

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
