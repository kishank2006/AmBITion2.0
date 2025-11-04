// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

contract DeFiAggregator is Ownable, ReentrancyGuard {
    struct Protocol {
        address protocolAddress;
        string name;
        uint256 apy;
        uint256 totalValueLocked;
        bool isActive;
        uint256 minimumDeposit;
        uint256 maximumDeposit;
    }

    struct Position {
        uint256 id;
        address user;
        address protocol;
        uint256 amount;
        uint256 shares;
        uint256 timestamp;
        bool isActive;
    }

    mapping(uint256 => Protocol) public protocols;
    mapping(uint256 => Position) public positions;
    mapping(address => uint256[]) public userPositions;
    mapping(address => uint256) public userTotalDeposits;
    
    uint256 public protocolCount;
    uint256 public positionCount;
    uint256 public constant PLATFORM_FEE_PERCENTAGE = 1; // 1%

    event ProtocolAdded(uint256 indexed protocolId, string name, uint256 apy);
    event PositionOpened(uint256 indexed positionId, address indexed user, address indexed protocol, uint256 amount);
    event PositionClosed(uint256 indexed positionId, address indexed user, uint256 amount, uint256 rewards);

    constructor() Ownable(msg.sender) {}

    function addProtocol(
        address protocolAddress,
        string memory name,
        uint256 apy,
        uint256 minimumDeposit,
        uint256 maximumDeposit
    ) external onlyOwner returns (uint256) {
        require(protocolAddress != address(0), "Invalid protocol address");
        require(bytes(name).length > 0, "Name required");
        require(apy > 0, "APY must be greater than 0");

        protocolCount++;
        protocols[protocolCount] = Protocol({
            protocolAddress: protocolAddress,
            name: name,
            apy: apy,
            totalValueLocked: 0,
            isActive: true,
            minimumDeposit: minimumDeposit,
            maximumDeposit: maximumDeposit
        });

        emit ProtocolAdded(protocolCount, name, apy);
        return protocolCount;
    }

    function openPosition(uint256 protocolId, uint256 amount) external payable nonReentrant returns (uint256) {
        Protocol storage protocol = protocols[protocolId];
        require(protocol.isActive, "Protocol not active");
        require(amount >= protocol.minimumDeposit, "Below minimum deposit");
        require(amount <= protocol.maximumDeposit, "Above maximum deposit");
        require(msg.value >= amount, "Insufficient payment");

        positionCount++;
        positions[positionCount] = Position({
            id: positionCount,
            user: msg.sender,
            protocol: protocol.protocolAddress,
            amount: amount,
            shares: amount, // Simplified - in reality would calculate based on protocol
            timestamp: block.timestamp,
            isActive: true
        });

        userPositions[msg.sender].push(positionCount);
        userTotalDeposits[msg.sender] += amount;
        protocol.totalValueLocked += amount;

        // Transfer funds to protocol (simplified)
        payable(protocol.protocolAddress).transfer(amount);

        emit PositionOpened(positionCount, msg.sender, protocol.protocolAddress, amount);
        return positionCount;
    }

    function closePosition(uint256 positionId) external nonReentrant {
        Position storage position = positions[positionId];
        require(position.user == msg.sender, "Not the position owner");
        require(position.isActive, "Position not active");

        position.isActive = false;

        // Calculate rewards (simplified)
        uint256 timeElapsed = block.timestamp - position.timestamp;
        uint256 rewards = (position.amount * protocols[findProtocolByAddress(position.protocol)].apy * timeElapsed) / (365 days * 10000);
        uint256 totalAmount = position.amount + rewards;

        // Calculate platform fee
        uint256 platformFee = (rewards * PLATFORM_FEE_PERCENTAGE) / 100;
        uint256 userAmount = totalAmount - platformFee;

        // Update protocol TVL
        protocols[findProtocolByAddress(position.protocol)].totalValueLocked -= position.amount;
        userTotalDeposits[msg.sender] -= position.amount;

        // Transfer funds back to user
        payable(msg.sender).transfer(userAmount);

        emit PositionClosed(positionId, msg.sender, userAmount, rewards);
    }

    function findProtocolByAddress(address protocolAddress) internal view returns (uint256) {
        for (uint256 i = 1; i <= protocolCount; i++) {
            if (protocols[i].protocolAddress == protocolAddress) {
                return i;
            }
        }
        return 0;
    }

    function getProtocol(uint256 protocolId) external view returns (
        address protocolAddress,
        string memory name,
        uint256 apy,
        uint256 totalValueLocked,
        bool isActive,
        uint256 minimumDeposit,
        uint256 maximumDeposit
    ) {
        Protocol storage protocol = protocols[protocolId];
        return (
            protocol.protocolAddress,
            protocol.name,
            protocol.apy,
            protocol.totalValueLocked,
            protocol.isActive,
            protocol.minimumDeposit,
            protocol.maximumDeposit
        );
    }

    function getPosition(uint256 positionId) external view returns (
        uint256 id,
        address user,
        address protocol,
        uint256 amount,
        uint256 shares,
        uint256 timestamp,
        bool isActive
    ) {
        Position storage position = positions[positionId];
        return (
            position.id,
            position.user,
            position.protocol,
            position.amount,
            position.shares,
            position.timestamp,
            position.isActive
        );
    }

    function getUserPositions(address user) external view returns (uint256[] memory) {
        return userPositions[user];
    }

    function getUserTotalDeposits(address user) external view returns (uint256) {
        return userTotalDeposits[user];
    }

    function getTotalProtocols() external view returns (uint256) {
        return protocolCount;
    }

    function getTotalPositions() external view returns (uint256) {
        return positionCount;
    }

    function withdrawPlatformFees() external onlyOwner {
        payable(owner()).transfer(address(this).balance);
    }
}
