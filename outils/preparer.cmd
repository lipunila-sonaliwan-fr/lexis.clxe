@echo off
rem CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
rem clxe : copie Zig et les bibliotheques de wdlexis+ (winOS, linOS, macOS, ttf, ttf.7z) dans le dossier de clxe.
rem   outils\preparer.cmd C:\chemin\vers\wdlexis+
if "%~1"=="" (echo usage : outils\preparer.cmd C:\chemin\vers\wdlexis+ & exit /b 2)
set W=%~1
set D=%~dp0..
for %%x in (zig winOS linOS macOS ttf) do (
  if exist "%W%\%%x" (
    xcopy /e /i /q /y "%W%\%%x" "%D%\%%x" >nul && echo %%x copie
  ) else (
    echo absent de wdlexis+ : %%x
  )
)
if exist "%W%\ttf.7z" (copy /y "%W%\ttf.7z" "%D%\ttf.7z" >nul && echo ttf.7z copie)
