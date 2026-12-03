// SPDX-License-Identifier: MIT
// sample_id: ac_code4rena/2021-09-yaxis__M13
// Bug: Claimed missing manager.allowedVaults(_vault) check in Controller.addStrategy and Controller.removeStrategy.
// Test: Calls addStrategy and removeStrategy as strategist for an unallowed vault; both revert with "!_vault", showing the copied source is already patched.
pragma solidity ^0.8.0;

import "forge-std/Test.sol";

interface IControllerM13 {
    function addStrategy(address _vault, address _strategy, uint256 _cap, uint256 _timeout) external;
    function removeStrategy(address _vault, address _strategy, uint256 _timeout) external;
}

contract MockManager {
    address public strategist;
    address public harvester;
    mapping(address => bool) public allowedVaults;
    mapping(address => bool) public allowedStrategies;

    constructor(address _strategist, address _harvester) {
        strategist = _strategist;
        harvester = _harvester;
    }

    function halted() external pure returns (bool) {
        return false;
    }

    function setAllowedStrategy(address s, bool ok) external {
        allowedStrategies[s] = ok;
    }
}

contract Controller_poc is Test {
    IControllerM13 controller;
    MockManager manager;
    address strategist = address(0x575A);
    address unallowedVault = address(0xBAD1);
    address strategy = address(0x57A7);

    function setUp() public {
        manager = new MockManager(strategist, address(0x1234));
        manager.setAllowedStrategy(strategy, true);
        controller = IControllerM13(
            deployCode("M13_Controller.sol:Controller", abi.encode(address(manager)))
        );
    }

    function test_addStrategy_removeStrategy_alreadyProtected() public {
        assertFalse(manager.allowedVaults(unallowedVault));

        vm.prank(strategist);
        vm.expectRevert(bytes("!_vault"));
        controller.addStrategy(unallowedVault, strategy, 100e18, 0);

        vm.prank(strategist);
        vm.expectRevert(bytes("!_vault"));
        controller.removeStrategy(unallowedVault, strategy, 0);
    }
}
