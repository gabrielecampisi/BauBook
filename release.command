#!/bin/bash
# BauBook - pubblica una versione completa: versione, build Android e iOS,
# commit, push, release su GitHub, AAB sul Play Store.
#
# Uso:
#   ./release.command                  -> solo il codice build +1 (1.0.5+2020 -> 1.0.5+2021)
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

PY="${PY:-tools/.venv/bin/python}"
AAB="build/app/outputs/bundle/release/app-release.aab"
IPA="build/ios/ipa/baubook.ipa"
APK_DIR="build/app/outputs/flutter-apk"
DIST=""

# --- Opzioni ---------------------------------------------------------------
BUMP="build"
BUILD_CODE=""
NEW_VERSION=""
ASSUME_YES=0
DO_PLAY=1
DO_SHUTDOWN=1
DRY=0
TRACK="alpha"
STATUS="inProgress"

while [ $# -gt 0 ]; do
  case "$1" in
    --build) shift; BUILD_CODE="${1:-}" ;;
    --patch) BUMP="patch" ;;
    --minor) BUMP="minor" ;;
    --major) BUMP="major" ;;
    --version) shift; NEW_VERSION="${1:-}" ;;
    --yes) ASSUME_YES=1 ;;
    --no-play) DO_PLAY=0 ;;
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

# --- 1. Nuova versione -----------------------------------------------------
CURRENT=$(grep -m1 '^version:' pubspec.yaml | awk '{print $2}')
[ -n "$CURRENT" ] || fail "riga 'version:' non trovata in pubspec.yaml"
OLD_NAME="${CURRENT%%+*}"
OLD_CODE="${CURRENT##*+}"
case "$OLD_CODE" in
  ''|*[!0-9]*) fail "codice build non valido in pubspec.yaml: '$CURRENT'" ;;
esac
# Codice build: +1 di default, oppure quello indicato con --build.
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

# Versione: di default resta la stessa. Cambia solo con --patch/--minor/--major
# o --version.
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
fi
if [ -z "${NEW_NAME:-}" ]; then
  NEW_NAME="$MA.$MI.$PA"
fi

say "Versione $OLD_NAME (build $OLD_CODE) -> $NEW_NAME (build $NEW_CODE)"
if [ "$DRY" = "1" ]; then
  echo "Prova a vuoto: nessun file toccato, nessuna build."
  grep -q "^## Versione $NEW_NAME" changelog.md 2>/dev/null \
    && echo "Note in changelog.md: presenti." \
    || echo "Note in changelog.md: ASSENTI (servono per Play e GitHub)."
  exit 0
fi

# Le note devono esistere prima di toccare i file: servono al Play Store e alla
# release GitHub.
if ! grep -q "^## Versione $NEW_NAME" changelog.md 2>/dev/null; then
  fail "in changelog.md manca la sezione '## Versione $NEW_NAME' con le note nelle 5 lingue. Scrivile e rilancia."
fi
if ! grep -q "Release('$NEW_NAME'" lib/changelog.dart 2>/dev/null; then
  echo "Avviso: lib/changelog.dart non ha una Release('$NEW_NAME'): la cronologia in app non la mostra."
fi

# --- 2. Modifiche da mettere nel commit ------------------------------------
say "Modifiche nel progetto"
git status --short || fail "git status non riuscito"
CHANGES=$(git status --short | wc -l | tr -d ' ')
echo "File modificati: $CHANGES"
if [ "$ASSUME_YES" = "0" ]; then
  read -r -p "Metto tutte queste modifiche nel commit? [S/n] " ans
  case "$ans" in
    n|N|no|NO) COMMIT_ALL=0 ;;
    *) COMMIT_ALL=1 ;;
  esac
else
  COMMIT_ALL=1
fi

# --- 3. Versione nei file --------------------------------------------------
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

# --- 4. Build Android ------------------------------------------------------
if pgrep -f "flutter_tools.snapshot run" >/dev/null 2>&1; then
  echo "Avviso: c'è un 'flutter run' attivo e la build Android può fallire. Chiudilo prima della release."
fi

say "flutter pub get"
"$FLUTTER_CMD" pub get || fail "flutter pub get non riuscito"

say "Build APK split per architettura"
"$FLUTTER_CMD" build apk --release --split-per-abi --no-tree-shake-icons \
  || fail "build degli APK split non riuscita"

say "Build APK universale"
"$FLUTTER_CMD" build apk --release --no-tree-shake-icons \
  || fail "build dell'APK universale non riuscita"

say "Build App Bundle per il Play Store"
"$FLUTTER_CMD" build appbundle --release --no-tree-shake-icons \
  || fail "build dell'App Bundle non riuscita"

# --- 5. Build iOS ----------------------------------------------------------
say "Build IPA per iOS"
"$FLUTTER_CMD" build ipa --release --export-options-plist=ios/ExportOptions.plist \
  || fail "build iOS non riuscita"

# --- 6. Raccolta dei file pronti ------------------------------------------
say "Raccolgo i file da pubblicare"
DIST="dist/$NEW_NAME"
mkdir -p "$DIST"
cp "$APK_DIR/app-release.apk"          "$DIST/BauBook-$NEW_NAME-universal.apk"   || fail "APK universale mancante"
cp "$APK_DIR/app-arm64-v8a-release.apk"   "$DIST/BauBook-$NEW_NAME-arm64-v8a.apk"   || fail "APK arm64 mancante"
cp "$APK_DIR/app-armeabi-v7a-release.apk" "$DIST/BauBook-$NEW_NAME-armeabi-v7a.apk" || fail "APK armeabi mancante"
cp "$APK_DIR/app-x86_64-release.apk"   "$DIST/BauBook-$NEW_NAME-x86_64.apk"      || fail "APK x86_64 mancante"
cp "$IPA" "$DIST/BauBook-$NEW_NAME-ios.ipa" || fail "IPA mancante"
ls -lh "$DIST"

# --- 7. Commit e push ------------------------------------------------------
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

# --- 8. Release su GitHub --------------------------------------------------
say "Release GitHub v$NEW_NAME"
NOTES="$(python3 - "$NEW_NAME" <<'PY'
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
PY
)"
TAG="v$NEW_NAME"
TITLE="BauBook $NEW_NAME (build $NEW_CODE)"
FILES=("$DIST/BauBook-$NEW_NAME-universal.apk"
       "$DIST/BauBook-$NEW_NAME-arm64-v8a.apk"
       "$DIST/BauBook-$NEW_NAME-armeabi-v7a.apk"
       "$DIST/BauBook-$NEW_NAME-x86_64.apk"
       "$DIST/BauBook-$NEW_NAME-ios.ipa")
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

# --- 9. Play Store ---------------------------------------------------------
if [ "$DO_PLAY" = "1" ]; then
  say "Caricamento sul Play Store (traccia $TRACK, stato $STATUS)"
  if [ ! -x "$PY" ]; then
    fail "Python del progetto mancante. Crea l'ambiente: python3 -m venv tools/.venv && tools/.venv/bin/pip install google-api-python-client google-auth google-auth-oauthlib"
  fi
  "$PY" tools/play_upload.py --aab "$AAB" --track "$TRACK" --status "$STATUS" \
    --changelog changelog.md || fail "caricamento sul Play Store non riuscito"
else
  echo "Play Store saltato (--no-play)."
fi

# --- 10. Fine: spegno il pc? ----------------------------------------------
say "Pubblicazione finita"
echo "Versione $NEW_NAME (build $NEW_CODE) pronta."
echo "File in $DIST"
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
