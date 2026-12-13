#!/bin/bash
# BauBook - pubblica una versione completa: versione, build Android e iOS,
# commit, push, release su GitHub, AAB sul Play Store.
#
# Uso:
#   ./release.command                  -> menù: gli step uno per volta
#   ./release.command --all            -> tutti gli step di seguito, senza menù
#   ./release.command --build 2030     -> codice build scelto a mano
#   ./release.command --patch          -> alza anche la versione: 1.0.5 -> 1.0.6
#   ./release.command --minor          -> 1.0.6 -> 1.1.0 (alza anche la versione)
#   ./release.command --major          -> 1.1.0 -> 2.0.0 (alza anche la versione)
#   ./release.command --version 1.2.0  -> versione scelta a mano
#   ./release.command --yes            -> nessuna domanda sul commit
#   ./release.command --no-play        -> salta il caricamento sul Play Store
#   ./release.command --track beta --status draft
#   ./release.command --no-shutdown    -> alla fine non chiede di spegnere
#   ./release.command --dry-run        -> mostra solo la versione che userebbe, senza fare nulla
#
# Il menù fa uno step per volta: appena uno step finisce, lo script torna alla
# lista e aspetta. Scrivi 'f' per finire, 't' per fare tutti quelli che restano.
#
# Prima di partire:
#   1. le note stanno in changelog.md (intestazione "## Versione x.y.z");
#   2. commit o metti da parte le modifiche che non vuoi nella release.
#
# Di default la versione non cambia: cresce solo il codice build, perché Play
# non accetta lo stesso due volte.

cd "$(dirname "$0")" || exit 1
set -uo pipefail

LOG="/tmp/baubook-release-$(date +%Y%m%d-%H%M%S).log"
exec > >(tee -a "$LOG") 2>&1

say()  { echo; echo "== $* =="; }
fail() { echo; echo "*** FERMO: $* ***"; echo "Log completo: $LOG"; exit 1; }

# --- Comandi ---------------------------------------------------------------
FLUTTER_CMD="${FLUTTER_CMD:-}"
if [ -z "$FLUTTER_CMD" ]; then
  if [ -x ".tooling/flutter/bin/flutter" ]; then
    FLUTTER_CMD=".tooling/flutter/bin/flutter"
  else
    FLUTTER_CMD="flutter"
  fi
fi

DART_CMD="${DART_CMD:-}"
if [ -z "$DART_CMD" ]; then
  if [ -x "$(dirname "$FLUTTER_CMD")/dart" ]; then
    DART_CMD="$(dirname "$FLUTTER_CMD")/dart"
  else
    DART_CMD="dart"
  fi
fi

PY="${PY:-tools/.venv/bin/python}"
AAB="build/app/outputs/bundle/release/app-release.aab"
IPA="build/ios/ipa/baubook.ipa"
APK_DIR="build/app/outputs/flutter-apk"
DIST=""
IOS_URL=""
PUBS_DONE=0
DONE=""

# --- Opzioni ---------------------------------------------------------------
BUMP="build"
BUILD_CODE=""
NEW_VERSION=""
ASSUME_YES=0
DO_ALL=0
ALLOW_PLAY=1
DO_SHUTDOWN=1
DRY=0
TRACK="alpha"
STATUS="inProgress"

"$DART_CMD" pub global run rename setBundleId --targets ios,android --value "it.baubook.app"
"$DART_CMD" pub global run rename setAppName --targets ios,android --value "BauBook"
grep -q "PRODUCT_BUNDLE_IDENTIFIER = it.baubook.app;" ios/Runner.xcodeproj/project.pbxproj \
  || fail "bundle id non impostato su it.baubook.app: lancia 'dart pub global activate rename'"

while [ $# -gt 0 ]; do
  case "$1" in
    --build) shift; BUILD_CODE="${1:-}" ;;
    --patch) BUMP="patch" ;;
    --minor) BUMP="minor" ;;
    --major) BUMP="major" ;;
    --version) shift; NEW_VERSION="${1:-}" ;;
    --yes) ASSUME_YES=1 ;;
    --all) DO_ALL=1 ;;
    --no-play) ALLOW_PLAY=0 ;;
    --no-shutdown) DO_SHUTDOWN=0 ;;
    --dry-run) DRY=1 ;;
    --track) shift; TRACK="${1:-}" ;;
    --status) shift; STATUS="${1:-}" ;;
    -h|--help) awk 'NR>1 { if ($0 !~ /^#/) exit; sub(/^# ?/, ""); print }' "$0"; exit 0 ;;
    *) fail "opzione non riconosciuta: $1" ;;
  esac
  shift
