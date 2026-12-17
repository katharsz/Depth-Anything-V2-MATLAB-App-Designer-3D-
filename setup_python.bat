@echo off
REM =====================================================================
REM  DepthApp - portable Python bootstrap (multi-version)
REM
REM  Finds or downloads a 64-bit Python runtime, writes the matching
REM  python_path*.txt, and installs the pinned dependencies into the
REM  version-specific deps folder.
REM
REM  Usage:
REM    setup_python.bat              auto-pick Python from the local MATLAB version
REM    setup_python.bat 3.10         use Python 3.10
REM    setup_python.bat 3.10 check   prepare only, do not install deps
REM    setup_python.bat check        auto-pick and check only
REM
REM  Supported targets: 3.8, 3.9, 3.10, 3.11, 3.12
REM =====================================================================
setlocal EnableExtensions EnableDelayedExpansion
cd /d "%~dp0"
set "APP_DIR=%CD%"
set "PY_TARGET="
set "CHECK_ONLY=0"
set "PY="
set "PY_SOURCE="
set "MATLAB_RELEASE="

if /I "%~1"=="check" set "CHECK_ONLY=1"
if /I "%~1"=="3.8" set "PY_TARGET=3.8"
if /I "%~1"=="3.9" set "PY_TARGET=3.9"
if /I "%~1"=="3.10" set "PY_TARGET=3.10"
if /I "%~1"=="3.11" set "PY_TARGET=3.11"
if /I "%~1"=="3.12" set "PY_TARGET=3.12"
if /I "%~1"=="auto" set "PY_TARGET="
if /I "%~2"=="check" set "CHECK_ONLY=1"
if not "%~1"=="" if /I not "%~1"=="check" if /I not "%~1"=="auto" if /I not "%~1"=="3.8" if /I not "%~1"=="3.9" if /I not "%~1"=="3.10" if /I not "%~1"=="3.11" if /I not "%~1"=="3.12" (
    echo [ERROR] Unsupported target "%~1".
    echo Usage: setup_python.bat [3.8^|3.9^|3.10^|3.11^|3.12^|auto^|check] [check]
    exit /b 1
)

if not defined PY_TARGET (
    for /f "usebackq tokens=1,2,3 delims=|" %%A in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%APP_DIR%\depthapp_pick_python.ps1"`) do (
        set "PY_TARGET=%%A"
        set "MATLAB_RELEASE=%%B"
    )
    if not defined PY_TARGET set "PY_TARGET=3.8"
    if defined MATLAB_RELEASE (
        echo MATLAB !MATLAB_RELEASE! detected; selected Python !PY_TARGET!.
    ) else (
        echo [WARN] MATLAB was not found; falling back to Python 3.8.
        echo        Pass an explicit version, for example: setup_python.bat 3.10
    )
)

set "PY_DIGITS=%PY_TARGET:.=%"
if "%PY_TARGET%"=="3.8" (
    set "DEPS_DIR=%APP_DIR%\deps"
    set "PATH_FILE=%APP_DIR%\python_path.txt"
    set "REQ_FILE=%APP_DIR%\requirements.txt"
    set "GET_PIP_URL=https://bootstrap.pypa.io/pip/3.8/get-pip.py"
) else (
    set "DEPS_DIR=%APP_DIR%\deps%PY_DIGITS%"
    set "PATH_FILE=%APP_DIR%\python_path_%PY_DIGITS%.txt"
    set "REQ_FILE=%APP_DIR%\requirements-py39plus.txt"
    if "%PY_TARGET%"=="3.9" (
        set "GET_PIP_URL=https://bootstrap.pypa.io/pip/3.9/get-pip.py"
    ) else (
        set "GET_PIP_URL=https://bootstrap.pypa.io/get-pip.py"
    )
)

REM PowerShell finder handles DEPTH_PYTHON and version-specific env
REM variables, skips WindowsApps aliases, accepts only 64-bit Python
REM matching the requested major.minor, and downloads a portable runtime
REM if no matching interpreter exists.
if not defined PY (
    for /f "usebackq tokens=1,2 delims=|" %%A in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%APP_DIR%\find_python.ps1" -Version %PY_TARGET%`) do (
        set "PY=%%A"
        set "PY_SOURCE=%%B"
    )
)

