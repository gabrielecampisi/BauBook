#!/bin/bash
# BauBook - avvia l'app in Chrome.
#
# Uso:  ./run_web.command                      -> porta 8080
#       BAUBOOK_PORT=8081 ./run_web.command    -> porta diversa
#       FLUTTER_CMD=... ./run_web.command

cd "$(dirname "$0")" || exit 1

FLUTTER_CMD="${FLUTTER_CMD:-flutter}"
# BAUBOOK_PORT e non PORT: alcuni ambienti (per esempio gli strumenti di
# sviluppo) impostano PORT a 0 e la porta verrebbe ignorata.
PORT="${BAUBOOK_PORT:-12345}"

if ! command -v "$FLUTTER_CMD" >/dev/null 2>&1; then
  echo "Flutter non trovato: '$FLUTTER_CMD' non e' nel PATH."
  echo "Aggiungilo o lancia: FLUTTER_CMD=.tooling/flutter/bin/flutter ./run_web.command"
  exit 1
fi

echo "Avvio in Chrome su http://localhost:$PORT"
exec "$FLUTTER_CMD" run -d chrome --web-port="$PORT" --dart-define=BAUBOOK_PLUS_PREVIEW=true
