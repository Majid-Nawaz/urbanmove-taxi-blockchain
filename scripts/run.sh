#!/usr/bin/env bash
# Starts a local Ganache chain, runs the TaxiBooking demo script, then stops Ganache.
# Requires: Node.js with Ganache (npm install -g ganache) and Python 3 with requirements.txt installed.
set -euo pipefail

cd "$(dirname "$0")/.."
PORT=8545

if ! command -v ganache >/dev/null 2>&1; then
  echo "Ganache not found. Install it with: npm install -g ganache"
  exit 1
fi

echo "Starting Ganache on port $PORT..."
ganache --wallet.deterministic --server.port "$PORT" --chain.chainId 1337 > /dev/null 2>&1 &
GANACHE_PID=$!
trap 'kill "$GANACHE_PID" 2>/dev/null || true' EXIT

# Wait until Ganache answers (up to 30 seconds)
for _ in $(seq 1 30); do
  if curl -s -X POST -H "Content-Type: application/json" \
       --data '{"jsonrpc":"2.0","method":"eth_chainId","params":[],"id":1}' \
       "http://127.0.0.1:$PORT" >/dev/null; then
    break
  fi
  sleep 1
done
echo "Ganache running (chain id 1337)."
echo

# Use python3 if it works, otherwise python (Windows often only has python)
if python3 --version >/dev/null 2>&1; then PYTHON=python3; else PYTHON=python; fi
"$PYTHON" scripts/interact.py
