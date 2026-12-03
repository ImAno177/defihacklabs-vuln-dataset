// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

interface CheckoutPaymasterEventsAndErrors {
    error Inactive();
    error InvalidPaymasterAndDataLength(uint256 length);
    error OperatorNotAllowed(address operator);
    error SignerNotAllowed(address signer);
    error SignatureExpired(uint256 deadline);
    error SignatureInvalid(address recoveredSigner, address expectedSigner);
    error SponsoredUserOpRepeated(bytes32 userOpHash);

    event OperatorSet(address indexed operator, bool isAllowed);
    event SignerSet(address indexed signer, bool isAllowed);

    /// @dev Intentionally not indexed to save gas since most clients won't need this.
    event UserOpSponsored(bytes32 userOpHash);
}
