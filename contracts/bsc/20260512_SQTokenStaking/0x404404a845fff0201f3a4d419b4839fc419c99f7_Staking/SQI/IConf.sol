// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@uniswap/v2-core/contracts/interfaces/IUniswapV2Factory.sol";
import "@uniswap/v2-core/contracts/interfaces/IUniswapV2Pair.sol";
import "@uniswap/v2-periphery/contracts/interfaces/IUniswapV2Router02.sol";
import "@openzeppelin/contracts/utils/math/Math.sol";
import "@openzeppelin/contracts/utils/structs/EnumerableSet.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "./../UD60x18Lite.sol";

interface IPinkLock {
    function vestingLock(
        address owner,
        address token,
        bool isLpToken,
        uint256 amount,
        uint256 tgeDate, // 首次释放时间
        uint256 tgeBps, // 首次释放比例
        uint256 cycle, // 释放间隔(s)
        uint256 cycleBps, // 释放比例
        string memory description
    ) external returns (uint256 id);
}

library Common {
    function isContract(address _address) internal view returns (bool) {
        uint256 size;
        assembly {
            size := extcodesize(_address)
        }
        return (size > 24);
    }

    function getDayStart() internal view returns (uint256) {
        return block.timestamp - (block.timestamp % 1 days);
    }

    function x6Tox18(uint256 x) internal pure returns (uint256) {
        return x * 1e12;
    }

    function x18Tox6(uint256 x) internal pure returns (uint256) {
        return x / 1e12;
    }
}

address constant _USDT = 0x55d398326f99059fF775485246999027B3197955;
address constant _WBNB = 0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c;
address constant _V2Router = 0x10ED43C718714eb63d5aA57B78B54704E256024E;
address constant _PinkLock = 0x407993575c91ce7643a4d4cCACc9A98c36eE1BBE;
address constant _BLACK = 0x000000000000000000000000000000000000dEaD;

error EOA();
error TransferFailed();
error ZeroAddress();
error InvalidIndex();
error NotDealer();
error InsufficientBalance();
error LengthMismatch();
error NoInviter();
error TradingPaused();
error OnlySpecifyPairAllowed();

contract IConf is Ownable {
    using SafeERC20 for IERC20;

    mapping(address => bool) private isContractDealer;
    mapping(address => bool) public isTaxExempt;
    mapping(address => bool) public isBlackListed;

    address public referral = 0x17166a9399C71CA4Cb434391018Ed6645A8855F6;
    address public token;
    address public staking;
    address public goi;
    address public svip;
    address public node;

    constructor() Ownable(msg.sender) {
        isContractDealer[address(this)] = true;
        isTaxExempt[address(this)] = true;
    }

    // ========= Dealer =========
    /// @notice 设置Dealer
    function setContractDealerFlag(address addr, bool flag) external onlyOwner {
        isContractDealer[addr] = flag;
    }

    /// @notice 批量设置Dealer
    function setContractDealerFlagsBatch(
        address[] calldata addrs,
        bool flag
    ) external onlyOwner {
        uint256 len = addrs.length;
        for (uint256 i; i < len; ++i) {
            isContractDealer[addrs[i]] = flag;
        }
    }

    /// @notice 查询是否Dealer
    function getContractDealerFlag(address addr) external view returns (bool) {
        return isContractDealer[addr];
    }

    modifier onlyContractDealer() {
        if (!isContractDealer[msg.sender]) revert NotDealer();
        _;
    }
    // ========= Dealer =========

    // ========= Withdrawal =========
    event WithdrawalTokens(address token, address recipient, uint256 amount);
    function withdrawalTokens(
        address _token,
        address _recipient,
        uint256 _amount
    ) external onlyContractDealer {
        if (IERC20(_token).balanceOf(address(this)) < _amount)
            revert InsufficientBalance();

        IERC20(_token).safeTransfer(_recipient, _amount);

        emit WithdrawalTokens(_token, _recipient, _amount);
    }

    function withdrawalETH(
        address _recipient,
        uint256 _value
    ) external onlyContractDealer {
        if (address(this).balance < _value) revert InsufficientBalance();

        (bool success, ) = payable(_recipient).call{value: _value}("");
        if (!success) revert TransferFailed();

        emit WithdrawalTokens(address(0), _recipient, _value);
    }
    // ========= Withdrawal =========

    function setTaxExemptBatch(
        address[] calldata _addrs,
        bool _bool
    ) external onlyOwner {
        for (uint256 i = 0; i < _addrs.length; i++) {
            isTaxExempt[_addrs[i]] = _bool;
        }
    }

    function setBlackListedBatch(
        address[] calldata _addrs,
        bool _bool
    ) external onlyOwner {
        for (uint256 i = 0; i < _addrs.length; i++) {
            isBlackListed[_addrs[i]] = _bool;
        }
    }

    /// @notice 设置Address: 1 = 关系合约, 2 = Token, 3 = 质押合约, 4 = GOI合约, 5 = SVIP合约, 6= Node合约
    function setAddress(uint8 _type, address _addr) external onlyOwner {
        if (_type > 6) revert InvalidIndex();
        if (_addr == address(0)) revert ZeroAddress();

        if (_type == 1) referral = _addr;
        if (_type == 2) token = _addr;
        if (_type == 3) staking = _addr;
        if (_type == 4) goi = _addr;
        if (_type == 5) svip = _addr;
        if (_type == 6) node = _addr;
    }
}
