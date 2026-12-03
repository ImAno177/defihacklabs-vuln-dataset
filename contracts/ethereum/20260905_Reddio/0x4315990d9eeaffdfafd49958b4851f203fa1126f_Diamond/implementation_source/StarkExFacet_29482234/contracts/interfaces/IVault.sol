// SPDX-License-Identifier: Apache-2.0.
pragma solidity ^0.8.24;

interface IVault {
  struct VtokenInfo {
    uint256 id;
    address owner;
  }

  event EthVTokenCreated(address indexed vTokenAddress);
  event Erc20VTokenCreated(
    address indexed erc20Address,
    address indexed vTokenAddress
  );
  event EthDeposited(
    address indexed sender,
    uint256 amount
  );
  event Erc20Deposited(
    address sender,
    address indexed erc20Address,
    uint256 amount
  );
  event EthWithdrawn(address indexed receiver, uint256 amount);
  event Erc20Withdrawn(
    address erc20Address,
    address indexed receiver,
    uint256 amount
  );

  // Getters
  function NATIVE_ETH_ADDRESS() external view returns (address);
  function registerHelperAddress() external view returns (address);
  function registerProxyAddress() external view returns (address);
  function ethVTokenAddress() external view returns (address);
  function vTokenFromErc20(
    address erc20Address
  ) external view returns (address);
  function erc20FromVToken(
    address vTokenAddress
  ) external view returns (address);


  function getEthPerVToken() external view returns (uint256);
  function _getEthPerVTokenDuringDeposit(
    uint256 depositAmount
  ) external view returns (uint256);
  function getErc20PerVToken(
    address erc20Address
  ) external view returns (uint256);
  function vTokenToEthAmount(
    uint256 vTokenAmount
  ) external view returns (uint256);
  function ethToVtokenAmount(uint256 ethAmount) external view returns (uint256);
  function ethToVtokenAmountDuringDeposit(
    uint256 ethAmount
  ) external view returns (uint256);
  function vTokenToErc20Amount(
    address erc20Adress,
    uint256 vTokenAmount
  ) external view returns (uint256);
  function erc20ToVTokenAmount(
    address erc20Address,
    uint256 erc20Amount
  ) external view returns (uint256);
  function getErc20AssetInfo(
    address tokenAddress
  ) external pure returns (bytes memory);
  function getErc20AssetType(
    address tokenAddress,
    uint256 quantum
  ) external pure returns (uint256);
  function extractContractAddressFromAssetInfo(
    bytes memory assetInfo
  ) external pure returns (address);

  function registerEth() external;
  function registerErc20(address erc20Address) external;
  function depositEth() external payable;
  function depositErc20(
    address erc20Address,
    uint256 erc20Amount
  ) external;
  // function manualWithdraw(address vTokenAddress, uint256 vTokenAmount) external;
}