done

[ -f "pubspec.yaml" ] || fail "pubspec.yaml non trovato: lancia lo script dalla cartella del progetto"
command -v git >/dev/null || fail "git non trovato"
command -v gh >/dev/null || fail "gh non trovato: serve per la release su GitHub"

# --- Funzioni comuni -------------------------------------------------------
# Legge 'version: 1.0.5+2019' in OLD_NAME e OLD_CODE.
read_pubspec_version() {
  CURRENT=$(grep -m1 '^version:' pubspec.yaml | awk '{print $2}')
  [ -n "$CURRENT" ] || fail "riga 'version:' non trovata in pubspec.yaml"
  OLD_NAME="${CURRENT%%+*}"
  OLD_CODE="${CURRENT##*+}"
  case "$OLD_CODE" in
    ''|*[!0-9]*) fail "codice build non valido in pubspec.yaml: '$CURRENT'" ;;
  esac
}

# Versione da usare adesso: quella che c'è in pubspec.yaml, senza alzarla.
current_release() {
  read_pubspec_version
  NEW_NAME="$OLD_NAME"
  NEW_CODE="$OLD_CODE"
}

# Versione nuova: alza il codice build e, se chiesto, la versione.
bump_release() {
  read_pubspec_version
  if [ -n "$BUILD_CODE" ]; then
    case "$BUILD_CODE" in
      *[!0-9]*) fail "codice build non valido: '$BUILD_CODE'. Uso: --build 2030" ;;
    esac
    [ "$BUILD_CODE" -gt "$OLD_CODE" ] \
      || fail "il codice build deve crescere (ora $OLD_CODE): '$BUILD_CODE' non va bene"
    NEW_CODE="$BUILD_CODE"
  else
    NEW_CODE=$((OLD_CODE + 1))
  fi
  if [ -n "$NEW_VERSION" ]; then
    case "$NEW_VERSION" in
      [0-9]*.[0-9]*.[0-9]*) ;;
      *) fail "versione non valida: '$NEW_VERSION'. Uso: 1.2.3" ;;
    esac
    NEW_NAME="$NEW_VERSION"
  else
    IFS=. read -r MA MI PA <<< "$OLD_NAME"
    case "$BUMP" in
      major) MA=$((MA + 1)); MI=0; PA=0 ;;
      minor) MI=$((MI + 1)); PA=0 ;;
      patch) PA=$((PA + 1)) ;;
      *)     NEW_NAME="$OLD_NAME" ;;
    esac
    [ -n "${NEW_NAME:-}" ] || NEW_NAME="$MA.$MI.$PA"
  fi
}

# flutter pub get una volta sola per sessione.
build_ready() {
  if pgrep -f "flutter_tools.snapshot run" >/dev/null 2>&1; then
    echo "Avviso: c'è un 'flutter run' attivo e la build Android può fallire. Chiudilo prima della release."
  fi
  if [ "$PUBS_DONE" = "1" ]; then
    return 0
  fi
  say "flutter pub get"
  "$FLUTTER_CMD" pub get || fail "flutter pub get non riuscito"
  PUBS_DONE=1
}

# Le note servono al Play Store e alla release GitHub.
need_notes() {
  current_release
  if ! grep -q "^## Versione $NEW_NAME" changelog.md 2>/dev/null; then
    fail "in changelog.md manca la sezione '## Versione $NEW_NAME' con le note nelle 5 lingue. Scrivile e riprova."
  fi
  if ! grep -q "Release('$NEW_NAME'" lib/changelog.dart 2>/dev/null; then
    echo "Avviso: lib/changelog.dart non ha una Release('$NEW_NAME'): la cronologia in app non la mostra."
  fi
}

