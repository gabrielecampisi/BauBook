#!/bin/bash
cd "$(dirname "$0")"

# Build di collaudo: bundle id separato da quello dello Store, così l'app di
# test e quella pubblicata possono stare sullo stesso dispositivo.
# Il rename modifica file tracciati: a fine build si torna sempre allo Store ID,
# anche se la compilazione fallisce, per non pubblicare per errore quello di
# collaudo.
STORE_ID="it.baubook.app"
BUNDLE_ID="it.baubook.col"

DART_CMD="${DART_CMD:-dart}"
[ -x ".tooling/flutter/bin/dart" ] && DART_CMD=".tooling/flutter/bin/dart"

rename_id() {
  "$DART_CMD" pub global run rename setBundleId --targets ios,android --value "$1"
}
restore_store_id() {
  rename_id "$STORE_ID" ||
    echo "*** ATTENZIONE: bundle id non ripristinato a $STORE_ID. Controlla prima di pubblicare. ***" >&2
}
trap restore_store_id EXIT

rename_id "$BUNDLE_ID"
grep -q "PRODUCT_BUNDLE_IDENTIFIER = $BUNDLE_ID;" ios/Runner.xcodeproj/project.pbxproj \
  || { echo "*** Bundle ID non cambiato. Installa lo strumento con: dart pub global activate rename ***"; exit 1; }

echo "Il Bundle ID per questa build è: $BUNDLE_ID"

# Collaudo: funzioni Plus attive senza acquisto reale. Non deve mai finire
# in release.command.
PLUS_FLAG="--dart-define=BAUBOOK_PLUS_PREVIEW=true"
echo "Funzioni Plus abilitate in questa build di collaudo"

flutter pub get
flutter build apk --release "$PLUS_FLAG"
flutter build appbundle --release "$PLUS_FLAG"

flutter build ipa --release --export-options-plist=ios/ExportOptions.plist "$PLUS_FLAG"
