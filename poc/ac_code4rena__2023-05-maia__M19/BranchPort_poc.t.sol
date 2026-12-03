// SPDX-License-Identifier: MIT
// sample_id: ac_code4rena/2023-05-maia__M19
// Bug: UniswapV3Staker.restakeToken passes isNotRestake=true to _unstakeToken, so _unstakeToken still requires msg.sender == owner
// even after the incentive endTime, blocking the intended permissionless restake.
// Test: After a staked position's incentive ends, a non-owner calls restakeToken(tokenId) and it reverts with NotCalledByOwner().
pragma solidity ^0.8.18;

import "forge-std/Test.sol";
import {
    UniswapV3Staker,
    IUniswapV3Staker,
    IUniswapV3Factory,
    IUniswapV3Pool,
    INonfungiblePositionManager,
    IUniswapV3GaugeFactory,
    bHermesBoost,
    PoolAddress
} from "../../contracts/code4rena/2023-05-maia/M19_BranchPort/UniswapV3Staker.sol";

contract MockHermes {
    function transferFrom(address, address, uint256) external pure returns (bool) {
        return true;
    }
}

contract MockUniswapV3Factory {
    address public pool;

    constructor(address _pool) {
        pool = _pool;
    }

    function getPool(address, address, uint24) external view returns (address) {
        return pool;
    }
}

contract MockUniswapV3Pool {
    function snapshotCumulativesInside(int24, int24) external pure returns (int56, uint160, uint32) {
        return (0, uint160(1 << 128), 0);
    }
}

contract MockPositionManager {
    function positions(uint256)
        external
        pure
        returns (
            uint96 nonce,
            address operator,
            address token0,
            address token1,
            uint24 fee,
            int24 tickLower,
            int24 tickUpper,
            uint128 liquidity,
            uint256 feeGrowthInside0LastX128,
            uint256 feeGrowthInside1LastX128,
            uint128 tokensOwed0,
            uint128 tokensOwed1
        )
    {
        return (0, address(0), address(0x1), address(0x2), 3000, -100, 100, 1000, 0, 0, 0, 0);
    }
}

contract MockGauge {
    function multiRewardsDepot() external pure returns (address) {
        return address(0);
    }

    function minimumWidth() external pure returns (uint24) {
        return 0;
    }

    function attachUser(address) external {}

    function detachUser(address) external {}
}

contract MockGaugeFactory {
    mapping(address => address) public strategyGauges;

    function setGauge(address pool, address gauge) external {
        strategyGauges[pool] = gauge;
    }
}

contract MockHermesBoost {
    function isUserGauge(address, address) external pure returns (bool) {
        return false;
    }
}

contract BranchPort_poc is Test {
    UniswapV3Staker staker;
    MockUniswapV3Pool pool;
    MockPositionManager npm;

    address owner = makeAddr("owner");
    address keeper = makeAddr("keeper");

    uint96 constant EPOCH_2 = uint96(2 weeks + 12 hours);
    uint96 constant EPOCH_3 = uint96(3 weeks + 12 hours);

    function setUp() public {
        vm.warp(1 weeks + 12 hours + 1);

        MockHermes hermes = new MockHermes();
        MockUniswapV3Pool poolImpl = new MockUniswapV3Pool();
        MockUniswapV3Factory factory = new MockUniswapV3Factory(address(poolImpl));
        address computedPool = PoolAddress.computeAddress(
            address(factory), PoolAddress.getPoolKey(address(0x1), address(0x2), 3000)
        );
        vm.etch(computedPool, address(poolImpl).code);
        pool = MockUniswapV3Pool(computedPool);
        npm = new MockPositionManager();
        MockGauge gauge = new MockGauge();
        MockGaugeFactory gaugeFactory = new MockGaugeFactory();
        gaugeFactory.setGauge(address(pool), address(gauge));
        MockHermesBoost boost = new MockHermesBoost();

        staker = new UniswapV3Staker(
            IUniswapV3Factory(address(factory)),
            INonfungiblePositionManager(address(npm)),
            IUniswapV3GaugeFactory(address(gaugeFactory)),
            bHermesBoost(address(boost)),
            4 weeks,
            address(0x999),
            address(hermes)
        );

        // Register gauge for pool, then create incentives for EPOCH_2 and EPOCH_3
        staker.updateGauges(IUniswapV3Pool(address(pool)));
        staker.createIncentive(IUniswapV3Staker.IncentiveKey({pool: IUniswapV3Pool(address(pool)), startTime: EPOCH_2}), 100e18);
        staker.createIncentive(IUniswapV3Staker.IncentiveKey({pool: IUniswapV3Pool(address(pool)), startTime: EPOCH_3}), 100e18);

        // Warp into EPOCH_2 and deposit/stake tokenId 1 as owner
        vm.warp(EPOCH_2 + 1);
        vm.prank(address(npm));
        staker.onERC721Received(owner, owner, 1, "");
    }

    function test_restakeToken_blockedForNonOwnerAfterEndTime() public {
        // Warp past EPOCH_2 endTime (into EPOCH_3)
        vm.warp(EPOCH_3 + 1);

        // Anyone should be able to restake after endTime, but isNotRestake=true causes NotCalledByOwner()
        vm.prank(keeper);
        vm.expectRevert(IUniswapV3Staker.NotCalledByOwner.selector);
        staker.restakeToken(1);
    }
}