# --- Step ------------------------------------------------------------------
# 1. Versione nei file
run_versione() {
  bump_release
  say "Versione $OLD_NAME (build $OLD_CODE) -> $NEW_NAME (build $NEW_CODE)"
  say "Aggiorno i file della versione"
  python3 - "$NEW_NAME" "$NEW_CODE" <<'PY' || fail "aggiornamento di pubspec.yaml e lib/changelog.dart non riuscito"
import re, sys
name, code = sys.argv[1], sys.argv[2]
pub = open("pubspec.yaml", encoding="utf-8").read()
pub = re.sub(r"(?m)^version:.*$", f"version: {name}+{code}", pub, count=1)
open("pubspec.yaml", "w", encoding="utf-8").write(pub)
app = open("lib/changelog.dart", encoding="utf-8").read()
app = re.sub(r"const appVersion = '[^']*';", f"const appVersion = '{name}';", app, count=1)
open("lib/changelog.dart", "w", encoding="utf-8").write(app)
print(f"pubspec.yaml e lib/changelog.dart: {name}+{code}")
PY
  OLD_NAME="$NEW_NAME"
  OLD_CODE="$NEW_CODE"
}

# 2. APK: split per architettura e universale
run_apk() {
  current_release
  build_ready
  say "Build APK split per architettura"
  "$FLUTTER_CMD" build apk --release --split-per-abi --no-tree-shake-icons \
    || fail "build degli APK split non riuscita"

  say "Build APK universale"
  "$FLUTTER_CMD" build apk --release --no-tree-shake-icons \
    || fail "build dell'APK universale non riuscita"

  say "Raccolgo gli APK"
  DIST="dist/$NEW_NAME"
  mkdir -p "$DIST"
  cp "$APK_DIR/app-release.apk"          "$DIST/BauBook-$NEW_NAME-universal.apk"   || fail "APK universale mancante"
  cp "$APK_DIR/app-arm64-v8a-release.apk"   "$DIST/BauBook-$NEW_NAME-arm64-v8a.apk"   || fail "APK arm64 mancante"
  cp "$APK_DIR/app-armeabi-v7a-release.apk" "$DIST/BauBook-$NEW_NAME-armeabi-v7a.apk" || fail "APK armeabi mancante"
  cp "$APK_DIR/app-x86_64-release.apk"   "$DIST/BauBook-$NEW_NAME-x86_64.apk"      || fail "APK x86_64 mancante"
  ls -lh "$DIST"
}

# 3. App Bundle per il Play Store
run_aab() {
  current_release
  build_ready
  say "Build App Bundle per il Play Store"
  "$FLUTTER_CMD" build appbundle --release --no-tree-shake-icons \
    || fail "build dell'App Bundle non riuscita"
  echo "App Bundle: $AAB ($NEW_NAME, build $NEW_CODE)"
}

# 4. iOS: IPA
run_ios() {
  current_release
  build_ready
  say "Build IPA per iOS"
  "$FLUTTER_CMD" build ipa --release --export-options-plist=ios/ExportOptions.plist \
    || fail "build iOS non riuscita"

  say "Raccolgo l'IPA"
  DIST="dist/$NEW_NAME"
  mkdir -p "$DIST"
  cp "$IPA" "$DIST/BauBook-$NEW_NAME-ios.ipa" || fail "IPA mancante"
  ls -lh "$DIST"
}

# 5. Commit e push
run_commit() {
  current_release
  if [ "$ASSUME_YES" = "0" ]; then
    say "Modifiche nel progetto"
    git status --short || fail "git status non riuscito"
    CHANGES=$(git status --short | wc -l | tr -d ' ')
    echo "File modificati: $CHANGES"
    read -r -p "Metto tutte queste modifiche nel commit? [S/n] " ans
    case "$ans" in
      n|N|no|NO) COMMIT_ALL=0 ;;
      *) COMMIT_ALL=1 ;;
    esac
  else
    COMMIT_ALL=1
  fi

  say "Commit e push"
  if [ "$COMMIT_ALL" = "1" ]; then
    git add -A || fail "git add non riuscito"
  else
    git add pubspec.yaml lib/changelog.dart changelog.md || fail "git add non riuscito"
  fi
  if git diff --cached --quiet; then
    echo "Nessuna modifica da committare."
  else
    git commit -m "BauBook $NEW_NAME (build $NEW_CODE): versione, note e build di rilascio." \
      || fail "git commit non riuscito"
  fi
  git push origin HEAD || fail "git push non riuscito"
}

