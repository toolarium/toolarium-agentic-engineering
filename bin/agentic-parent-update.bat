@ECHO OFF
setlocal

:::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
::
:: agentic-parent-update.bat
::
:: Copyright by toolarium-agentic-engineering, all rights reserved.
::
:: This file is part of the toolarium-agentic-engineering.
::
:::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::


:: Windows entry point: runs agentic-parent-update.sh (same folder) with Git
:: Bash and passes all parameters. Git Bash is searched in the cb git package,
:: then in the Git for Windows installation (not the WSL bash). Git Bash comes
:: with git, which the update needs anyway; without it nothing is updated.
:: Never fails the caller (exit code 0).
if not defined CB_LINEHEADER set "CB_LINEHEADER=.: "

set AGENTIC_BASH=
if defined CB_HOME if exist "%CB_HOME%\current\git\bin\bash.exe" set "AGENTIC_BASH=%CB_HOME%\current\git\bin\bash.exe"
if not defined AGENTIC_BASH if exist "%ProgramFiles%\Git\bin\bash.exe" set "AGENTIC_BASH=%ProgramFiles%\Git\bin\bash.exe"
if not defined AGENTIC_BASH if defined ProgramFiles(x86) if exist "%ProgramFiles(x86)%\Git\bin\bash.exe" set "AGENTIC_BASH=%ProgramFiles(x86)%\Git\bin\bash.exe"
if not defined AGENTIC_BASH if defined LOCALAPPDATA if exist "%LOCALAPPDATA%\Programs\Git\bin\bash.exe" set "AGENTIC_BASH=%LOCALAPPDATA%\Programs\Git\bin\bash.exe"
if not defined AGENTIC_BASH for /f "delims=" %%i in ('where git.exe 2^>nul') do if not defined AGENTIC_BASH if exist "%%~dpi..\bin\bash.exe" set "AGENTIC_BASH=%%~dpi..\bin\bash.exe"
if not defined AGENTIC_BASH (
	echo %CB_LINEHEADER%No Git Bash found, the general config is not updated.
	exit /b 0
)

"%AGENTIC_BASH%" "%~dp0agentic-parent-update.sh" %*
exit /b 0


:::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
:: EOF
:::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
