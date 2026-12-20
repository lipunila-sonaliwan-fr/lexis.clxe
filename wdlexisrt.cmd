@echo off
rem CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
rem wdlexisrt : lance le runtime Lexis+ de l'hote (bin\windows-<architecture>\wdlexisrt.exe)
set A=x64
if /i "%PROCESSOR_ARCHITECTURE%"=="ARM64" set A=arm64
if "%WDGUI_PATH%"=="" set WDGUI_PATH=%~dp0.
"%~dp0bin\windows-%A%\wdlexisrt.exe" %*
