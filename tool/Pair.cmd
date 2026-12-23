@echo off
setlocal EnableExtensions DisableDelayedExpansion
set "NoDefaultCurrentDirectoryInExePath=1"
set "PYLAUNCHER_ALLOW_INSTALL="
set "PYLAUNCHER_ALWAYS_INSTALL="
if not exist "%~dp0live_pair.py" goto missing
if not exist "%~dp0web\index.html" goto missing
if not exist "%~dp0web\main.dart.js" goto missing
echo See Live.html for instructions. Find your IPv4 address in Wi-Fi settings.
py.exe -3 -I -B -S -c "import sys; sys.exit(sys.version_info < (3, 9))" >nul 2>&1
if not errorlevel 1 goto launcher
python.exe -I -B -S -c "import sys; sys.exit(sys.version_info < (3, 9))" >nul 2>&1
if errorlevel 1 goto unavailable
python.exe -I -B -S "%~dp0live_pair.py"
goto finished

:launcher
py.exe -3 -I -B -S "%~dp0live_pair.py"

:finished
if not errorlevel 1 exit /b 0
echo Open Live.html for help.
goto failed

:missing
echo Extract the complete Ghareeb-Local.zip folder, then open Pair.cmd inside it.
goto failed

:unavailable
echo Python 3.9 or later is required. Open Live.html for help.
echo With Python available, run py -3 live_pair.py from this folder.

:failed
pause
exit /b 1
