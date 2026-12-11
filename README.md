# UrbanMove Taxi Booking – Smart Contract Prototype

A Solidity smart contract that automates taxi booking and fare payment between a passenger and a driver for **UrbanMove Taxi Services**, an Irish taxi operator. The passenger's fare is held by the contract (escrow) and released to the driver only after the passenger confirms the trip, or refunded if the ride is cancelled before a driver accepts it.

Module: Distributed Digital Transactions, CCT College Dublin.

## How it works

```
Booked ──▶ Accepted ──▶ Started ──▶ Completed ──▶ Paid
   │
   └──▶ Cancelled (full refund, only before acceptance)
```

1. **UrbanMove registers drivers** after checking their NTA licence off-chain.
2. **A passenger books a ride** with a pickup and drop-off zone and sends the fare, which the contract holds.
3. **A registered driver accepts** the ride; only that driver can then start and complete it.
4. **The passenger confirms**, and the contract pays the fare to the driver.
5. Before acceptance, **the passenger can cancel** and receives a full refund.

Only general zones (e.g. `D02`) are stored on-chain, never street addresses, to limit personal and location data (GDPR data minimisation).

## Tools

Solidity 0.8.19 · Remix IDE · Ganache · MetaMask · Python 3 (web3.py, py-solc-x) · Shell script (Bash)

## Running it

### Option 1: Remix IDE with Ganache

1. Start the Ganache desktop app (Quickstart). RPC server: `http://127.0.0.1:7545`, chain ID 1337.
2. Open `contracts/TaxiBooking.sol` in Remix and compile with **0.8.19** (later compiler versions use an opcode the Ganache desktop app does not support).
3. In **Deploy & Run**, choose **Custom - External Http Provider**, enter `http://127.0.0.1:7545`, and deploy from the first Ganache account (the owner).
4. Call the functions from the owner, driver and passenger accounts by switching the account in Remix.
5. The Ganache accounts can also be imported into MetaMask (network RPC `http://127.0.0.1:7545`, chain ID 1337) using their private keys.

Note: the newer Remix interface does not provide a value field for payable function calls, so bookings that send a fare can be made with the Python script below or with web3.py directly.

### Option 2: Python and shell script

Requires Node.js with Ganache (`npm install -g ganache`) and Python 3.

```bash
pip install -r requirements.txt
bash scripts/run.sh
```

The script starts Ganache, deploys the contract and runs a paid ride, a cancelled ride and three rejected actions, printing each result.

## Limitations

- The contract cannot verify that a trip really happened; it relies on the passenger's confirmation (the oracle problem).
- Driver licences are checked off-chain by UrbanMove; the owner role is a deliberate central point for licensing.
- Ganache runs a single local node, so this prototype demonstrates the contract's logic, not a decentralised network. A production system would run on a permissioned network with validator nodes operated by UrbanMove and independent partners.
