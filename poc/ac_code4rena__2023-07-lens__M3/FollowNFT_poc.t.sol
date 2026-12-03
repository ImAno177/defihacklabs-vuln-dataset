// SPDX-License-Identifier: MIT
// sample_id: ac_code4rena/2023-07-lens__M3
// Bug: FollowNFT.unfollow requires FollowNFT ownership or approval even when the user followed via approveFollow.
// Test: Shows that a profile (profileId=2) that followed using approveFollow on a wrapped token owned by Alice cannot unfollow.
pragma solidity ^0.8.19;

import "forge-std/Test.sol";
import "../../contracts/code4rena/2023-07-lens/M3_FollowNFT/FollowNFT.sol";

contract MockHub {
    mapping(uint256 => address) internal _owners;

    function setOwner(uint256 profileId, address owner) external {
        _owners[profileId] = owner;
    }

    function ownerOf(uint256 profileId) external view returns (address) {
        return _owners[profileId];
    }

    function exists(uint256 profileId) external view returns (bool) {
        return _owners[profileId] != address(0);
    }

    function emitUnfollowedEvent(uint256, uint256) external {}
}

contract SimpleProxy {
    address internal immutable _impl;

    constructor(address impl) {
        _impl = impl;
    }

    fallback() external payable {
        address impl = _impl;
        assembly {
            calldatacopy(0, 0, calldatasize())
            let result := delegatecall(gas(), impl, 0, calldatasize(), 0, 0)
            returndatacopy(0, 0, returndatasize())
            switch result
            case 0 { revert(0, returndatasize()) }
            default { return(0, returndatasize()) }
        }
    }
}

contract FollowNFT_poc is Test {
    MockHub hub;
    FollowNFT followNFT;

    address alice = address(0xA11CE);
    address bob = address(0xB0B);

    uint256 constant FOLLOWED_PROFILE = 100;
    uint256 constant ALICE_PROFILE = 1;
    uint256 constant BOB_PROFILE = 2;

    function setUp() public {
        hub = new MockHub();
        hub.setOwner(FOLLOWED_PROFILE, address(this));
        hub.setOwner(ALICE_PROFILE, alice);
        hub.setOwner(BOB_PROFILE, bob);

        FollowNFT impl = new FollowNFT(address(hub));
        SimpleProxy proxy = new SimpleProxy(address(impl));
        followNFT = FollowNFT(address(proxy));
        followNFT.initialize(FOLLOWED_PROFILE);
    }

    function test_unfollow_revertsForApproveFollowUser() public {
        // 1. Alice follows profile 100, minting followTokenId = 1
        vm.prank(address(hub));
        uint256 tokenId = followNFT.follow(ALICE_PROFILE, alice, 0);
        assertEq(tokenId, 1);

        // 2. Alice wraps followTokenId = 1 and approves Bob's profile to follow with it
        vm.startPrank(alice);
        followNFT.wrap(tokenId);
        followNFT.approveFollow(BOB_PROFILE, tokenId);
        vm.stopPrank();

        // 3. Bob follows using the approveFollow permission (Alice still owns the wrapped token)
        vm.prank(address(hub));
        followNFT.follow(BOB_PROFILE, bob, tokenId);
        assertTrue(followNFT.isFollowing(BOB_PROFILE));
        assertEq(followNFT.ownerOf(tokenId), alice);

        // 4. Bob tries to unfollow, but unfollow reverts with DoesNotHavePermissions because Alice owns the token
        vm.prank(address(hub));
        vm.expectRevert(IFollowNFT.DoesNotHavePermissions.selector);
        followNFT.unfollow(BOB_PROFILE, bob);

        // Bob is stuck following
        assertTrue(followNFT.isFollowing(BOB_PROFILE));
    }
}
