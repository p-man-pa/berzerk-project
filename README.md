# Berzerk for Atari 8-bit

Find a way out of each maze while dodging robot fire and staying clear of the walls. Destroy robots for points or head straight for an exit. Linger too long and Evil Otto joins the chase. Each exit leads to a new maze.

The game uses Mad Pascal and inline 6502 assembly. It combines an ANTIC Mode E playfield, hardware Player/Missile Graphics, software-rendered robots, and POKEY sound.

| Title screen | Gameplay |
| :---: | :---: |
| ![Berzerk title screen with level 1 selected](docs/screenshots/title.png) | ![Green player facing six yellow robots in a blue maze](docs/screenshots/gameplay.png) |

## Controls

Map a controller or keyboard to the first Atari joystick port in Altirra.

| When | Atari control | Action |
| --- | --- | --- |
| Title screen | OPTION | Cycle through starting levels 1 to 14 |
| Title screen | START or joystick trigger | Begin the game |
| In a maze | Joystick | Move in eight directions |
| In a maze | Hold the trigger and tilt the joystick | Stand still and fire in the chosen direction |

Release the trigger to move again. Pressing it with the stick centered does not fire.

## Development environment

The build runs on Windows. Visual Studio Code is optional. Its included tasks use Windows PowerShell.

1. Install **Mad Pascal** and **MADS**. The build expects `mp.exe`, `mads.exe`, and the `base\` directory under the same toolchain folder. Make sure Mad Pascal can find the `atari`, `joystick`, `b_pmg`, and `b_system` units.
2. Install **Altirra** for running and debugging the Atari executable.
3. Edit the two machine-specific paths at the top of [zbuild.bat](zbuild.bat). For example, a local installation might use the following paths.

```bat
set "MP_DIR=C:\Atari\mp"
set "ALTIRRA=C:\Atari\Altirra\Altirra64.exe"
```

## Build and run

Open PowerShell in the repository root. For a first build, run the debug profile.

```powershell
.\zbuild.bat .\src\berzerk.pas debug
```

The script creates `bin\`, compiles the game to 6502 assembly, and uses MADS to produce `bin\berzerk.xex`. It then launches Altirra with the debugger and loads the symbol file.

For a release build, run the following command. Altirra starts the game without opening the debugger.

```powershell
.\zbuild.bat .\src\berzerk.pas release
```

Both profiles target Atari 8-bit (`-target:a8`) with a code origin of `$1000`. Debug defines `DEBUG`, enables compiler diagnostics, and generates a listing (`.lst`) and symbols (`.lab`). Release defines `RELEASE`. Both overwrite the same executable. To play again without rebuilding, open `bin\berzerk.xex` in Altirra.

### Visual Studio Code

Open the repository root as a folder. If you skipped the command-line build, create the `bin` folder first so the tasks can write their logs.

| Build | Command | Log |
| --- | --- | --- |
| Debug | Press **Ctrl+Shift+B** to run **Mad Pascal: Debug / Run** | `bin/build-debug.log` |
| Release | Choose **Terminal > Run Task > Mad Pascal: Release Build** | `bin/build-release.log` |

## Project layout

| Path | Contents |
| --- | --- |
| [src/berzerk.pas](src/berzerk.pas) | Entry point, game states, round setup, and main loop |
| [src/](src/) | Gameplay, graphics, audio, and scoring units (`bz_*.pas`), shared definitions, and sprite data (`.inc`) |
| [src/title.rc](src/title.rc) | Resource definitions for the title bitmap and font |
| [assets/](assets/) | Binary title graphics and Atari fonts required by the build |
| [docs/znotes.txt](docs/znotes.txt) | Development notes and code examples |
| [.vscode/](.vscode/) | Editor settings and build tasks |
| [zbuild.bat](zbuild.bat) | Windows build and launch script |
| `bin/` | Generated executable, assembly, diagnostics, and logs. Git ignores this directory. |
