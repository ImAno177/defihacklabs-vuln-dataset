// SPDX-License-Identifier: Apache-2.0.
pragma solidity ^0.8.24;

import {ILiquidityProvider} from "./ILiquidityProvider.sol";

interface IInvestmentManagerDelegated {
  function delegateBySelf(
    address providerAddress,
    bytes memory callData
  ) external returns (bytes memory);
}
