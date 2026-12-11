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

# Find a working Python 3: python3 (Mac/Linux), python, or py (Windows launcher)
PYTHON=""
for candidate in python3 python py; do
  if "$candidate" --version >/dev/null 2>&1; then PYTHON=$candidate; break; fi
done
if [ -z "$PYTHON" ]; then
  echo "Python 3 not found. Install it from python.org, then reopen this terminal."
  exit 1
fi
"$PYTHON" scripts/interact.py