if not defined PY goto :no_python
if not exist "!PY!" goto :bad_python

"!PY!" -c "import sys, struct; print('.'.join(map(str, sys.version_info[:2])) + ' ' + str(struct.calcsize('P') * 8))" > "%TEMP%\depthapp_pyver.txt" 2>nul
if errorlevel 1 goto :bad_python
set /p PY_VER=<"%TEMP%\depthapp_pyver.txt"
if not "%PY_VER%"=="%PY_TARGET% 64" goto :bad_python

for %%I in ("!PY!") do set "PY_DIR=%%~dpI"
set "PY_DIR=!PY_DIR:~0,-1!"
> "!PATH_FILE!" echo !PY!
set "DEPTH_PYTHON=!PY!"
set "DEPTH_PYTHONPATH=!DEPS_DIR!"
set "PIP_DISABLE_PIP_VERSION_CHECK=1"

echo.
echo Python : !PY!
echo Version: %PY_VER% (target %PY_TARGET%)
echo Source : !PY_SOURCE!
echo Deps   : !DEPS_DIR!
echo.

if "%CHECK_ONLY%"=="1" goto :done

if exist "!DEPS_DIR!\onnxruntime" (
    echo Dependencies already present, skipping pip.
    goto :done
)

REM The embeddable distribution does not ship pip; bootstrap it on demand.
if not exist "!PY_DIR!\Lib\site-packages\pip" (
    echo Installing pip into the portable runtime ...
    powershell -NoProfile -ExecutionPolicy Bypass -Command "[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 -bor [Net.SecurityProtocolType]::Tls11; try { Invoke-WebRequest -UseBasicParsing -Uri '%GET_PIP_URL%' -OutFile '%TEMP%\depthapp_get_pip.py'; exit 0 } catch { exit 1 }"
    if errorlevel 1 goto :no_pip
    "!PY!" "%TEMP%\depthapp_get_pip.py" --no-warn-script-location
    if errorlevel 1 goto :no_pip
)

echo Installing onnxruntime / numpy / Pillow into !DEPS_DIR! ...
"!PY!" -m pip install --disable-pip-version-check --only-binary=:all: --no-warn-script-location --target "!DEPS_DIR!" -r "!REQ_FILE!"
if errorlevel 1 (
    echo.
    echo [ERROR] pip install failed.
    echo Check the network, then run this file again, or install manually:
    echo   "!PY!" -m pip install --target "!DEPS_DIR!" -r "!REQ_FILE!"
    exit /b 1
)

:done
echo.
echo OK. Python path saved in:
echo   !PATH_FILE!
echo.
echo Next: run start_depthapp.bat (or open DepthAppFinal.m in MATLAB)
exit /b 0

:no_python
echo.
echo [ERROR] No usable 64-bit Python %PY_TARGET% found.
echo.
echo The Microsoft Store "python.exe" alias is not a real interpreter.
echo Install 64-bit Python %PY_TARGET% from
echo   https://www.python.org/downloads/
echo and tick "Add python.exe to PATH", then run setup_python.bat %PY_TARGET% again.
echo.
echo Or set a real interpreter explicitly:
echo   set DEPTH_PYTHON_%PY_DIGITS%=C:\path\to\python.exe
echo   setup_python.bat %PY_TARGET%
echo.
echo Or check the internet/PowerShell and run this file again so it can
echo download a portable Python into:
echo   !APP_DIR!\runtime%PY_DIGITS%
exit /b 1

:no_pip
echo.
echo [ERROR] pip bootstrap failed.
echo Check the network, then run this file again.
exit /b 1

:bad_python
echo.
echo [ERROR] The candidate is not a working 64-bit Python %PY_TARGET%:
echo   !PY!
echo.
echo Remove the matching python_path*.txt or point DEPTH_PYTHON_%PY_DIGITS% to a valid python.exe.
exit /b 1
