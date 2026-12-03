// SPDX-License-Identifier: MIT
pragma solidity 0.8.22;

// Interfaces
import { IERC20 } from "@openzeppelin/token/ERC20/IERC20.sol";
import { IFeeAdmin } from "../interfaces/IFeeAdmin.sol";

// Contracts
import { AugustusStorage } from "../storage/AugustusStorage.sol";

// Vendor
import { LibDiamond } from "../vendor/libraries/LibDiamond.sol";

/// @title FeeAdminFacet
/// @notice A facet for the control the fee related storage variables on AugustusV6
contract FeeAdminFacet is AugustusStorage, IFeeAdmin {
    /*//////////////////////////////////////////////////////////////
                               MODIFIERS
    //////////////////////////////////////////////////////////////*/

    /// @notice Enforce that the caller is the contract owner
    modifier onlyOwner() {
        LibDiamond.enforceIsContractOwner();
        _;
    }

    /*//////////////////////////////////////////////////////////////
                                EXTERNAL
    //////////////////////////////////////////////////////////////*/

    /// @inheritdoc IFeeAdmin
    function setFeeWallet(address payable _feeWallet) external onlyOwner {
        // Make sure the fee wallet is not the zero address
        if (_feeWallet == address(0)) revert InvalidWalletAddress();
        // Set the fee wallet
        feeWallet = _feeWallet;
        // Emit an event
        emit FeeWalletUpdated(_feeWallet);
    }

    /// @inheritdoc IFeeAdmin
    function setfeeWalletDelegate(address payable _feeWalletDelegate) external onlyOwner {
        // Make sure the fee wallet is not the zero address
        if (_feeWalletDelegate == address(0)) revert InvalidWalletAddress();
        // Set the fee wallet
        feeWalletDelegate = _feeWalletDelegate;
        // Emit an event
        emit FeeWalletDelegateUpdated(_feeWalletDelegate);
    }

    /// @inheritdoc IFeeAdmin
    function setTokenBlacklisting(IERC20 token, bool isBlacklisted) public onlyOwner {
        // Set the blacklisting status
        blacklistedTokens[token] = isBlacklisted;
        // Emit an event
        emit TokenBlacklistUpdated(token, isBlacklisted);
    }

    /// @inheritdoc IFeeAdmin
    function batchSetTokenBlacklisting(IERC20[] calldata tokens, bool isBlacklisted) external onlyOwner {
        // Loop through the tokens
        for (uint256 i = 0; i < tokens.length; i++) {
            // Set the blacklisting status
            setTokenBlacklisting(tokens[i], isBlacklisted);
        }
    }
}
