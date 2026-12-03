// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {IAccessControl} from "@openzeppelin/contracts/access/IAccessControl.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

/**
 * @title IProtocolManager
 */
interface IProtocolManager is IAccessControl {
    /// @dev Error thrown when user tries to collect rewards but has insufficient balance
    error InsufficientBalance(address depositor, address positionManager);

    /// @dev Error thrown when address is zero
    error ZeroAddress();

    /**
     * @notice Emitted when rewards from PositionManager are distributed
     * @param totalAmount Total amount of rewards distributed
     */
    event RewardsDistributed(uint256 totalAmount);

    /**
     * @notice Emitted when user collects rewards
     * @param user Address of the user collecting rewards
     * @param positionManager Address of the PositionManager from which rewards are collected
     * @param amount Amount of rewards collected
     */
    event RewardCollected(address indexed user, address indexed positionManager, uint256 amount);

    /**
     * @notice Emitted when locker address is updated
     * @param newLocker Address of the new locker
     */
    event LockerUpdated(address newLocker);

    /**
     * @notice Emitted when pool library address is updated
     * @param newPoolLibrary Address of the new pool library
     */
    event PoolLibraryUpdated(address newPoolLibrary);

    /**
     * @notice Manager role
     * @dev Manager role - keccak256("Manager_Role");
     */
    function MANAGER_ROLE() external view returns (bytes32);

    /**
     * @notice Get base token
     * @return IERC20 Address of the base token
     */
    function baseToken() external view returns (IERC20);

    /**
     * @notice Register a deposit for a user
     * @param depositor Address of the user making the deposit
     */
    function registerDeposit(address depositor) external;

    /**
     * @notice Register a withdrawal for a user
     * @param depositor Address of the user making the withdrawal
     */
    function registerWithdrawal(address depositor) external;

    /**
     * @notice Distribute rewards to receiverAddress and depositors of a PositionManager
     * @param positionManager Address of the PositionManager
     */
    function distributeRewards(address positionManager) external;

    /**
     * @notice Collect rewards for a user from a PositionManager
     * @param positionManager Address of the PositionManager
     */
    function collectRewards(address positionManager) external;

    /**
     * @notice Get claimable rewards for a user from a PositionManager
     * @param positionManager Address of the PositionManager
     * @param user Address of the user
     * @return uint256 Amount of claimable rewards
     */
    function claimableRewards(address positionManager, address user) external view returns (uint256);

    /**
     * @notice Set receiver data for the calling PositionManager
     * @param receiverAddress Address of the receiver
     * @param receiverPercentage Percentage of rewards to be sent to the receiver
     */
    function setReceiverData(address receiverAddress, uint256 receiverPercentage) external;

    /**
     * @notice Set new locker address
     * @param newLocker Address of the new locker
     */
    function setLocker(address newLocker) external;

    /**
     * @notice Set new pool library address
     * @param newPoolLibrary Address of the new pool library
     */
    function setPoolLibrary(address newPoolLibrary) external;

    /**
     * @notice Get locker address
     * @return address Address of the locker
     */
    function locker() external view returns (address);

    /**
     * @notice Get pool library address
     * @return address Address of the pool library
     */
    function poolLibrary() external view returns (address);

    /**
     * @notice Get list of users who have deposited in a PositionManager
     * @param positionManager Address of the PositionManager
     * @return address[] List of user addresses
     */
    function usersSet(address positionManager) external view returns (address[] memory);

    /**
     * @notice Get receiver data for a PositionManager
     * @param positionManager Address of the PositionManager
     * @return address Address of the receiver
     * @return uint256 Percentage of rewards to be sent to the receiver
     */
    function getReceiverData(address positionManager) external view returns (address, uint256);

    /**
     * @notice Get default admin role
     * @dev Default admin role - 0x00
     */
    function getDefaultAdminRole() external view returns (bytes32);
}
