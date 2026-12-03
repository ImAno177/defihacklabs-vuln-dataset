// SPDX-License-Identifier: MIT
// sample_id: ac_code4rena/2023-07-lens__M4
// Bug: FollowNFT.removeFollower and FollowNFT.burn do not check if LensHub is paused.
// Test: Shows that while LensHub is paused, a user can unfollow via removeFollower() or burn() on FollowNFT.
pragma solidity ^0.8.19;

import "forge-std/Test.sol";
import "../../contracts/code4rena/2023-07-lens/M4_FollowNFT/FollowNFT.sol";

contract MockHub {
    mapping(uint256 => address) internal _owners;
    bool public paused;

    function setPaused(bool _paused) external {
        paused = _paused;
    }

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

    function test_removeFollower_unfollowsWhileHubPaused() public {
        vm.prank(address(hub));
        uint256 tokenId = followNFT.follow(ALICE_PROFILE, alice, 0);
        assertTrue(followNFT.isFollowing(ALICE_PROFILE));

        vm.prank(alice);
        followNFT.wrap(tokenId);

        // Pause LensHub
        hub.setPaused(true);
        assertTrue(hub.paused());

        // Alice can still unfollow via removeFollower while hub is paused
        vm.prank(alice);
        followNFT.removeFollower(tokenId);

        assertFalse(followNFT.isFollowing(ALICE_PROFILE));
        assertEq(followNFT.getFollowerCount(), 0);
    }

    function test_burn_unfollowsWhileHubPaused() public {
        vm.prank(address(hub));
        uint256 tokenId = followNFT.follow(BOB_PROFILE, bob, 0);
        assertTrue(followNFT.isFollowing(BOB_PROFILE));

        vm.prank(bob);
        followNFT.wrap(tokenId);

        // Pause LensHub
        hub.setPaused(true);
        assertTrue(hub.paused());

        // Bob can still unfollow via burn while hub is paused
        vm.prank(bob);
        followNFT.burn(tokenId);

        assertFalse(followNFT.isFollowing(BOB_PROFILE));
        assertEq(followNFT.getFollowerCount(), 0);
    }
}
