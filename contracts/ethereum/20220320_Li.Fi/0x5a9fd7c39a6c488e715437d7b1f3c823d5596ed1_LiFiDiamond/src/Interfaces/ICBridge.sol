// SPDX-License-Identifier: MIT
pragma solidity ^0.8.7;

interface ICBridge {
    struct BridgeConfig {
        address bridge;
    }

    function transferOut(
        address _bridge,
        address _token,
        uint256 _amount,
        bytes32 _hashlock,
        uint64 _timelock,
        uint64 _dstChinId,
        address _dstAddress
    ) external;

    function transferIn(
        address _dstAddress,
        address _token,
        uint256 _amount,
        bytes32 _hashlock,
        uint64 _timelock,
        uint64 _srcChainId,
        bytes32 _srcTransferId
    ) external;

    function confirm(bytes32 _transferId, bytes32 _preimage) external;

    function refund(bytes32 _transferId) external;
}
