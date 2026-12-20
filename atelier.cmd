@echo off
rem CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
rem atelier : lance l'atelier Lexis+ (src\atelier) avec wdlexisrt ; argument : dossier d'un projet
call "%~dp0wdlexisrt.cmd" "%~dp0src\atelier\principal.prg" %*
