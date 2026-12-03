// SPDX-License-Identifier: Apache-2.0.
pragma solidity ^0.8.24;
import {ILiquidityProvider} from "../interfaces/ILiquidityProvider.sol";
interface IInvestmentManager {
  event OperatorRegistered(address indexed operator);
  event OperatorRemoved(address indexed operator);
  event ProviderAdded(address indexed provider);
  event ProviderRemoved(address indexed provider);
  event AssetPoolsEnabled(address indexed provider, address[] assets);
  event AssetPoolsDisabled(address indexed provider, address[] assets);
  event MinimumReserveRatioUpdated(uint256 minimumReserveRatio);
  event InvestmentReserveRatioUpdated(uint256 investmentReserveRatio);

  // Getters
  function minimumReserveRatio() external view returns (uint256);
  function investmentReserveRatio() external view returns (uint256);
  function isInitialized() external view returns (bool);
  function isOperator(address operator) external view returns (bool);
  function providerIndexPlusOne(
    address providerAddress
  ) external view returns (uint);
  function providers() external view returns (address[] memory);
  function providerByIndex(uint256 index) external view returns (address);
  function isAssetPoolEnabled(
    address providerAddress,
    address asset
  ) external view returns (bool);
  function getRemainingBalance(address asset) external view returns (uint256);
  function supportedAssets(
    address providerAddress
  ) external view returns (address[] memory);
  function setSwapPriceCheckAmountForProvider(
    address providerAddress,
    address asset,
    uint256 amount
  ) external;
  function getSwapPriceCheckAmount(
    address providerAddress,
    address asset
  ) external view returns (uint256);
  function setAssetSwapSlippageForProvider(address providerAddress,
    address asset,
    uint256 slippage) external;
  function getAssetSwapSlippage(
    address providerAddress,
    address asset
  ) external view returns (uint256);
  function canDirectlyWithdraw(
    address providerAddress,
    address asset
  ) external view returns (bool);
  function getWithdrawalData(
    address providerAddress,
    address asset
  ) external view returns (ILiquidityProvider.WithdrawalData memory);
  function getAssetBalance(
    address providerAddress,
    address asset
  ) external view returns (uint256);
  function getTotalAssetBalance(
    address asset
  ) external view returns (uint256 totalBalance);
  function getEarnings(
    address providerAddress,
    address asset
  ) external view returns (uint256);
  function supportsEmergencyWithdraw(
    address providerAddress,
    address asset
  ) external view returns (bool);
  function supportsEarnings(
    address providerAddress,
    address asset
  ) external view returns (bool);

  // Setters
  function investmentManagerInit(
    address operator,
    uint256 _minimumReserveRatio,
    uint256 _investmentReserveRatio
  ) external;
  function registerOperator(address operator) external;
  function unregisterOperator(address operator) external;
  function updateMinimumReserveRatio(uint256 _minimumReserveRatio) external;
  function updateInvestmentReserveRatio(
    uint256 _investmentReserveRatio
  ) external;
  function addProvider(address providerAddress, bytes[] memory params) external;
  function removeProvider(address providerAddress) external;
  function enableAssetPoolsForProvider(
    address providerAddress,
    address[] memory assets
  ) external;
  function disableAssetPoolsForProvider(
    address providerAddress,
    address[] memory assets
  ) external;
  function invest(
    address providerAddress,
    address asset,
    uint256 amount
  ) external;
  function prepareWithdrawal(
    address providerAddress,
    address asset,
    uint256 amount
  ) external;
  function finishWithdrawal(address providerAddress, address asset) external;
  function directlyWithdraw(
    address providerAddress,
    address asset,
    uint256 amount
  ) external;
  function emergencyWithdraw(
    address providerAddress,
    address asset,
    uint256 amount
  ) external;
  function reinvest(
    address providerAddress,
    address asset,
    uint256 amount
  ) external;
  function reinvestAllEarnings(address providerAddress, address asset) external;
  function rebalance(address providerAddress, address asset) external;
}
