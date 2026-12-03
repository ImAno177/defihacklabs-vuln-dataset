// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/**
 * @title IPoolLibrary
 */
interface IPoolLibrary {
    /// @dev Error thrown when the pool ID is invalid
    error InvalidPoolId(uint256 poolId);

    /// @dev Error thrown when the input data is invalid
    error InvalidInput();

    /**
     * @notice Event emitted when a new pool is added.
     * @param poolId The ID of the added pool.
     * @param mainPool The address of the main pool.
     */
    event PoolAdded(uint256 indexed poolId, address indexed mainPool);

    /**
     * @notice Event emitted when a pool is updated.
     * @param poolId The ID of the updated pool.
     * @param mainPool The address of the main pool.
     */
    event PoolUpdated(uint256 indexed poolId, address indexed mainPool);

    /**
     * @notice Structure to hold pool data.
     * @param mainPool The address of the main pool.
     * @param token0Pool The address of the token0 pool.
     * @param token1Pool The address of the token1 pool.
     * @param chainlinkDataFeed The address of the Chainlink data feed.
     * @param chainlinkTimeInterval The time interval for Chainlink data feed updates.
     */
    struct PoolData {
        address mainPool;
        address token0Pool;
        address token1Pool;
        address chainlinkDataFeed;
        uint256 chainlinkTimeInterval;
    }

    /**
     * @notice Adds a new pool with the given PoolData.
     * @param poolData The PoolData to be added.
     */
    function addPool(PoolData memory poolData) external;

    /**
     * @notice Updates the PoolData for a given pool ID.
     * @param poolId The ID of the pool to be updated.
     * @param poolData The new PoolData.
     */
    function updatePool(uint256 poolId, PoolData memory poolData) external;

    /**
     * @notice Returns the total number of pools added.
     * @return The total number of pools.
     */
    function poolsCount() external view returns (uint256);

    /**
     * @notice Retrieves the PoolData for a given pool ID.
     * @param poolId The ID of the pool to retrieve.
     * @return The PoolData associated with the given pool ID.
     */
    function getPoolData(uint256 poolId) external view returns (PoolData memory);
}
