# Berzerk for Atari 8-bit

Find a way out of each maze while dodging robot fire and staying clear of the walls. Destroy robots for points or head straight for an exit. Linger too long and Evil Otto joins the chase. Each exit leads to a new maze.

The game targets Atari XL/XE machines with at least 64 KB RAM, with NTSC as the primary timing target. It uses Mad Pascal and inline 6502 assembly, an ANTIC Mode E playfield, an ANTIC Mode 4 HUD, hardware player/missile graphics, software-rendered robots, and POKEY sound and digitized speech.

| Title screen | Gameplay |
| :---: | :---: |
| ![Berzerk title screen with level 1 selected](docs/screenshots/title.png) | ![Green player facing six yellow robots in a blue maze](docs/screenshots/gameplay.png) |

## Controls

Map a controller or keyboard to the first Atari joystick port in Altirra.

| When | Atari control | Action |
| --- | --- | --- |
| Title screen | OPTION | Cycle through starting levels 1 to 14 |
| Title screen | START or joystick trigger | Begin the game |
| High score preview | START or joystick trigger | Begin the game |
| High score preview | OPTION | Return to the title and select the next starting level |
| In a maze | Joystick | Move in eight directions |
| In a maze | Hold the trigger and tilt the joystick | Stand still and fire in the chosen direction |
| Initials entry | Joystick left/right | Cycle through letters A-Z |
| Initials entry | Joystick trigger | Confirm the current letter |

Release the trigger to move again. Pressing it with the stick centered does not fire.

## Game features

- Choose one of 14 starting levels. Clearing and escaping the first maze can earn a one-time starting-level bonus.
- Begin with three lives. Crossing 5,000 and 10,000 points awards one extra life at each milestone, accompanied by five beeps.
- Record the ten best completed games in the session's high score table. Qualifying players enter three initials, and the table displays score and final level. Scores reset when the game restarts.
- The title screen alternates with a ten-second high score preview after 15 seconds without button activity. The score table also appears after game over.
- Digitized announcements accompany the title, Otto's arrival and player death. Speech takes priority over other POKEY effects. The death sequence waits for its announcement to finish.

## Development environment

The build runs on Windows. Visual Studio Code is optional. Its included tasks use Windows PowerShell.

1. Install **Mad Pascal 1.7.8** and **MADS**. The build expects `mp.exe`, `mads.exe`, and the `base\` directory under the same toolchain folder. Make sure Mad Pascal can find the `atari`, `joystick`, `b_pmg`, and `b_system` units.
2. Install **Altirra** for running and debugging the Atari executable.
3. Edit the two machine-specific paths at the top of [.vscode/zbuild.bat](.vscode/zbuild.bat). Update the Mad Pascal library path in [src/berzerk.pas](src/berzerk.pas) to match your installation. For example, a local installation might use the following paths.

```bat
set "MP_DIR=C:\Atari\mp"
set "ALTIRRA=C:\Atari\Altirra\Altirra64.exe"
```

## Build and run

Open PowerShell in the repository root. For a first build, run the debug profile.

```powershell
.\.vscode\zbuild.bat .\src\berzerk.pas debug
```

The script creates `bin\`, compiles the game to 6502 assembly, and uses MADS to produce `bin\berzerk.xex`. It then launches Altirra with the debugger and loads the symbol file.

For a release build, run the following command. Altirra starts the game without opening the debugger.

```powershell
.\.vscode\zbuild.bat .\src\berzerk.pas release
```

Both profiles target Atari 8-bit (`-target:a8`, `-cpu:6502`) with a code origin of `$1000`. Debug defines `DEBUG`, starts with invincibility enabled, enables compiler diagnostics, and generates a listing (`.lst`) and symbols (`.lab`). Release defines `RELEASE` and uses normal collision handling. Both overwrite the same executable. To play again without rebuilding, open `bin\berzerk.xex` in Altirra.

### Visual Studio Code

Open the repository root as a folder. Create the root `bin` folder if needed so the tasks can write their logs. The executable and build logs are generated under `bin/`.

| Build | Command | Log |
| --- | --- | --- |
| Debug | Press **Ctrl+Shift+B** and choose **Mad Pascal: Debug / Run** | `bin/build-debug.log` |
| Release | Choose **Terminal > Run Task > Mad Pascal: Release / Run** | `bin/build-release.log` |

## Project layout

| Path | Contents |
| --- | --- |
| [src/berzerk.pas](src/berzerk.pas) | Entry point, game states, round setup, and main loop |
| [src/](src/) | Gameplay, graphics, audio, and scoring units (`bz_*.pas`), shared definitions, and sprite data (`.inc`) |
| [src/title.rc](src/title.rc) | Resource definitions for the title bitmap and font |
| [src/speech.rc](src/speech.rc) | Gameplay speech resources loaded beneath OS ROM |
| [src/bz_speech.pas](src/bz_speech.pas) | Speech announcements and shared playback buffer |
| [src/DigitizedSpeech.pas](src/DigitizedSpeech.pas) | POKEY PCM playback engine |
| [assets/](assets/) | Title graphics, Atari fonts and packed PCM speech |
| [docs/memory-map.md](docs/memory-map.md) | Current 64 KB memory layout, build history and speech storage |
| [docs/optimization.md](docs/optimization.md) | Deferred bugs, test checklist and optimization notes |
| [AGENTS.md](AGENTS.md) | Project development instructions |
| [.vscode/](.vscode/) | Editor settings and build tasks |
| [.vscode/zbuild.bat](.vscode/zbuild.bat) | Windows build and launch script |
| `bin/` | Generated executable, assembly, compiler diagnostics and task logs (ignored by Git) |
| `out/` | Isolated verification builds and experiments (ignored by Git) |
