#!/usr/bin/env bash
# One-shot Fly.io bootstrap for the Nothing Ever Happens bot.
#
# Prerequisites before running this script:
#   1. `flyctl` installed and logged in:  fly auth login
#   2. `fly.toml` updated with a unique `app` name
#   3. A Polygon wallet funded with USDC.e (+ a little MATIC for gas)
#   4. The proxy-wallet address from your Polymarket account
#   5. A Polygon RPC URL (Alchemy/QuickNode/Infura)
#
# This script will:
#   - Create the Fly app (if missing)
#   - Provision a managed Postgres and attach it (DATABASE_URL is set automatically)
#   - Prompt for secrets and set them on Fly
#   - Deploy the Docker image
#   - Remain in PAPER mode. You must explicitly flip to live later.
#
# Usage:
#   bash deploy/fly_bootstrap.sh

set -euo pipefail

if ! command -v fly >/dev/null 2>&1; then
  echo "flyctl is not installed. Install from https://fly.io/docs/hands-on/install-flyctl/" >&2
  exit 1
fi

APP_NAME=$(awk -F' *= *' '/^app *=/{gsub(/"/,"",$2); print $2; exit}' fly.toml)
if [[ -z "${APP_NAME}" || "${APP_NAME}" == *REPLACE* ]]; then
  echo "Set a unique 'app' name in fly.toml before running this script." >&2
  exit 1
fi

PG_NAME="${APP_NAME}-db"

echo "==> Using app: ${APP_NAME}"
echo "==> Postgres cluster: ${PG_NAME}"

if ! fly apps list 2>/dev/null | awk '{print $1}' | grep -qx "${APP_NAME}"; then
  echo "==> Creating Fly app ${APP_NAME}"
  fly apps create "${APP_NAME}"
else
  echo "==> App ${APP_NAME} already exists"
fi

if ! fly postgres list 2>/dev/null | awk '{print $1}' | grep -qx "${PG_NAME}"; then
  echo "==> Creating managed Postgres ${PG_NAME} (development plan)"
  fly postgres create \
    --name "${PG_NAME}" \
    --region "$(awk -F' *= *' '/^primary_region *=/{gsub(/"/,"",$2); print $2; exit}' fly.toml)" \
    --initial-cluster-size 1 \
    --vm-size shared-cpu-1x \
    --volume-size 1
else
  echo "==> Postgres ${PG_NAME} already exists"
fi

echo "==> Attaching Postgres (sets DATABASE_URL automatically)"
fly postgres attach "${PG_NAME}" --app "${APP_NAME}" || true

echo
echo "==> Enter the secrets needed for live trading."
echo "    These are set on Fly and never printed."
read -rsp "PRIVATE_KEY (hex, 0x-prefixed ok): " PRIVATE_KEY; echo
read -rp  "FUNDER_ADDRESS (your Polymarket proxy wallet 0x...): " FUNDER_ADDRESS
read -rp  "POLYGON_RPC_URL: " POLYGON_RPC_URL

fly secrets set --app "${APP_NAME}" \
  PRIVATE_KEY="${PRIVATE_KEY}" \
  FUNDER_ADDRESS="${FUNDER_ADDRESS}" \
  POLYGON_RPC_URL="${POLYGON_RPC_URL}"

echo "==> Deploying (paper mode)"
fly deploy --app "${APP_NAME}" --ha=false

cat <<EOF

==> Deploy complete.

The bot is running in PAPER mode. To flip to live trading:

  fly secrets set --app ${APP_NAME} \\
    BOT_MODE=live DRY_RUN=false LIVE_TRADING_ENABLED=true

To flip back to paper:

  fly secrets set --app ${APP_NAME} \\
    BOT_MODE=paper DRY_RUN=true LIVE_TRADING_ENABLED=false

Dashboard:   https://${APP_NAME}.fly.dev
Logs:        fly logs --app ${APP_NAME}
Scale down:  fly scale count 0 --app ${APP_NAME}
Scale up:    fly scale count 1 --app ${APP_NAME}

Only EVER run count=1. Two machines on the same wallet double-trade.
EOF
