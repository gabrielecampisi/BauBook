#!/bin/bash
# BauBook - compila e installa sul device (versione macOS di build_and_install.bat)
#
# Compila l'APK di release e lo installa sul dispositivo Android collegato
# mantenendo i dati esistenti (adb install -r).
# Uso:  ./build_and_install.command            -> primo device Android trovato
#       ./build_and_install.command <seriale>  -> device specifico (vedi "adb devices")
# All'avvio chiede se ricompilare (1), installare (2) o entrambi (3, predefinito).
# Non interattivo: MODE=build|install|both  oppure  --build | --install | --both
#   es.  MODE=install ./build_and_install.command <seriale>
#
# Passi: 1) chiude i dev server Flutter attivi (flutter run) che rompono la build
#        2) compila l'APK
#        3) verifica che l'APK contenga assets/flutter_assets (senza, l'app
#           resta senza icone) e, se manca o la build fallisce, pulisce a fondo
#           e riprova una volta
#        4) installa e avvia l'app

cd "$(dirname "$0")" || exit 1

# --- Percorsi (modificabili da ambiente: FLUTTER_CMD / ADB_CMD) ---
FLUTTER_CMD="${FLUTTER_CMD:-flutter}"
if [ -z "$ADB_CMD" ]; then
  if command -v adb >/dev/null 2>&1; then
    ADB_CMD="adb"
  elif [ -n "$ANDROID_HOME" ] && [ -x "$ANDROID_HOME/platform-tools/adb" ]; then
    ADB_CMD="$ANDROID_HOME/platform-tools/adb"
  elif [ -x "$HOME/Library/Android/sdk/platform-tools/adb" ]; then
    ADB_CMD="$HOME/Library/Android/sdk/platform-tools/adb"
  else
    ADB_CMD="adb"
  fi
fi

# --- Bundle ID (Store e collaudo) ---
STORE_ID="it.baubook.app"
# Build di collaudo: bundle id separato dallo Store, così le due app convivono.
# Il rename modifica file tracciati: a fine script si torna sempre allo Store ID,
# anche in caso di errore, per non pubblicare per errore quello di collaudo.
TEST_ID="it.baubook.col"
DART_CMD="${DART_CMD:-dart}"
[ -x ".tooling/flutter/bin/dart" ] && DART_CMD=".tooling/flutter/bin/dart"
STORE_NAME="BauBook"
TEST_NAME="BauBook Coll"
rename_id() {
  "$DART_CMD" pub global run rename setBundleId --targets ios,android --value "$1"
}
rename_name() {
  "$DART_CMD" pub global run rename setAppName --targets ios,android --value "$1"
}
use_test_identity() {
  rename_id "$TEST_ID"
  rename_name "$TEST_NAME"
}
restore_store_identity() {
  if rename_id "$STORE_ID" && rename_name "$STORE_NAME"; then
    echo "Nome e bundle id riportati a $STORE_NAME / $STORE_ID."
  else
    echo "*** ATTENZIONE: nome o bundle id non ripristinati a $STORE_NAME / $STORE_ID. Controlla prima di pubblicare. ***" >&2
  fi
}
trap restore_store_identity EXIT

# --- Modalita' (MODE o flag; altrimenti domanda) ---
SERIAL=""
for arg in "$@"; do
  case "$arg" in
    --build) MODE=build ;;
    --install) MODE=install ;;
    --both) MODE=both ;;
    *) [ -z "$SERIAL" ] && SERIAL="$arg" ;;
  esac
done
case "$MODE" in
  build|install|both) ;;
  "")
    if [ -t 0 ]; then
      echo "Cosa vuoi fare?"
      echo "  1) Ricompilare"
      echo "  2) Installare (APK esistente)"
      echo "  3) Entrambi [predefinito]"
      read -r -p "Scelta [3]: " choice
      case "$choice" in
        1) MODE=build ;;
        2) MODE=install ;;
        *) MODE=both ;;
      esac
    else
      MODE=both
    fi
    ;;
  *)
    echo "MODE non valido: '$MODE' (usa build, install o both)."
    exit 1
    ;;
esac

APK="$PWD/build/app/outputs/flutter-apk/app-release.apk"
HEALED=""

