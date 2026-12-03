@echo off
setlocal
title BauBook - compila e installa sul device

rem Compila l'APK di release e lo installa sul dispositivo Android collegato
rem mantenendo i dati esistenti (adb install -r).
rem Uso:  build_and_install.bat            -> primo device Android trovato
rem       build_and_install.bat <seriale>  -> device specifico (vedi "adb devices")
rem
rem Passi: 1) chiude i dev server Flutter attivi (flutter run) che rompono la build
rem        2) compila l'APK
rem        3) verifica che l'APK contenga assets/flutter_assets (senza, l'app
rem           resta senza icone) e, se manca o la build fallisce, pulisce a fondo
rem           e riprova una volta
rem        4) installa e avvia l'app

cd /d "%~dp0"

rem --- Percorsi (modificabili da ambiente: FLUTTER_CMD / ADB_CMD) ---
set "FLUTTER_CMD=%FLUTTER_CMD%"
if not defined FLUTTER_CMD (
  if exist "C:\D\flutter\bin\flutter.bat" (set FLUTTER_CMD="C:\D\flutter\bin\flutter.bat") else (set FLUTTER_CMD=flutter)
)

set "ADB_CMD=%ADB_CMD%"
if not defined ADB_CMD (
  if exist "C:\D\android-sdk\platform-tools\adb.exe" (set ADB_CMD="C:\D\android-sdk\platform-tools\adb.exe") else (set ADB_CMD=adb)
)

set "APK=%~dp0build\app\outputs\flutter-apk\app-release.apk"
set "HEALED="

echo.
echo === 1/4 Chiusura dei dev server Flutter attivi ===
rem Una build lanciata mentre un "flutter run" e' attivo esce senza assets
rem (icone e allegati vuoti): chiudo quei processi dart.exe prima di compilare.
powershell -NoProfile -Command "Get-CimInstance Win32_Process | Where-Object { $_.Name -eq 'dart.exe' -and $_.CommandLine -match 'flutter_tools' -and $_.CommandLine -match ' run ' } | ForEach-Object { Write-Host ('  chiuso dev server PID ' + $_.ProcessId); Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }"
ping -n 3 127.0.0.1 >nul

:build
echo.
echo === 2/4 Compilazione APK di release ===
rem --no-tree-shake-icons: con Flutter 3.50.1 la tree-shaking delle icone puo'
rem produrre un APK senza assets/flutter_assets.
if exist "%APK%" del /q "%APK%"
call %FLUTTER_CMD% build apk --release --no-tree-shake-icons
if errorlevel 1 goto heal
call :checkassets
if not errorlevel 1 goto device
echo.
echo *** L'APK e' uscito senza assets/flutter_assets (icone e allegati vuoti). ***

:heal
if defined HEALED goto failed
set HEALED=1
echo.
echo === Pulizia profonda e nuovo tentativo ===
call %FLUTTER_CMD% clean
if exist "build\android_file_picker" rmdir /s /q "build\android_file_picker"
if exist "build\app" rmdir /s /q "build\app"
call %FLUTTER_CMD% pub get
goto build

:device
if not exist "%APK%" goto failed

echo.
echo === 3/4 Ricerca del dispositivo ===
%ADB_CMD% devices

set "DEVICE=%~1"
if not "%DEVICE%"=="" goto install
for /f "skip=1 tokens=1,2" %%a in ('%ADB_CMD% devices') do if "%%b"=="device" if not defined DEVICE set "DEVICE=%%a"
if "%DEVICE%"=="" goto nodevice

:install
rem -r = aggiornamento in place: NON si disinstalla e i dati dell'app restano.
rem (mai usare "flutter install": disinstalla e cancella cani, foto e allegati)
%ADB_CMD% -s %DEVICE% shell pm list packages | findstr /i "it.baubook.app" >nul
if not errorlevel 1 echo L'app e' gia' installata: aggiornamento in place, i dati restano.
echo.
echo === 4/4 Installazione su %DEVICE% (i dati esistenti vengono mantenuti) ===
%ADB_CMD% -s %DEVICE% install -r "%APK%"
if errorlevel 1 goto error

echo.
echo Avvio dell'app...
%ADB_CMD% -s %DEVICE% shell monkey -p it.baubook.app -c android.intent.category.LAUNCHER 1 >nul 2>&1

echo.
echo Fatto: BauBook aggiornata sul dispositivo %DEVICE%.
goto end

rem --- subroutine: 0 se l'APK contiene assets/flutter_assets, 1 se no ---
:checkassets
if not exist "%APK%" exit /b 1
powershell -NoProfile -Command "Add-Type -AssemblyName System.IO.Compression.FileSystem; $z=[System.IO.Compression.ZipFile]::OpenRead('%APK%'); $n=@($z.Entries | Where-Object { $_.FullName -like 'assets/flutter_assets/*' }).Count; $z.Dispose(); if ($n -lt 1) { exit 1 }"
if errorlevel 1 exit /b 1
exit /b 0

:failed
echo.
echo *** Compilazione non riuscita anche dopo la pulizia: vedi l'errore sopra. ***
echo     NON installo nulla.
goto error

:nodevice
echo.
echo Nessun dispositivo Android collegato (o non autorizzato).
echo Collega il telefono, abilita il debug USB e riprova.
goto error

:error
echo.
echo *** Operazione non riuscita: leggi il messaggio sopra. ***
echo.
pause
exit /b 1

:end
echo.
pause
exit /b 0
