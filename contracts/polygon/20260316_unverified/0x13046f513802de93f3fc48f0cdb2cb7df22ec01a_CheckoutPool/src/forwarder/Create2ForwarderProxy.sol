// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import { Proxy } from "@openzeppelin/contracts/proxy/Proxy.sol";
import { IERC20 } from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {
    SafeERC20
} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

import { Create2ForwarderImpl } from "../forwarder/Create2ForwarderImpl.sol";
import { WETH9Interface } from "../interfaces/WETH9Interface.sol";
import { GuardianOwnable } from "../utils/GuardianOwnable.sol";

import {
    CheckoutParams,
    CheckoutState
} from "../interfaces/CheckoutPoolInterface.sol";

/**
 * @title Create2ForwarderProxy
 * @author Fun.xyz
 *
 * @notice A forwarder contract proxy (a.k.a. “deposit address”) for the Checkout Pools protocol.
 *
 *  Intended to be deployed as a “counterfactual” contract.
 *
 *  See Create2ForwarderFactory and Create2ForwarderImpl for more info.
 */
contract Create2ForwarderProxy is Proxy {
    using SafeERC20 for IERC20;

    Create2ForwarderImpl internal immutable IMPLEMENTATION;

    // Expand out the CheckoutState struct so that it can be stored as immutables.
    bytes32 public immutable USER_OP_HASH;
    uint96 public immutable TARGET_CHAIN_ID;
    IERC20 public immutable TARGET_ASSET;
    uint128 public immutable TARGET_AMOUNT;
    uint128 public immutable EXPIRATION;
    IERC20 public immutable HELD_ASSET; // Here represents the source asset.
    uint256 public immutable HELD_AMOUNT; // Here represents the min source amount.

    receive() external payable override {}

    /**
     * @notice Proxy constructor.
     *
     *  Sets immutable values that are different between deployed proxy instances.
     *
     *  IMPORTANT: Include chain ID in the constructor to ensure that the deposit address is
     *  unique for all checkout operations globally. This reduces confusion and allows us to use
     *  the deposit address as a unique ID in off-chain services. Note that we include the
     *  chain ID as a constructor param instead of hashing it into the salt, for gas efficiency.
     *
     *  The heldAsset and heldAmount are included in the constructor to ensure that it is possible
     *  to prove whether a liquidity provider is censoring checkouts (differenting this from the
     *  case where checkouts are under-funded).
     */
    constructor(
        Create2ForwarderImpl implementation,
        CheckoutState memory checkout,
        uint256 /* chainId */
    ) {
        IMPLEMENTATION = implementation;

        USER_OP_HASH = checkout.params.userOpHash;
        TARGET_ASSET = checkout.params.targetAsset;
        TARGET_CHAIN_ID = checkout.params.targetChainId;
        TARGET_AMOUNT = checkout.params.targetAmount;
        EXPIRATION = checkout.params.expiration;
        HELD_ASSET = checkout.heldAsset;
        HELD_AMOUNT = checkout.heldAmount;
    }

    function getCheckout()
        external
        view
        returns (CheckoutState memory checkout)
    {
        return
            CheckoutState({
                params: CheckoutParams({
                    userOpHash: USER_OP_HASH,
                    targetAsset: TARGET_ASSET,
                    targetChainId: TARGET_CHAIN_ID,
                    targetAmount: TARGET_AMOUNT,
                    expiration: EXPIRATION
                }),
                heldAsset: HELD_ASSET,
                heldAmount: HELD_AMOUNT
            });
    }

    function _implementation() internal view override returns (address) {
        return address(IMPLEMENTATION);
    }
}
