// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import {
    IPaymaster
} from "@account-abstraction/contracts/interfaces/IPaymaster.sol";

interface InspectablePaymasterInterface {
    function getLastOpMode() external view returns (IPaymaster.PostOpMode);
}
