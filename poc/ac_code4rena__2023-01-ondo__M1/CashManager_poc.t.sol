// SPDX-License-Identifier: MIT
// sample_id: ac_code4rena/2023-01-ondo__M1
// Bug: CashManager.completeRedemptions always KYC-checks redeemers and refundees.
// Test shows: once a user's KYC is revoked after requesting redemption, the admin cannot redeem or refund them (reverts with KYCCheckFailed).
pragma solidity ^0.8.16;

import "forge-std/Test.sol";
import "../../contracts/code4rena/2023-01-ondo/M1_CashManager.sol";

contract MockCollateral {
    uint8 public decimals = 6;
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    function mint(address to, uint256 amount) external {
        balanceOf[to] += amount;
    }

    function approve(address spender, uint256 amount) external returns (bool) {
        allowance[msg.sender][spender] = amount;
        return true;
    }

    function transferFrom(address from, address to, uint256 amount) external returns (bool) {
        require(allowance[from][msg.sender] >= amount, "allowance");
        require(balanceOf[from] >= amount, "balance");
        allowance[from][msg.sender] -= amount;
        balanceOf[from] -= amount;
        balanceOf[to] += amount;
        return true;
    }
}

contract MockCash {
    uint8 public decimals = 18;
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    function mint(address to, uint256 amount) external {
        balanceOf[to] += amount;
    }

    function approve(address spender, uint256 amount) external returns (bool) {
        allowance[msg.sender][spender] = amount;
        return true;
    }

    function burnFrom(address account, uint256 amount) external {
        require(allowance[account][msg.sender] >= amount, "allowance");
        require(balanceOf[account] >= amount, "balance");
        allowance[account][msg.sender] -= amount;
        balanceOf[account] -= amount;
    }
}

contract MockKYCRegistry is IKYCRegistry {
    mapping(uint256 => mapping(address => bool)) public kyc;

    function setKYC(uint256 group, address account, bool status) external {
        kyc[group][account] = status;
    }

    function getKYCStatus(uint256 kycRequirementGroup, address account) external view override returns (bool) {
        return kyc[kycRequirementGroup][account];
    }
}

contract CashManager_poc is Test {
    CashManager public cm;
    MockCollateral public collateral;
    MockCash public cash;
    MockKYCRegistry public kycRegistry;

    address public admin = address(0xA1);
    address public pauser = address(0xA2);
    address public assetRecipient = address(0xA3);
    address public assetSender = address(0xA4);
    address public feeRecipient = address(0xA5);
    address public user = address(0xB1);

    uint256 constant KYC_GROUP = 1;
    uint256 constant EPOCH_DURATION = 1 days;

    function setUp() public {
        collateral = new MockCollateral();
        cash = new MockCash();
        kycRegistry = new MockKYCRegistry();

        cm = new CashManager(
            address(collateral),
            address(cash),
            admin,
            pauser,
            assetRecipient,
            assetSender,
            feeRecipient,
            1_000_000e6,
            1_000_000e18,
            EPOCH_DURATION,
            address(kycRegistry),
            KYC_GROUP
        );

        kycRegistry.setKYC(KYC_GROUP, user, true);
        cash.mint(user, 100e18);
        vm.prank(user);
        cash.approve(address(cm), 100e18);

        collateral.mint(assetSender, 100e6);
        vm.prank(assetSender);
        collateral.approve(address(cm), 100e6);
    }

    function test_completeRedemptions_sanctionedUserLocked() public {
        // User requests redemption while KYC'd in epoch 0
        vm.prank(user);
        cm.requestRedemption(100e18);

        // Advance to next epoch so epoch 0 can be serviced
        vm.warp(block.timestamp + EPOCH_DURATION);

        // User loses KYC status (e.g., sanctioned) before redemption is completed
        kycRegistry.setKYC(KYC_GROUP, user, false);

        address[] memory redeemers = new address[](1);
        redeemers[0] = user;
        address[] memory empty = new address[](0);

        // Admin cannot complete redemption for the user
        vm.prank(admin);
        vm.expectRevert(bytes4(keccak256("KYCCheckFailed()")));
        cm.completeRedemptions(redeemers, empty, 100e6, 0, 0);

        // Admin cannot even refund the user's burned CASH
        vm.prank(admin);
        vm.expectRevert(bytes4(keccak256("KYCCheckFailed()")));
        cm.completeRedemptions(empty, redeemers, 0, 0, 0);
    }
}
