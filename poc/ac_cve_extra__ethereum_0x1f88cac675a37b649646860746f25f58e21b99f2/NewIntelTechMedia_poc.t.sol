// SPDX-License-Identifier: MIT
// sample_id: ac_cve_extra/ethereum@0x1f88cac675a37b649646860746f25f58e21b99f2
// Bug: Label: NewIntelTechMedia(address) sets owner = _owner. The contract is also named NewIntelTechMedia, so under solc 0.4.25 this is the constructor, not a callable function.
// Test: checks whether an attacker can call NewIntelTechMedia(address) after deployment (it cannot: no such selector at runtime) and that owner stays the deployer.
// Written by researchx-executor (no external LLM worker).
pragma solidity ^0.8.13;

import "forge-std/Test.sol";

contract NewIntelTechMedia_poc is Test {
    address deployer = address(0xD0D0);
    address attacker = address(0xBAD);
    address victim = address(0xBEEF);
    address t;

    function _call(address who, bytes memory data) internal returns (bool ok, bytes memory ret) {
        vm.prank(who);
        (ok, ret) = t.call(data);
    }
    function _u(bytes memory data) internal view returns (uint256) {
        (bool ok, bytes memory r) = t.staticcall(data); require(ok, "view failed"); return abi.decode(r, (uint256));
    }
    function _a(bytes memory data) internal view returns (address) {
        (bool ok, bytes memory r) = t.staticcall(data); require(ok, "view failed"); return abi.decode(r, (address));
    }

    function setUp() public {
        vm.deal(deployer, 100 ether); vm.deal(victim, 100 ether); vm.deal(attacker, 1 ether);
        vm.prank(deployer);
        t = deployCode("NewIntelTechMedia.sol:NewIntelTechMedia",abi.encode(address(0xD0D0)));

    }

    function test_NewIntelTechMedia_notCallableAfterDeploy() public {
        (bool ok,) = _call(attacker, abi.encodeWithSignature("NewIntelTechMedia(address)", attacker));
        assertFalse(ok, "constructor-named function is not in runtime code");
        assertEq(_a(abi.encodeWithSignature("owner()")), deployer);
    }
}
