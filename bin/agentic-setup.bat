@ECHO OFF
setlocal

:::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
::
:: agentic-setup.bat
::
:: Copyright by toolarium-agentic-engineering, all rights reserved.
::
:: This file is part of the toolarium-agentic-engineering.
::
:::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::


:: Windows entry point: runs agentic-setup.sh (same folder) with Git Bash and
:: passes all parameters. Git Bash is searched in the cb git package, then in
:: the Git for Windows installation (not the WSL bash). Without Git Bash, or
:: with AGENTIC_SETUP_POWERSHELL=true, agentic-setup.ps1 is used instead.
if not defined CB_LINEHEADER set "CB_LINEHEADER=.: "

set AGENTIC_BASH=
if [%AGENTIC_SETUP_POWERSHELL%] equ [true] goto RUN_POWERSHELL
if defined CB_HOME if exist "%CB_HOME%\current\git\bin\bash.exe" set "AGENTIC_BASH=%CB_HOME%\current\git\bin\bash.exe"
if not defined AGENTIC_BASH if exist "%ProgramFiles%\Git\bin\bash.exe" set "AGENTIC_BASH=%ProgramFiles%\Git\bin\bash.exe"
if not defined AGENTIC_BASH if defined ProgramFiles(x86) if exist "%ProgramFiles(x86)%\Git\bin\bash.exe" set "AGENTIC_BASH=%ProgramFiles(x86)%\Git\bin\bash.exe"
if not defined AGENTIC_BASH if defined LOCALAPPDATA if exist "%LOCALAPPDATA%\Programs\Git\bin\bash.exe" set "AGENTIC_BASH=%LOCALAPPDATA%\Programs\Git\bin\bash.exe"
if not defined AGENTIC_BASH for /f "delims=" %%i in ('where git.exe 2^>nul') do if not defined AGENTIC_BASH if exist "%%~dpi..\bin\bash.exe" set "AGENTIC_BASH=%%~dpi..\bin\bash.exe"
if not defined AGENTIC_BASH goto RUN_POWERSHELL

"%AGENTIC_BASH%" "%~dp0agentic-setup.sh" %*
exit /b %ERRORLEVEL%

:RUN_POWERSHELL
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0agentic-setup.ps1" %*
exit /b %ERRORLEVEL%


:::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
:: EOF
:::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
