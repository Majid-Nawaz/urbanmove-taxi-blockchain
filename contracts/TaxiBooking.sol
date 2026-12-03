// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

/// @title UrbanMove Taxi Booking (prototype)
     
contract TaxiBooking {
    // UrbanMove's admin account (whoever deploys the contract)
    address public owner;

    // Every stage a ride can be in. "None" = ride does not exist yet.
    enum RideStatus { None, Booked, Accepted, Started, Completed, Paid, Cancelled }

    // One taxi journey. Only general zones are stored on-chain (e.g. "D02"),
    // never exact addresses, to limit personal/location data (GDPR data minimisation).
    struct Ride {
        uint256 id;
        address passenger;
        address driver;
        uint256 fare;          // in wei, held by the contract until payment is released
        string pickupZone;
        string dropoffZone;
        RideStatus status;
    }

    uint256 public rideCount;                    // total rides created
    mapping(uint256 => Ride) public rides;       // ride id => ride details
    mapping(address => bool) public isDriver;    // verified (NTA-licensed) drivers

    event DriverRegistered(address indexed driver);
    event DriverRemoved(address indexed driver);

    // Only UrbanMove can call functions marked with this
    modifier onlyOwner() {
        require(msg.sender == owner, "Only UrbanMove can do this");
        _;
    }

    constructor() {
        owner = msg.sender;
    }

    /// @notice UrbanMove adds a driver after checking their licence off-chain
    function registerDriver(address _driver) external onlyOwner {
        require(_driver != address(0), "Invalid address");
        require(!isDriver[_driver], "Driver already registered");
        isDriver[_driver] = true;
        emit DriverRegistered(_driver);
    }

    /// @notice UrbanMove removes a driver (e.g. licence expired)
    function removeDriver(address _driver) external onlyOwner {
        require(isDriver[_driver], "Driver not registered");
        isDriver[_driver] = false;
        emit DriverRemoved(_driver);
    }
}
