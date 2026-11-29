@echo off
cd /d "%~dp0"

where nasm >nul 2>nul
if errorlevel 1 (
    echo ERROR: NASM is not installed or not in PATH.
    pause
    exit /b 1
)

nasm -f bin -I src/ src/mario.asm -o MARIO.COM -l build.lst

if errorlevel 1 (
    echo BUILD FAILED
    pause
    exit /b 1
)
;this is actually code
echo BUILD SUCCESSFUL: MARIO.COM
pause
