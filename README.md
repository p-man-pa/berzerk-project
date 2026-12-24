# Berzerk for Atari 8-bit

## Table of contents

- [Controls](#controls)
- [Game features](#game-features)
- [Development environment](#development-environment)
- [Build and run](#build-and-run)
  - [Visual Studio Code](#visual-studio-code)
- [Project layout](#project-layout)
- [License](#license)
- [Credits](#credits)
- [About the Author](#about-the-author)

Find a way out of each maze while dodging robot fire and staying clear of the walls. Destroy robots for points or head straight for an exit. Linger too long and Evil Otto joins the chase. Each exit leads to a new maze.

The game targets Atari XL/XE machines with at least 64 KB RAM, with NTSC as the primary timing target. It uses Mad Pascal and inline 6502 assembly, an ANTIC Mode E playfield, an ANTIC Mode 4 HUD, hardware player/missile graphics, software-rendered robots, and POKEY sound and digitized speech.

| Title screen | Gameplay |
| :---: | :---: |
| ![Berzerk title screen with level 1 selected](docs/screenshots/title.png) | ![Green player facing six yellow robots in a blue maze](docs/screenshots/gameplay.png) |

## Controls

[Back to table of contents](#table-of-contents)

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

[Back to table of contents](#table-of-contents)

- Choose one of 14 starting levels. Clearing and escaping the first maze can earn a one-time starting-level bonus.
- Begin with three lives. Crossing 5,000 and 10,000 points awards one extra life at each milestone, accompanied by five beeps.
- Record the ten best completed games in the session's high score table. Qualifying players enter three initials, and the table displays score and final level. Scores reset when the game restarts.
- The title screen alternates with a ten-second high score preview after 15 seconds without button activity. The score table also appears after game over.
- Digitized announcements accompany the title, Otto's arrival and player death. Speech takes priority over other POKEY effects. The death sequence waits for its announcement to finish.

## Development environment

[Back to table of contents](#table-of-contents)

The build runs on Windows. Visual Studio Code is optional. Its included tasks use Windows PowerShell.

1. Install **Mad Pascal 1.7.8** and **MADS**. The build expects `mp.exe`, `mads.exe`, and the `base\` directory under the same toolchain folder. Make sure Mad Pascal can find the `atari`, `joystick`, `b_pmg`, and `b_system` units.
2. Install **Altirra** for running and debugging the Atari executable.
3. Copy [.vscode/local.example.bat](.vscode/local.example.bat) to `.vscode/local.bat` and edit the two tool paths to match your installation. The local file is ignored by Git. The build script uses the `blibs` directory under `MP_DIR` as the additional Pascal unit search path. For example:

```bat
set "MP_DIR=C:\Atari\mp"
set "ALTIRRA=C:\Atari\Altirra\Altirra64.exe"
```

## Build and run

[Back to table of contents](#table-of-contents)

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

[Back to table of contents](#table-of-contents)

Open the repository root as a folder. Create the root `bin` folder if needed so the tasks can write their logs. The executable and build logs are generated under `bin/`.

| Build | Command | Log |
| --- | --- | --- |
| Debug | Press **Ctrl+Shift+B** and choose **Mad Pascal: Debug / Run** | `bin/build-debug.log` |
| Release | Choose **Terminal > Run Task > Mad Pascal: Release / Run** | `bin/build-release.log` |

## Project layout

[Back to table of contents](#table-of-contents)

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

## License

[Back to table of contents](#table-of-contents)

This is an unofficial fan remake of Berzerk for Atari 8-bit computers.
The project is unaffiliated with Atari, which acquired Berzerk in 2023.
Original source code by Paul Manili is licensed under the [MIT License](LICENSE.md).
Third-party code, assets, and branding remain subject to their respective rights and terms.

## Credits

[Back to table of contents](#table-of-contents)

- Thanks to Boštjan Gorišek (Gury) for Mad Studio, which I used extensively throughout development. [Mad Studio](https://gury.atari8.info/pc_tools.php)
- Thanks to Tomasz Biela (TeBe) for the compiler and assembler used to build the game. [Mad Pascal](https://tebe6502.github.io/mad-pascal-en-mkdocs/) · [Mad Assembler (MADS)](https://github.com/tebe6502/Mad-Assembler)
- Thanks to Wojciech Bociański (bocianu) for the Mad Pascal blibs library used by the game. [blibs license notice](THIRD_PARTY_NOTICES.md#mad-pascal-blibs)
- Thanks to Avery Lee (phaeron) for Altirra, which I used extensively to test and debug the game. [Altirra](https://www.virtualdub.org/altirra.html)
- Thanks to Steve Boswell (ChoccyHobNob) for the EightBit Atari font collection. The title-screen font was converted from EightBit Atari-Square2 and is distributed under the SIL Open Font License 1.1. [EightBit Atari Fonts](https://github.com/ChoccyHobNob/EightBit-Atari-Fonts) · [Title font license](assets/fonts/AtariSquare2-OFL.txt)
- I used the Robotron 2084 Guidebook as a reference for the arcade maze generator. [Maze generator reference](https://web.archive.org/web/20200129074858/http://www.robotron2084guidebook.com/home/games/berzerk/mazegenerator/code/)

## **About the Author**

[Back to table of contents](#table-of-contents)

I'm Paul Manili, a longtime Atari enthusiast who began programming on Atari 8-bit computers in the 1980s. That early passion led me to earn a Bachelor of Science in Computer Science and pursue a career in software development.

I spent several years developing software in Assembly and C before transitioning into web development and working with Microsoft's evolving development technologies. My career eventually shifted into technology leadership, serving as a CTO and later as VP of Engineering before retiring from the software industry at age 50.

These days, I'm enjoying a slower pace of life and revisiting my Atari programming roots, rediscovering the excitement of developing software on the computers that started it all.

I originally developed this Berzerk remake many years ago using C and Game Editor. I decided to revisit the project and port it to the Atari 8-bit using Mad Pascal as an opportunity to learn the language and further explore the capabilities of Atari hardware.

Throughout development, I used AI as a programming assistant to help with code conversion, debugging, and optimization. I remained actively involved in writing, reviewing, modifying, testing, and refining the code, using AI as both a development resource and a learning tool.

For me, this project is about more than recreating a classic arcade game. It's about reconnecting with the passion for programming that started my career more than four decades ago and, most importantly, having fun doing it again.
