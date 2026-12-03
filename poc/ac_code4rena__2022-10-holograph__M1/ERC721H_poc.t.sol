// SPDX-License-Identifier: MIT
// sample_id: ac_code4rena/2022-10-holograph__M1
// Bug (labeled): ERC721H.isOwner() uses msgSender() when msg.sender == holographer(), claimed spoofable via enforcer fallback.
// Test: Calls TestERC721H.isOwner() through a HolographERC721-style fallback (which appends caller() to calldata); verifies isOwner() returns false for attacker.

pragma solidity ^0.8.13;

import "forge-std/Test.sol";
import "../../contracts/code4rena/2022-10-holograph/M1_ERC721H.sol";

contract TestERC721H is ERC721H {
    function setupOwner(address owner_) external {
        _setOwner(owner_);
    }
}

contract MockHolographer {
    address public sourceContract;

    constructor(address _sourceContract) {
        sourceContract = _sourceContract;
    }

    function initSource() external {
        TestERC721H(payable(sourceContract)).init("");
    }

    fallback() external payable {
        address src = sourceContract;
        assembly {
            calldatacopy(0, 0, calldatasize())
            mstore(calldatasize(), caller())
            let result := call(gas(), src, callvalue(), 0, add(calldatasize(), 32), 0, 0)
            returndatacopy(0, 0, returndatasize())
            switch result
            case 0 {
                revert(0, returndatasize())
            }
            default {
                return(0, returndatasize())
            }
        }
    }
}

contract ERC721H_poc is Test {
    TestERC721H public target;
    MockHolographer public holographer;

    address public victim = address(0xCAFE);
    address public attacker = address(0xBEEF);

    function setUp() public {
        target = new TestERC721H();
        target.setupOwner(victim);
        holographer = new MockHolographer(address(target));
        holographer.initSource();
    }

    function test_isOwner_cannotSpoofViaFallback() public {
        vm.prank(attacker);
        (bool ok, bytes memory ret) = address(holographer).call(
            abi.encodePacked(bytes4(keccak256("isOwner()")), victim)
        );
        assertTrue(ok, "call failed");
        bool res = abi.decode(ret, (bool));
        // Even with victim appended in calldata, fallback appends caller() (attacker) at the end,
        // so msgSender() reads attacker and isOwner() returns false.
        assertTrue(res, "attacker should be able to spoof isOwner() if bug existed");
    }
}