# 6. Release GitHub con i file di dist/
run_github() {
  need_notes
  if [ -z "$DIST" ] || [ ! -d "$DIST" ]; then
    fail "la release GitHub carica i file in dist/: fai prima lo step APK o lo step iOS."
  fi
  FILES=()
  for f in "$DIST"/BauBook-*.apk "$DIST"/BauBook-*.ipa; do
    [ -f "$f" ] && FILES+=("$f")
  done
  [ "${#FILES[@]}" -gt 0 ] \
    || fail "in $DIST non ci sono file da caricare: fai prima lo step APK o lo step iOS."

  say "Release GitHub v$NEW_NAME"
  NOTES="$(python3 - "$NEW_NAME" <<'PY2'
import re, sys
text = open("changelog.md", encoding="utf-8").read()
start = text.find(f"## Versione {sys.argv[1]}")
if start == -1:
    print(f"BauBook {sys.argv[1]}")
    sys.exit(0)
section = text[start:]
end = section.find("\n## Versione", 1)
if end != -1:
    section = section[:end]
m = re.search(r"<it-IT>\n(.*?)\n</it-IT>", section, re.S)
print(m.group(1).strip() if m else f"BauBook {sys.argv[1]}")
PY2
)"
  # Testo fisso sotto le note: come scaricare i file e la licenza.
  NOTES="$NOTES

Android — scarica BauBook-$NEW_NAME-arm64-v8a.apk (quasi tutti i telefoni) oppure
BauBook-$NEW_NAME-universal.apk se non sai quale scegliere.

iOS — BauBook-$NEW_NAME-ios.ipa, installabile dal telefono dalla pagina
https://gabrielecampisi.github.io/BauBook/ios/

Licenza: tutti i diritti riservati. Copyright © 2026 Gabriele Campisi."
  TAG="v$NEW_NAME"
  TITLE="BauBook $NEW_NAME (build $NEW_CODE)"
  if gh release view "$TAG" >/dev/null 2>&1; then
    gh release upload "$TAG" "${FILES[@]}" --clobber || fail "caricamento degli asset su GitHub non riuscito"
    gh release edit "$TAG" --title "$TITLE" --notes "$NOTES" || fail "modifica della release GitHub non riuscita"
  else
    gh release create "$TAG" "${FILES[@]}" --title "$TITLE" --notes "$NOTES" \
      || fail "creazione della release GitHub non riuscita"
  fi
  echo "Release: $(gh release view "$TAG" --json url -q .url)"
  # Link diretto all'IPA, da dare a chi deve installare l'app su iPhone.
  IOS_URL=$(gh release view "$TAG" --json assets \
    -q ".assets[] | select(.name == \"BauBook-$NEW_NAME-ios.ipa\") | .url")
  echo "iOS (IPA): ${IOS_URL:-link non disponibile}"
}

# 7. Play Store
run_play() {
  need_notes
  if [ ! -f "$AAB" ]; then
    fail "App Bundle mancante: fai prima lo step App Bundle."
  fi
  if [ -f "pubspec.yaml" ] && [ "$AAB" -ot "pubspec.yaml" ]; then
    echo "Avviso: l'App Bundle è più vecchio di pubspec.yaml: forse devi rifare lo step App Bundle."
  fi
  if [ ! -x "$PY" ]; then
    fail "Python del progetto mancante. Crea l'ambiente: python3 -m venv tools/.venv && tools/.venv/bin/pip install google-api-python-client google-auth google-auth-oauthlib"
  fi
  say "Caricamento sul Play Store (traccia $TRACK, stato $STATUS)"
  "$PY" tools/play_upload.py --aab "$AAB" --track "$TRACK" --status "$STATUS" \
    --changelog changelog.md || fail "caricamento sul Play Store non riuscito"
}

# --- Lista e scelta degli step ---------------------------------------------
STEP_NAMES=(
  "Versione (pubspec.yaml e lib/changelog.dart)"
  "Build APK (split per architettura e universale)"
  "Build App Bundle per il Play Store"
  "Build iOS (IPA)"
  "Commit e push su GitHub"
  "Release GitHub con i file"
  "Play Store (traccia $TRACK, stato $STATUS)"
)

