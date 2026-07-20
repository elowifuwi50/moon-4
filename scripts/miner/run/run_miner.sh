#!/bin/bash
# Poker44 miner launcher — reads all identity from this repo's .env.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
cd "$REPO_ROOT"

if [ -f "$REPO_ROOT/.env" ]; then
  set -a
  # shellcheck disable=SC1091
  . "$REPO_ROOT/.env"
  set +a
else
  echo "Error: .env not found at $REPO_ROOT/.env" >&2
  exit 1
fi

# Blank optional model vars must NOT override the code defaults -> unset if empty.
[ -z "${POKER44_MODEL_NAME:-}" ] && unset POKER44_MODEL_NAME || true
[ -z "${POKER44_MODEL_REPO_URL:-}" ] && unset POKER44_MODEL_REPO_URL || true
[ -z "${POKER44_MODEL_REPO_COMMIT:-}" ] && unset POKER44_MODEL_REPO_COMMIT || true
export POKER44_MODEL_NAME POKER44_MODEL_REPO_URL POKER44_MODEL_REPO_COMMIT 2>/dev/null || true

NETUID="${POKER44_NETUID:-126}"
WALLET_NAME="${POKER44_WALLET_NAME:?set POKER44_WALLET_NAME in .env}"
HOTKEY="${POKER44_WALLET_HOTKEY:?set POKER44_WALLET_HOTKEY in .env}"
AXON_PORT="${POKER44_AXON_PORT:?set POKER44_AXON_PORT in .env}"
PM2_NAME="${POKER44_PM2_NAME:?set POKER44_PM2_NAME in .env}"
NETWORK="${POKER44_SUBTENSOR_NETWORK:-finney}"
MINER_SCRIPT="./neurons/miner.py"

if [ ! -f "$MINER_SCRIPT" ]; then
  echo "Error: miner script not found at $MINER_SCRIPT" >&2
  exit 1
fi
if ! command -v pm2 >/dev/null 2>&1; then
  echo "Error: PM2 is not installed" >&2
  exit 1
fi

export PYTHONPATH="$REPO_ROOT"
pm2 delete "$PM2_NAME" 2>/dev/null || true

MINER_ARGS=(
  --netuid "$NETUID"
  --wallet.name "$WALLET_NAME"
  --wallet.hotkey "$HOTKEY"
  --subtensor.network "$NETWORK"
  --axon.port "$AXON_PORT"
  --logging.debug
)
if [ -n "${ALLOWED_VALIDATOR_HOTKEYS:-}" ]; then
  read -r -a VALIDATOR_HOTKEY_ARRAY <<< "$ALLOWED_VALIDATOR_HOTKEYS"
  MINER_ARGS+=(--blacklist.allowed_validator_hotkeys "${VALIDATOR_HOTKEY_ARRAY[@]}")
else
  MINER_ARGS+=(--blacklist.force_validator_permit)
fi

pm2 start "$MINER_SCRIPT" --name "$PM2_NAME" --interpreter python3 -- "${MINER_ARGS[@]}"
pm2 save

echo "Miner started: $PM2_NAME (netuid=$NETUID port=$AXON_PORT wallet=$WALLET_NAME/$HOTKEY)"
echo "Logs: pm2 logs $PM2_NAME"
