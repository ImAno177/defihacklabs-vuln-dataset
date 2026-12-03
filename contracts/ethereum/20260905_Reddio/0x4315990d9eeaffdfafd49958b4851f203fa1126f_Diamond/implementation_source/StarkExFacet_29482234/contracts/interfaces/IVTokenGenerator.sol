// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.24;

interface IVTokenGenerator {
  event TokenCreated(address tokenAddress);
  function createToken(
    string memory name,
    string memory symbol,
    uint8 decimals
  ) external returns (address);
}
