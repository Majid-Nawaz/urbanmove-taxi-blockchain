// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

/// @title UrbanMove Taxi Booking (prototype)
/// @notice Automates taxi booking and fare payment between a passenger and a driver.
///         The fare is held by the contract (escrow) and released to the driver
///         only after the passenger confirms the journey is complete.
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
    event RideBooked(uint256 indexed rideId, address indexed passenger, uint256 fare);
    event RideAccepted(uint256 indexed rideId, address indexed driver);
    event RideStarted(uint256 indexed rideId);
    event RideCompleted(uint256 indexed rideId);
    event PaymentReleased(uint256 indexed rideId, address indexed driver, uint256 amount);
    event RideCancelled(uint256 indexed rideId, address indexed passenger, uint256 refund);

    // Only UrbanMove can call functions marked with this
    modifier onlyOwner() {
        require(msg.sender == owner, "Only UrbanMove can do this");
        _;
    }

    // Only verified drivers can call functions marked with this
    modifier onlyDriver() {
        require(isDriver[msg.sender], "Not a registered driver");
        _;
    }

    // The ride id must belong to a ride that has been booked
    modifier rideExists(uint256 _rideId) {
        require(rides[_rideId].status != RideStatus.None, "Ride does not exist");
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

    /// @notice Passenger books a ride and pays the fare into the contract (escrow)
    function bookRide(string calldata _pickupZone, string calldata _dropoffZone) external payable {
        require(msg.value > 0, "Fare must be greater than zero");
        require(bytes(_pickupZone).length > 0 && bytes(_dropoffZone).length > 0, "Zones required");

        rideCount++;
        rides[rideCount] = Ride({
            id: rideCount,
            passenger: msg.sender,
            driver: address(0),
            fare: msg.value,
            pickupZone: _pickupZone,
            dropoffZone: _dropoffZone,
            status: RideStatus.Booked
        });

        emit RideBooked(rideCount, msg.sender, msg.value);
    }

    /// @notice A registered driver accepts a booked ride
    function acceptRide(uint256 _rideId) external onlyDriver rideExists(_rideId) {
        Ride storage ride = rides[_rideId];
        require(ride.status == RideStatus.Booked, "Ride is not available");
        require(msg.sender != ride.passenger, "Driver cannot accept own booking");

        ride.driver = msg.sender;
        ride.status = RideStatus.Accepted;
        emit RideAccepted(_rideId, msg.sender);
    }

    /// @notice The assigned driver starts the journey
    function startRide(uint256 _rideId) external rideExists(_rideId) {
        Ride storage ride = rides[_rideId];
        require(ride.status == RideStatus.Accepted, "Ride must be accepted first");
        require(msg.sender == ride.driver, "Only the assigned driver");

        ride.status = RideStatus.Started;
        emit RideStarted(_rideId);
    }

    /// @notice The assigned driver marks the journey as finished
    function completeRide(uint256 _rideId) external rideExists(_rideId) {
        Ride storage ride = rides[_rideId];
        require(ride.status == RideStatus.Started, "Ride must be started first");
        require(msg.sender == ride.driver, "Only the assigned driver");

        ride.status = RideStatus.Completed;
        emit RideCompleted(_rideId);
    }

    /// @notice Passenger confirms the journey; the fare is released to the driver
    function confirmAndPay(uint256 _rideId) external rideExists(_rideId) {
        Ride storage ride = rides[_rideId];
        require(ride.status == RideStatus.Completed, "Ride must be completed first");
        require(msg.sender == ride.passenger, "Only the passenger can confirm");

        // Update the status before sending money, so payment can never happen twice
        ride.status = RideStatus.Paid;
        (bool sent, ) = payable(ride.driver).call{value: ride.fare}("");
        require(sent, "Payment failed");

        emit PaymentReleased(_rideId, ride.driver, ride.fare);
    }

    /// @notice Passenger cancels before any driver accepts; the full fare is refunded
    function cancelRide(uint256 _rideId) external rideExists(_rideId) {
        Ride storage ride = rides[_rideId];
        require(ride.status == RideStatus.Booked, "Ride can only be cancelled before acceptance");
        require(msg.sender == ride.passenger, "Only the passenger can cancel");

        // Update the status before refunding, so a refund can never happen twice
        ride.status = RideStatus.Cancelled;
        (bool sent, ) = payable(ride.passenger).call{value: ride.fare}("");
        require(sent, "Refund failed");

        emit RideCancelled(_rideId, ride.passenger, ride.fare);
    }

    /// @notice ETH currently held by the contract for unpaid rides
    function getContractBalance() external view returns (uint256) {
        return address(this).balance;
    }
}
