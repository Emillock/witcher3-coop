@echo off
rem Hosts a Witcher 3 co-op game: starts the Witcher Online server and a friends-only Steam lobby.
setlocal
cd /d "%~dp0"
where java >nul 2>&1 || (
  echo Hosting needs Java 21 or newer: https://adoptium.net
  echo Install it, then run this again. Friends who only join don't need Java.
  pause
  exit /b 1
)
set "NAME="
if exist name.txt set /p NAME=<name.txt
call :checkname || set "NAME="
:askname
if defined NAME (set /p "NAME=Your name in the game [%NAME%]: ") else (set /p "NAME=Your name in the game: ")
call :checkname && goto named
echo Use 2 to 16 letters, digits or _. Everyone needs a name of their own, so "Player" will not do.
set "NAME="
goto askname
:named
>name.txt echo %NAME%
echo.
echo Keep this window open while you play. Start The Witcher 3 from Steam and load a save.
echo Friends join with "Join co-op.cmd" (you must be Steam friends). Close this window to end the session.
echo.
w3relay.exe host --server-jar "%~dp0server\WitcherServer.jar" --game-dir "%~dp0..\.." --name "%NAME%"
pause
exit /b

rem The name is checked before anything expands it. "Player" was the default here: friends who both kept it were one
rem player to the server.
:checkname
(set NAME) 2>nul | findstr /r /i /x "NAME=[A-Z0-9_][A-Z0-9_][A-Z0-9_]*" >nul || exit /b 1
if not "%NAME:~16%"=="" exit /b 1
if /i "%NAME%"=="Player" exit /b 1
exit /b 0
