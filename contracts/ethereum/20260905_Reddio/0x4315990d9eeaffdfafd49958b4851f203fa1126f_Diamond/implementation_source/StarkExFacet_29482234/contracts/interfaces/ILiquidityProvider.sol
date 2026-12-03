// SPDX-License-Identifier: Apache-2.0.
pragma solidity ^0.8.24;

interface ILiquidityProvider {
  struct WithdrawalData {
    uint256 preparingAmount;
    uint256 preparedAmount;
  }
  event Invested(
    address indexed liquidity,
    address indexed asset,
    uint256 amount
  );
  event WithdrawalPrepared(
    address indexed liquidity,
    address indexed asset,
    uint256 amount
  );
  event WithdrawalFinished(
    address indexed liquidity,
    address indexed asset,
    uint256 amount
  );
  event Withdrawed(
    address indexed liquidity,
    address indexed asset,
    uint256 amount
  );

  function isInitialized() external view returns (bool);

  function lidoLocatorAddress() external view returns (address);

  function initialize(bytes[] memory params) external;

  function supportedAssets() external view returns (address[] memory);

  function setAssetSwapSlippage(address asset, uint256 slippage) external;

  function getAssetSwapSlippage(address asset) external pure returns (uint256);

  function setSwapPriceCheckAmount(address asset, uint256 amount) external;

  function getSwapPriceCheckAmount(address asset) external pure returns (uint256);

  function canDirectlyWithdraw(address asset) external view returns (bool);

  // NATIVE_ETH_ADDRESS = 0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE;

  function getWithdrawalData(address asset)
    external
    view
    returns (WithdrawalData memory);

  function getAssetBalance(address asset) external view returns (uint256);

  function invest(address asset, uint256 amount) external payable;

  // Some liquidity pools require prepareWithdrawal before withdrawing funds.
  function prepareWithdrawal(address asset, uint256 amount) external;

  function finishWithdrawal(address asset) external;

  function directlyWithdraw(address asset, uint256 amount) external;

  function supportsEmergencyWithdraw(address asset)
    external
    pure
    returns (bool);

  function emergencyWithdraw(address asset, uint256 amount) external;

  // Only supported in some liquidity pools
  event Reinvest(address indexed investor, address asset, uint256 amount);

  function getEarnings(address asset) external view returns (uint256);

  function supportsEarnings(address asset) external pure returns (bool);

  function reinvest(address asset, uint256 amount) external;

  function reinvestAllEarnings(address asset) external;
}
