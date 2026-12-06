"""
UrbanMove TaxiBooking - deploy and demonstrate the contract on a local Ganache chain.

Compiles contracts/TaxiBooking.sol, deploys it, then runs a full paid ride,
a cancelled ride and three rejected actions, printing each result.

Usage (with Ganache running on http://127.0.0.1:8545):
    python scripts/interact.py
"""

import re
from pathlib import Path

import solcx
from web3 import Web3
from web3.exceptions import ContractLogicError
from web3.logs import DISCARD

RPC_URL = "http://127.0.0.1:8545"
SOLC_VERSION = "0.8.19"
CONTRACT_FILE = Path(__file__).resolve().parent.parent / "contracts" / "TaxiBooking.sol"
STATUS = ["None", "Booked", "Accepted", "Started", "Completed", "Paid", "Cancelled"]


def compile_contract():
    """Compile TaxiBooking.sol and return its ABI and bytecode."""
    solcx.install_solc(SOLC_VERSION)
    compiled = solcx.compile_files(
        [str(CONTRACT_FILE)],
        output_values=["abi", "bin"],
        solc_version=SOLC_VERSION,
        evm_version="paris",
    )
    key = next(k for k in compiled if k.endswith(":TaxiBooking"))
    return compiled[key]["abi"], compiled[key]["bin"]


def send(w3, fn, sender, value=0):
    """Send a transaction and return its receipt."""
    tx_hash = fn.transact({"from": sender, "value": value})
    return w3.eth.wait_for_transaction_receipt(tx_hash)


def events(contract, receipt):
    """Names of the contract events emitted in a transaction."""
    names = []
    for event in contract.events:
        if event().process_receipt(receipt, errors=DISCARD):
            names.append(event.event_name)
    return ", ".join(names)


def expect_revert(label, fn, sender):
    """Run a call that should be rejected and print the contract's message."""
    try:
        fn.transact({"from": sender})
        print(f"  [UNEXPECTED] {label}: transaction was accepted")
    except ContractLogicError as err:
        match = re.search(r"revert ([^'\",]+)", str(err))
        reason = match.group(1).strip() if match else str(err)
        print(f"  [REJECTED] {label}: \"{reason}\"")


def eth(w3, wei):
    return f"{w3.from_wei(wei, 'ether')} ETH"


def main():
    w3 = Web3(Web3.HTTPProvider(RPC_URL))
    if not w3.is_connected():
        raise SystemExit(f"Cannot reach Ganache at {RPC_URL}. Start it first (see scripts/run.sh).")

    owner, driver, passenger, stranger = w3.eth.accounts[:4]
    print(f"Connected to chain {w3.eth.chain_id} at {RPC_URL}")
    print(f"  UrbanMove (owner): {owner}\n  Driver:            {driver}\n  Passenger:         {passenger}\n")

    abi, bytecode = compile_contract()
    deploy = w3.eth.contract(abi=abi, bytecode=bytecode).constructor().transact({"from": owner})
    address = w3.eth.wait_for_transaction_receipt(deploy).contractAddress
    taxi = w3.eth.contract(address=address, abi=abi)
    print(f"1. Contract deployed at {address}")

    r = send(w3, taxi.functions.registerDriver(driver), owner)
    print(f"2. Driver registered ({events(taxi, r)}); isDriver = {taxi.functions.isDriver(driver).call()}")

    fare = w3.to_wei(1, "ether")
    r = send(w3, taxi.functions.bookRide("D02", "D08"), passenger, fare)
    print(f"3. Ride 1 booked ({events(taxi, r)}); held in escrow: {eth(w3, taxi.functions.getContractBalance().call())}")

    for step, fn in (("accepted", taxi.functions.acceptRide(1)),
                     ("started", taxi.functions.startRide(1)),
                     ("completed", taxi.functions.completeRide(1))):
        r = send(w3, fn, driver)
        print(f"   Ride 1 {step} ({events(taxi, r)})")

    before = w3.eth.get_balance(driver)
    r = send(w3, taxi.functions.confirmAndPay(1), passenger)
    received = w3.eth.get_balance(driver) - before
    status = STATUS[taxi.functions.rides(1).call()[6]]
    print(f"4. Passenger confirmed ({events(taxi, r)}); driver received {eth(w3, received)}; status: {status}")

    send(w3, taxi.functions.bookRide("D04", "D01"), passenger, fare)
    r = send(w3, taxi.functions.cancelRide(2), passenger)
    status = STATUS[taxi.functions.rides(2).call()[6]]
    print(f"5. Ride 2 booked then cancelled ({events(taxi, r)}); status: {status}; "
          f"escrow now {eth(w3, taxi.functions.getContractBalance().call())}")

    print("6. Rejected actions:")
    send(w3, taxi.functions.bookRide("D02", "D06"), passenger, fare)
    expect_revert("unregistered account accepts ride 3", taxi.functions.acceptRide(3), stranger)
    expect_revert("driver starts ride 3 before accepting", taxi.functions.startRide(3), driver)
    expect_revert("passenger tries to pay ride 1 twice", taxi.functions.confirmAndPay(1), passenger)

    print("\nDone: booking, escrow, payment release, refund and rule checks all demonstrated.")


if __name__ == "__main__":
    main()
