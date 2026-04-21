#!/usr/bin/env bash
# Flip the Fly deployment into LIVE trading mode.
# Requires secrets PRIVATE_KEY, FUNDER_ADDRESS, POLYGON_RPC_URL, DATABASE_URL
# to already be set (the bootstrap script does this).
set -euo pipefail

APP_NAME=$(awk -F' *= *' '/^app *=/{gsub(/"/,"",$2); print $2; exit}' fly.toml)
if [[ -z "${APP_NAME}" || "${APP_NAME}" == *REPLACE* ]]; then
  echo "Set a unique 'app' name in fly.toml first." >&2
  exit 1
fi

read -rp "Type YES to enable LIVE trading on ${APP_NAME}: " confirm
[[ "${confirm}" == "YES" ]] || { echo "Aborted."; exit 1; }

fly secrets set --app "${APP_NAME}" \
  BOT_MODE=live \
  DRY_RUN=false \
  LIVE_TRADING_ENABLED=true

echo "Live mode enabled. Watch:  fly logs --app ${APP_NAME}"
