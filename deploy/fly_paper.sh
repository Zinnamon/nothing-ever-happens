#!/usr/bin/env bash
# Flip the Fly deployment back to PAPER mode. Safe default.
set -euo pipefail

APP_NAME=$(awk -F' *= *' '/^app *=/{gsub(/"/,"",$2); print $2; exit}' fly.toml)
if [[ -z "${APP_NAME}" || "${APP_NAME}" == *REPLACE* ]]; then
  echo "Set a unique 'app' name in fly.toml first." >&2
  exit 1
fi

fly secrets set --app "${APP_NAME}" \
  BOT_MODE=paper \
  DRY_RUN=true \
  LIVE_TRADING_ENABLED=false

echo "Paper mode enabled. Existing open positions remain on-chain;"
echo "no new live orders will be sent until you re-enable."