step_done() {
  case " $DONE " in
    *" $1 "*) return 0 ;;
    *) return 1 ;;
  esac
}

step_state() {
  if step_done "$1"; then
    echo "fatto"
  elif [ "$1" = "7" ] && [ "$ALLOW_PLAY" = "0" ]; then
    echo "spento"
  else
    echo "da fare"
  fi
}

show_steps() {
  local i=1
  echo "Step:"
  while [ "$i" -le 7 ]; do
    printf '  %d) %-50s %s\n' "$i" "${STEP_NAMES[$((i - 1))]}" "$(step_state "$i")"
    i=$((i + 1))
  done
}

run_step() {
  local r
  case "$1" in
    1)
      if step_done 1; then
        read -r -p "La versione è già stata aggiornata in questa sessione. La alzo di nuovo? [s/N] " r
        case "$r" in
          s|S|si|SI) ;;
          *) echo "Versione non toccata."; return 0 ;;
        esac
      fi
      run_versione
      ;;
    2) run_apk ;;
    3) run_aab ;;
    4) run_ios ;;
    5) run_commit ;;
    6) run_github ;;
    7)
      if [ "$ALLOW_PLAY" = "0" ]; then
        echo "Play Store spento (--no-play)."
        return 0
      fi
      run_play
      ;;
    *) fail "step non valido: '$1'. I numeri vanno da 1 a 7." ;;
  esac
  DONE="$DONE $1"
}

# Un passo alla volta: finito lo step, si torna alla lista.
menu_loop() {
  local pick i
  while :; do
    say "Quali step faccio?"
    show_steps
    echo "  f = finire"
    echo "  t = fare tutti quelli che restano"
    echo
    read -r -p "Numero dello step: " pick
    case "$pick" in
      f|F|fine|n|N|"") break ;;
      t|T|tutti)
        i=1
        while [ "$i" -le 7 ]; do
          step_done "$i" || run_step "$i"
          i=$((i + 1))
        done
        break
        ;;
      *[!0-9]*) fail "scelta non valida: '$pick'. Scrivi un numero da 1 a 7, 'f' o 't'." ;;
    esac
    run_step "$pick"
    echo
    echo "Step $pick finito. Torno al menù."
  done
}

# Tutti gli step di seguito.
all_steps() {
  local i=1
  while [ "$i" -le 7 ]; do
    run_step "$i"
    i=$((i + 1))
  done
}

# --- Prova a vuoto ---------------------------------------------------------
if [ "$DRY" = "1" ]; then
  bump_release
  say "Versione $OLD_NAME (build $OLD_CODE) -> $NEW_NAME (build $NEW_CODE)"
  echo "Prova a vuoto: nessun file toccato, nessuna build."
  show_steps
  grep -q "^## Versione $NEW_NAME" changelog.md 2>/dev/null \
    && echo "Note in changelog.md: presenti." \
    || echo "Note in changelog.md: ASSENTI (servono per Play e GitHub)."
  exit 0
fi

# --- Esecuzione ------------------------------------------------------------
if [ "$DO_ALL" = "1" ] || [ ! -t 0 ]; then
  all_steps
else
  menu_loop
fi

if [ -z "$DONE" ]; then
  echo
  echo "Nessuno step fatto."
  exit 0
fi

# --- Fine: spegno il pc? ---------------------------------------------------
say "Fine"
current_release
echo "Versione $NEW_NAME (build $NEW_CODE)."
[ -n "$DIST" ] && echo "File in $DIST"
echo "Installazione iOS (IPA): ${IOS_URL:-link non disponibile}"
echo "Log: $LOG"

if [ "$DO_SHUTDOWN" = "1" ]; then
  echo
  echo "Spengo il pc tra 5 minuti se non rispondi."
  if read -r -t 300 -p "Spengo il pc? [S/n] " ans; then
    case "$ans" in
      n|N|no|NO) echo "Non spengo il pc."; exit 0 ;;
    esac
  else
    echo
    echo "Nessuna risposta: spengo il pc."
  fi
  osascript -e 'tell application "System Events" to shut down'
fi
