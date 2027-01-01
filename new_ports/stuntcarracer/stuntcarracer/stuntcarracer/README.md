## Notes
Thanks to [ptitSeb](https://github.com/ptitSeb/stuntcarremake/tree/master) for creating this game.

[https://github.com/ptitSeb/stuntcarremake/tree/master](https://github.com/ptitSeb/stuntcarremake/tree/master)


## Controls

| Button | Action |
|--|--|
| Dpad | UP Accelerate Down Brake Left and Right |
| Left Analog | UP Accelerate Down Brake Left and Right |
| Back | Pause |
| Start | Return to track menu |
| A | Start Race |
| B | Boost |
| X | Toggle Super League Mode |
| Y | Reverses/flips the car 180 degrees |
| L1 | Speed up (decrease frame gap) |
| L3 | Unpause game |
| R1 | Slow down (increase frame gap) |
| a_hk | Track 1 |
| b_hk | Track 2 |
| x_hk | Track 3 |
| y_hk | Track 4 |
| l1_hk | Track 5 |
| r1_hk | Track 6 |
| l2_hk | Track 7 |
| r2_hk | Track 8 |

## Compile

GitHub Actions automatic [build](https://github.com/monkeyx-net/PortMaster-Build-Templates)

Built with [PortMaster-Build-Templates](https://github.com/monkeyx-net/PortMaster-Build-Templates) from [ptitSeb/stuntcarremake](https://github.com/ptitSeb/stuntcarremake). The recipe folder [recipes/ports/stuntcarracer](https://github.com/monkeyx-net/PortMaster-Build-Templates/tree/main/recipes/ports/stuntcarracer) holds `build.sh`, which reads `recipe.json` and builds with CMake (`-DSTUNT_SDL2=ON -DOpenGL_GL_PREFERENCE=LEGACY`: SDL2 and desktop GL, which gl4es provides on the devices). The build steps are in `build.sh`.
