@echo off
REM =====================================================================
REM  DepthApp - launch on another computer (multi-version Python)
REM
REM  The app detects the bundled Python 3.8.10 / 3.10.11 runtimes and any
REM  compatible Python already installed on this PC.  Use setup_python.bat
REM  <version> to prepare additional versions (3.9 / 3.11 / 3.12).
REM =====================================================================
setlocal EnableExtensions EnableDelayedExpansion
cd /d "%~dp0"
set "APP_DIR=%CD%"

if not exist "%APP_DIR%\DepthAppFinal.m" (
    echo [ERROR] DepthAppFinal.m not found in:
    echo   %APP_DIR%
    pause
    exit /b 1
)

set "PYTHONUTF8=1"

if defined MATLAB_EXE if not exist "%MATLAB_EXE%" set "MATLAB_EXE="
if not defined MATLAB_EXE (
    where matlab >nul 2>nul
    if not errorlevel 1 (
        for /f "delims=" %%M in ('where matlab 2^>nul') do (
            if not defined MATLAB_EXE set "MATLAB_EXE=%%M"
        )
    )
)
if not defined MATLAB_EXE (
    for /d %%D in ("C:\Program Files\MATLAB\R20*" "D:\Program Files\MATLAB\R20*") do (
        if not defined MATLAB_EXE if exist "%%D\bin\matlab.exe" (
            set "MATLAB_EXE=%%D\bin\matlab.exe"
        )
    )
)
if not defined MATLAB_EXE (
    for /d %%D in ("%ProgramFiles%\MATLAB\R20*" "%ProgramFiles(x86)%\MATLAB\R20*" "%LOCALAPPDATA%\Programs\MATLAB\R20*") do (
        if not defined MATLAB_EXE if exist "%%D\bin\matlab.exe" (
            set "MATLAB_EXE=%%D\bin\matlab.exe"
        )
    )
)
if not defined MATLAB_EXE (
    for /d %%D in ("C:\MATLAB\R20*" "D:\MATLAB\R20*" "E:\MATLAB\R20*" "E:\Program Files\MATLAB\R20*") do (
        if not defined MATLAB_EXE if exist "%%D\bin\matlab.exe" (
            set "MATLAB_EXE=%%D\bin\matlab.exe"
        )
    )
)
if not defined MATLAB_EXE (
    echo [ERROR] MATLAB was not found.
    echo Add MATLAB\bin to PATH, or set MATLAB_EXE to the full path of matlab.exe:
    echo   set MATLAB_EXE=C:\Program Files\MATLAB\R2024b\bin\matlab.exe
    pause
    exit /b 1
)

REM Pick the Python version that matches the local MATLAB release:
REM   R2020b-R2022b -> 3.8, R2023a-R2024a -> 3.10, R2024b+ -> 3.12.
REM The app's "Python 推理" dropdown can still override this at runtime.
set "PY_SETUP_TARGET="
set "MATLAB_RELEASE="
for /f "usebackq tokens=1,2,3 delims=|" %%A in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%APP_DIR%\depthapp_pick_python.ps1" -MatlabExe "%MATLAB_EXE%"`) do (
    set "PY_SETUP_TARGET=%%A"
    set "MATLAB_RELEASE=%%B"
)
if not defined PY_SETUP_TARGET set "PY_SETUP_TARGET=3.8"
set "PY_DIGITS=!PY_SETUP_TARGET:.=!"
set "TARGET_PY="
set "TARGET_DEPS="
call :resolve_target
if not defined TARGET_PY (
    if /I "%~1"=="check" (
        echo [WARN] Python !PY_SETUP_TARGET! is not configured. Run setup_python.bat !PY_SETUP_TARGET! first.
    ) else (
        echo Python !PY_SETUP_TARGET! is not configured; running setup_python.bat !PY_SETUP_TARGET! ...
        call "%APP_DIR%\setup_python.bat" !PY_SETUP_TARGET!
        if errorlevel 1 (
            pause
            exit /b 1
        )
        call :resolve_target
    )
)
if defined TARGET_PY (
    set "DEPTH_PYTHON=!TARGET_PY!"
    if /I "!PY_SETUP_TARGET!"=="3.8" (
        set "DEPTH_PYTHONPATH=!TARGET_DEPS!"
    ) else (
        set "DEPTH_PYTHON_DEPS_!PY_DIGITS!=!TARGET_DEPS!"
        set "DEPTH_PYTHONPATH_!PY_DIGITS!=!TARGET_DEPS!"
    )
)

if /I "%~1"=="check" (
    echo APP_DIR=!APP_DIR!
    if defined MATLAB_RELEASE echo MATLAB_RELEASE=!MATLAB_RELEASE!
    echo PY_SETUP_TARGET=!PY_SETUP_TARGET!
    if defined TARGET_PY echo TARGET_PY=!TARGET_PY!
    if defined TARGET_DEPS echo TARGET_DEPS=!TARGET_DEPS!
    if exist "%APP_DIR%\runtime\python.exe" echo PYTHON38=%APP_DIR%\runtime\python.exe
    if exist "%APP_DIR%\runtime310\python.exe" echo PYTHON310=%APP_DIR%\runtime310\python.exe
    if exist "%APP_DIR%\python_path.txt" echo PYTHON_PATH_FILE=%APP_DIR%\python_path.txt
    if exist "%APP_DIR%\python_path_310.txt" echo PYTHON310_PATH_FILE=%APP_DIR%\python_path_310.txt
    echo MATLAB=!MATLAB_EXE!
    exit /b 0
)

echo Starting MATLAB ...
start "" "%MATLAB_EXE%" -nosplash -sd "%APP_DIR%" -r "addpath('%APP_DIR%');addpath(fullfile('%APP_DIR%','model'));rehash toolboxcache;DepthAppFinal"
exit /b 0

:resolve_target
set "TARGET_PY="
set "TARGET_DEPS="
if /I "!PY_SETUP_TARGET!"=="3.8" (
    if exist "%APP_DIR%\deps\onnxruntime" (
        if exist "%APP_DIR%\runtime\python.exe" (
            set "TARGET_PY=%APP_DIR%\runtime\python.exe"
            set "TARGET_DEPS=%APP_DIR%\deps"
        ) else if exist "%APP_DIR%\python_path.txt" (
            for /f "usebackq delims=" %%P in ("%APP_DIR%\python_path.txt") do (
                if exist "%%P" set "TARGET_PY=%%P"
            )
            set "TARGET_DEPS=%APP_DIR%\deps"
        )
    )
) else (
    if exist "%APP_DIR%\deps!PY_DIGITS!\onnxruntime" (
        if exist "%APP_DIR%\runtime!PY_DIGITS!\python.exe" (
            set "TARGET_PY=%APP_DIR%\runtime!PY_DIGITS!\python.exe"
            set "TARGET_DEPS=%APP_DIR%\deps!PY_DIGITS!"
        ) else if exist "%APP_DIR%\python_path_!PY_DIGITS!.txt" (
            for /f "usebackq delims=" %%P in ("%APP_DIR%\python_path_!PY_DIGITS!.txt") do (
                if exist "%%P" set "TARGET_PY=%%P"
            )
            set "TARGET_DEPS=%APP_DIR%\deps!PY_DIGITS!"
        )
    )
)
exit /b 0
