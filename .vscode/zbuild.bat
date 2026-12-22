@echo off
@setlocal

if not exist "%~dp0local.bat" (
    echo Missing .vscode/local.bat. Copy local.example.bat to local.bat and set tool paths.
    exit /b 1
)
call "%~dp0local.bat"

set "PROJECT_DIR=%~dp0..\"
set "SRC_ORG=1000"
set "SRC_FILE=%~f1"
set "SRC_DIR=%~dp1"
set "SRC_NAME=%~n1"
set "BIN_DIR=%PROJECT_DIR%bin"
set "PROFILE=%~2"

if not exist "%BIN_DIR%" mkdir "%BIN_DIR%"

rem --- REMOVE OLD GENERATED FILES ---
del /q "%BIN_DIR%\%SRC_NAME%.a65" 2>nul
del /q "%BIN_DIR%\%SRC_NAME%.xex" 2>nul
del /q "%BIN_DIR%\%SRC_NAME%.lst" 2>nul
del /q "%BIN_DIR%\%SRC_NAME%.lab" 2>nul
del /q "%BIN_DIR%\%SRC_NAME%.txt" 2>nul
del /q "%BIN_DIR%\%SRC_NAME%.log" 2>nul
del /q "%BIN_DIR%\%SRC_NAME%-diag.log" 2>nul
del /q "%BIN_DIR%\%SRC_NAME%-opt.log" 2>nul

rem --- SET SOURCE DIRECTORY ---
pushd "%SRC_DIR%"

rem --- BUILD PROFILE ---
echo.
echo ============================================================
if "%PROFILE%"=="release" (
    echo BUILDING RELEASE PROFILE
) else (
    echo BUILDING DEBUG PROFILE
)
echo ============================================================

rem --- MAD PASCAL COMPILER ---
echo.
echo ------------------------------------------------------------
echo MAD PASCAL COMPILER
echo ------------------------------------------------------------
echo.

if "%PROFILE%"=="release" (
    "%MP_DIR%\mp.exe" "%SRC_FILE%" ^
        -ipath:"%MP_DIR%\blibs" ^
        -target:a8 ^
        -code:%SRC_ORG% ^
        -cpu:6502 ^
        -define:atari800 ^
        -define:RELEASE
) else (
    "%MP_DIR%\mp.exe" "%SRC_FILE%" ^
        -ipath:"%MP_DIR%\blibs" ^
        -target:a8 ^
        -code:%SRC_ORG% ^
        -cpu:6502 ^
        -define:atari800 ^
        -define:DEBUG ^
        -diag
)

if errorlevel 1 goto error
if not exist "%SRC_NAME%.a65" goto error

rem --- MADS ASSEMBLER ---
echo.
echo ------------------------------------------------------------
echo MADS ASSEMBLER
echo ------------------------------------------------------------
echo.

if "%PROFILE%"=="release" (
    "%MP_DIR%\mads.exe" "%SRC_NAME%.a65" ^
        -x ^
        -i:"%MP_DIR%\base" ^
        -o:"%BIN_DIR%\%SRC_NAME%.xex"
) else (
    "%MP_DIR%\mads.exe" "%SRC_NAME%.a65" ^
        -x ^
        -t ^
        -l ^
        -i:"%MP_DIR%\base" ^
        -o:"%BIN_DIR%\%SRC_NAME%.xex"
)

if errorlevel 1 goto error
if not exist "%BIN_DIR%\%SRC_NAME%.xex" goto error

rem --- MOVE GENERATED FILES INTO BIN ---
move /y "%SRC_NAME%.a65" "%BIN_DIR%\" >nul 2>nul
move /y "%SRC_NAME%.lst" "%BIN_DIR%\" >nul 2>nul
move /y "%SRC_NAME%.lab" "%BIN_DIR%\" >nul 2>nul
move /y "%SRC_NAME%.txt" "%BIN_DIR%\" >nul 2>nul
move /y "%SRC_NAME%.log" "%BIN_DIR%\" >nul 2>nul
move /y "%SRC_NAME%-diag.log" "%BIN_DIR%\" >nul 2>nul
move /y "%SRC_NAME%-opt.log" "%BIN_DIR%\" >nul 2>nul


popd

rem --- BUILD SUCCESSFUL ---
echo.
echo ============================================================
echo BUILD SUCCESSFUL - LAUNCHING ALTIRRA
echo ============================================================
echo.

rem --- LAUNCH ALTIRRA ---
if "%PROFILE%"=="release" (
    start "" "%ALTIRRA%" /singleinstance /run "%BIN_DIR%\%SRC_NAME%.xex"
) else (
    start "" "%ALTIRRA%" /singleinstance /debug /debugcmd:".loadsym %BIN_DIR%\%SRC_NAME%.lab" /run "%BIN_DIR%\%SRC_NAME%.xex"
)

endlocal
exit /b 0

:error
echo.
echo ============================================================
echo BUILD FAILED
echo ============================================================
echo.

popd
endlocal
exit /b 1
