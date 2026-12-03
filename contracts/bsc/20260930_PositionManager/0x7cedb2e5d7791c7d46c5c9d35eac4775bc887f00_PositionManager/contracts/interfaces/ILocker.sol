// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/**
 * @title ILocker
 */
interface ILocker {
    /// @dev Error thrown when a depositor has insufficient balance for an operation.
    error InsufficientBalance(address depositor);

    /// @dev Error thrown when an invalid input is provided.
    error InvalidInput();

    /// @notice Event emitted when tokens are deposited into the contract.
    event TokensDeposited(address indexed from, uint256 amount);

    /// @notice Event emitted when tokens are withdrawn from the contract.
    event TokensWithdrawn(uint256 amount);

    /**
     * @notice Returns the address of the locked token.
     * @return The address of the locked token.
     */
    function lockedToken() external view returns (address);

    /**
     * @notice Transfers tokens to the contract and records the deposit.
     * @param amount The amount of tokens to be transferred.
     * @param depositor The address of the depositor who deposit is recorded for.
     */
    function deposit(uint256 amount, address depositor) external;

    /**
     * @notice Withdraws tokens from the contract to the owner's address.
     * @param depositor The address of the depositor whose tokens are to be withdrawn.
     * @return The amount of tokens withdrawn.
     */
    function withdraw(address depositor) external returns (uint256);

    /**
     * @notice Returns the locked token balance of a depositor.
     * @param depositor The address of the depositor.
     * @return The amount of tokens locked by the depositor.
     */
    function balancesLocked(address depositor) external view returns (uint256);
}
