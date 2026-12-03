// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

interface Create2ForwarderEventsAndErrors {
    error AlreadyForwarded();
    error ForwardError(bytes errorData);
    error Underfunded(uint256 actualHeldAmount, uint256 minSourceAmount);
}
