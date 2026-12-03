// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import {
    IPaymaster
} from "@account-abstraction/contracts/interfaces/IPaymaster.sol";
import { IERC20 } from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

interface CheckoutPoolEventsAndErrors {
    error CheckoutDoesNotExist();
    error CheckoutExpired();
    error SwapTargetNotAllowed(address target);
    error SwapDidNotSpendExactAmount(uint256 remainingAllowance);
    error SwapReverted(bytes errorData);
    error BridgeChainIdNotAllowed(uint256 chainId);
    error BridgeTargetNotAllowed(address target);
    error BridgeAlreadyOnTargetChain();
    error BridgeDidNotSpendExactAmount(uint256 remainingAllowance);
    error BridgeReverted(bytes errorData);
    error ExecuteInvalidOpsLength();
    error ExecuteChainNotReady(uint256 chainId);
    error ExecuteAssetNotReady(IERC20 heldAsset);
    error ExecuteInvalidAmount(uint256 executionAmount);
    error ExecuteInsufficientExcessBalance(
        uint256 oldExcessAmount,
        uint256 executionAmount,
        uint256 heldAmount
    );
    error ExecuteInvalidUserOp(bytes32 calculatedUserOpHash);
    error ExecuteUserOpReverted(IPaymaster.PostOpMode userOpMode);

    event UpdatedAllowedSwapTarget(address indexed target, bool isAllowed);
    event UpdatedAllowedBridgeTarget(address indexed target, bool isAllowed);
    event UpdatedAllowedChainIds(uint256 indexed chainId, bool isAllowed);

    event ExcessAdded(IERC20 indexed asset, uint256 amount);
    event ExcessRemoved(IERC20 indexed asset, uint256 amount);

    // TODO: Explain why additional parameters are not needed here.
    event Deposited(
        address indexed depositAddress,
        IERC20 receivedAsset,
        uint256 receivedAmount
    );

    event Bridged(
        address indexed depositAddress,
        address indexed targetChainDepositAddress,
        address indexed bridgeTarget,
        IERC20 receivedAsset,
        uint256 minReceivedAmount
    );

    event Swapped(
        address indexed depositAddress,
        address indexed swapTarget,
        IERC20 receivedAsset,
        uint256 receivedAmount
    );

    event Executed(address indexed depositAddress, uint256 executionAmount);
}
