// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import { IERC20 } from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

import { CheckoutPoolInterface } from "../interfaces/CheckoutPoolInterface.sol";
import {
    Create2ForwarderInterface
} from "../interfaces/Create2ForwarderInterface.sol";
import {
    Create2ForwarderEventsAndErrors
} from "../interfaces/Create2ForwarderEventsAndErrors.sol";
import { WETH9Interface } from "../interfaces/WETH9Interface.sol";
import {
    CheckoutParams,
    CheckoutState
} from "../interfaces/CheckoutPoolInterface.sol";
import { GuardianRescuable } from "../utils/GuardianRescuable.sol";
import { Create2ForwarderProxy } from "./Create2ForwarderProxy.sol";

/**
 * @title Create2ForwarderImpl
 * @author Fun.xyz
 *
 * @notice A forwarder contract (a.k.a. “deposit address”) for the Checkout Pools protocol.
 *
 *  See Create2ForwarderFactory and Create2ForwarderProxy for more info.
 */
contract Create2ForwarderImpl is
    GuardianRescuable,
    Create2ForwarderInterface,
    Create2ForwarderEventsAndErrors
{
    // TODO: TBD what guardian functionality is appropriate.
    address public immutable GUARDIAN;
    WETH9Interface public immutable WRAPPED_NATIVE_TOKEN;
    CheckoutPoolInterface public immutable CHECKOUT_POOL;

    bool internal _FORWARDED_;

    receive() external payable {}

    /**
     * @notice Implementation constructor.
     *
     *  Sets immutable values that are the same across all deployed proxies.
     */
    constructor(
        address initialGuardian,
        WETH9Interface wrappedNativeToken,
        CheckoutPoolInterface checkoutPool
    ) {
        GUARDIAN = initialGuardian;
        WRAPPED_NATIVE_TOKEN = wrappedNativeToken;
        CHECKOUT_POOL = checkoutPool;
    }

    function guardian() public override returns (address) {
        return GUARDIAN;
    }

    /**
     * @notice Forward deposited funds to the CheckoutPool contract.
     */
    function forward() external {
        // Forward at most once.
        if (_FORWARDED_) {
            revert AlreadyForwarded();
        }
        _FORWARDED_ = true;

        // Read checkout state from proxy immutable configuration.
        CheckoutState memory checkout = Create2ForwarderProxy(payable(this))
            .getCheckout();
        IERC20 heldAsset = checkout.heldAsset;
        uint256 minSourceAmount = checkout.heldAmount;

        // Get native value.
        uint256 value = address(this).balance;

        // Convert any native value to wrapped native token.
        if (value != 0) {
            // Note: Intentionally not sanity checking that ERC20 == WRAPPED_NATIVE_TOKEN
            //       since that's of little help at this point, if the contract is misconfigured.
            WRAPPED_NATIVE_TOKEN.deposit{ value: value }();
        }

        // Get actual held amount.
        uint256 actualHeldAmount = heldAsset.balanceOf(address(this));

        // Validate and possibly overwrite the source amount.
        if (actualHeldAmount < minSourceAmount) {
            revert Underfunded(actualHeldAmount, minSourceAmount);
        } else if (actualHeldAmount > minSourceAmount) {
            checkout.heldAmount = actualHeldAmount;
        }

        // Make external ERC-20 approval.
        // Note: This is not optional.
        // Note: Intentionally not using SafeERC20 safeIncreaseAllowance() or forceApprove().
        heldAsset.approve(address(CHECKOUT_POOL), type(uint256).max);

        // Make the external call, reverting on failure.
        try CHECKOUT_POOL.deposit(checkout) {} catch (bytes memory errorData) {
            revert ForwardError(errorData);
        }
    }
}
