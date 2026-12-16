#!/bin/bash
# BauBook - avvia l'app in Chrome.
#
# Uso:  ./run_web.command                      -> porta 12345
#       ./run_web.command --no-preview         -> senza Plus/Family in anteprima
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

PREVIEW_FLAGS=(--dart-define=BAUBOOK_PLUS_PREVIEW=true --dart-define=BAUBOOK_FAMILY_PREVIEW=true)
for arg in "$@"; do
  case "$arg" in
    --no-preview) PREVIEW_FLAGS=() ;;
    -h|--help)
      echo "Uso: ./run_web.command [--no-preview]"
      echo "  --no-preview  disabilita BAUBOOK_PLUS_PREVIEW e BAUBOOK_FAMILY_PREVIEW"
      exit 0
      ;;
    *)
      echo "Parametro non riconosciuto: $arg"
      exit 1
      ;;
  esac
done

echo "Avvio in Chrome su http://localhost:$PORT"
exec "$FLUTTER_CMD" run -d chrome --web-port="$PORT" "${PREVIEW_FLAGS[@]}"