pause_end() {
  echo
  read -r -p "Premi Invio per chiudere..." _ 2>/dev/null || true
}

fail() {
  echo
  echo "*** Operazione non riuscita: leggi il messaggio sopra. ***"
  pause_end
  exit 1
}

# 0 se l'APK contiene assets/flutter_assets, 1 se no
check_assets() {
  [ -f "$APK" ] || return 1
  unzip -l "$APK" 2>/dev/null | grep -q "assets/flutter_assets/"
}

if [ "$MODE" != "install" ]; then
  echo
  echo "=== 1/4 Bundle ID di collaudo e chiusura dei dev server Flutter ==="
  use_test_identity || { echo; echo "*** Bundle ID o nome non cambiati. Installa lo strumento con: dart pub global activate rename ***"; fail; }
  # Una build lanciata mentre un "flutter run" e' attivo esce senza assets
  # (icone e allegati vuoti): chiudo quei processi dart prima di compilare.
  for pid in $(pgrep -f "flutter_tools.*[[:space:]]run([[:space:]]|$)" 2>/dev/null); do
    [ "$pid" = "$$" ] && continue
    echo "  chiuso dev server PID $pid"
    kill -9 "$pid" 2>/dev/null
  done
  sleep 2

  build_ok=""
  while :; do
    echo
    echo "=== 2/4 Compilazione APK di release ==="
    # --no-tree-shake-icons: con Flutter 3.50.1 la tree-shaking delle icone puo'
    # produrre un APK senza assets/flutter_assets.
    rm -f "$APK"
    # Build di collaudo: funzioni Plus attive senza acquisto reale.
    # Non deve mai finire in release.command.
    if "$FLUTTER_CMD" build apk --release --no-tree-shake-icons \
        --dart-define=BAUBOOK_PLUS_PREVIEW=true; then
      if check_assets; then
        build_ok=1
        break
      fi
      echo
      echo "*** L'APK e' uscito senza assets/flutter_assets (icone e allegati vuoti). ***"
    fi

    if [ -n "$HEALED" ]; then
      echo
      echo "*** Compilazione non riuscita anche dopo la pulizia: vedi l'errore sopra. ***"
      echo "    NON installo nulla."
      fail
    fi
    HEALED=1
    echo
    echo "=== Pulizia profonda e nuovo tentativo ==="
    "$FLUTTER_CMD" clean
    rm -rf build/android_file_picker build/app
    "$FLUTTER_CMD" pub get
  done

fi

if [ "$MODE" = "build" ]; then
  echo
  echo "Fatto: APK compilato in $APK"
  pause_end
  exit 0
fi

if [ ! -f "$APK" ]; then
  echo
  echo "*** APK non trovato: $APK ***"
  echo "    Compila prima (scelta 1 o 3, oppure MODE=build)."
  fail
fi

echo
echo "=== 3/4 Ricerca del dispositivo ==="
"$ADB_CMD" devices

DEVICE="$SERIAL"
if [ -z "$DEVICE" ]; then
  DEVICE=$("$ADB_CMD" devices | awk 'NR>1 && $2=="device" {print $1; exit}')
fi
if [ -z "$DEVICE" ]; then
  echo
  echo "Nessun dispositivo Android collegato (o non autorizzato)."
  echo "Collega il telefono, abilita il debug USB e riprova."
  fail
fi

# -r = aggiornamento in place: NON si disinstalla e i dati dell'app restano.
# (mai usare "flutter install": disinstalla e cancella cani, foto e allegati)
if "$ADB_CMD" -s "$DEVICE" shell pm list packages | grep -qi "$TEST_ID"; then
  echo "L'app e' gia' installata: aggiornamento in place, i dati restano."
fi
echo
echo "=== 4/4 Installazione su $DEVICE (i dati esistenti vengono mantenuti) ==="
"$ADB_CMD" -s "$DEVICE" install -r "$APK" || fail

echo
echo "Avvio dell'app..."
"$ADB_CMD" -s "$DEVICE" shell monkey -p "$TEST_ID" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1

echo
echo "Fatto: BauBook aggiornata sul dispositivo $DEVICE."
pause_end
exit 0
