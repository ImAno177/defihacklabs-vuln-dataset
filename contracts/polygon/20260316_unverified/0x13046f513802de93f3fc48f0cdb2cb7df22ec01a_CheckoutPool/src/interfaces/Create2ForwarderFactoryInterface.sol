// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import { IERC20 } from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

import {
    Create2ForwarderInterface
} from "../interfaces/Create2ForwarderInterface.sol";
import { CheckoutState } from "./CheckoutPoolInterface.sol";

interface Create2ForwarderFactoryInterface {
    function createAndForward(
        CheckoutState calldata checkout,
        bytes32 salt
    ) external returns (Create2ForwarderInterface);
}
