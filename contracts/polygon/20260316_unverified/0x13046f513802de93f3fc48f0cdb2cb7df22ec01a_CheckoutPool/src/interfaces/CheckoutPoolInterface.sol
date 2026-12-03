// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import {
    UserOperation
} from "@account-abstraction/contracts/interfaces/UserOperation.sol";
import { IERC20 } from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

// TODO: Get rid of this extra struct if it's not needed.
/// @dev Immutable parameters of a checkout account.
struct CheckoutParams {
    bytes32 userOpHash;
    IERC20 targetAsset;
    uint96 targetChainId;
    uint128 targetAmount;
    uint128 expiration;
}

/// @dev State of a checkout account.
struct CheckoutState {
    CheckoutParams params;
    IERC20 heldAsset;
    uint256 heldAmount;
}

struct SwapParams {
    address target;
    address spender;
    bytes callData;
    IERC20 receivedAsset;
}

struct BridgeParams {
    address target;
    address spender;
    bytes callData;
    IERC20 bridgeReceivedAsset;
    uint256 minBridgeReceivedAmount;
}

interface CheckoutPoolInterface {
    function deposit(CheckoutState calldata checkoutState) external;

    function swap(
        address depositAddress,
        SwapParams calldata swapParams
    ) external;

    function bridge(
        address depositAddress,
        BridgeParams calldata bridgeParams
    ) external;

    function execute(
        address depositAddress,
        uint256 executionAmount,
        UserOperation[] calldata ops // length-1 array (gas optimization)
    ) external;

    function checkoutExists(
        address depositAddress
    ) external view returns (bool);

    function getCheckout(
        address depositAddress
    ) external view returns (CheckoutState memory);

    function getCheckoutOrZero(
        address depositAddress
    ) external view returns (CheckoutState memory);
}
