@echo off
rem CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
rem clxe : lance le compilateur de l'hote (bin\windows-<architecture>\clxe.exe)
set A=x64
if /i "%PROCESSOR_ARCHITECTURE%"=="ARM64" set A=arm64
"%~dp0bin\windows-%A%\clxe.exe" %*
