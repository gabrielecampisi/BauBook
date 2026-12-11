#!/bin/bash
cd "$(dirname "$0")"
BUNDLE_ID=$(grep -m 1 "PRODUCT_BUNDLE_IDENTIFIER =" ios/Runner.xcodeproj/project.pbxproj | awk -F '[=;]' '{print $2}' | tr -d '[:space:]"')

echo "Il Bundle ID rilevato è: $BUNDLE_ID"

flutter pub get
flutter build apk --release
flutter build appbundle --release

flutter build ipa --release --export-options-plist=ios/ExportOptions.plist
