// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;

interface IERC20 {
    function balanceOf(address account) external view returns (uint256);
}

interface IPancakePair {
    function totalSupply() external view returns (uint256);
    function kLast() external view returns (uint256);
    function token0() external view returns (address);
    function token1() external view returns (address);
    function getReserves() external view returns (uint112 reserve0, uint112 reserve1, uint32 blockTimestampLast);
}

interface IPancakeRouter {
    function factory() external view returns (address);
}

interface IPancakeFactory {
    function feeTo() external view returns (address);
}

interface ILPFutureYield {
    struct Order {
        uint256 id;
        uint256 createTime;
        uint256 usdtAmount;
        uint256 startTime;
        uint256 endTime;
    }

    function getLPValue(address _worker) external view returns (uint256);
    function setLPValue(address sender_address, uint256 value) external;
    function createOrder(uint256 _stakeTypeId, uint256 _value) external returns (uint256);
    function closeOrder(uint256 orderId) external returns (uint256);
    function getOrderInfo(uint256 orderId) external view returns (Order memory);
    function addReward(uint256 _orderId, address _recipient, uint256 _ratio, uint256 levelNum) external;
    function setInvestLPValidUser(address addr, bool flag) external;
    function checkUserLPChange(address addr) external;
}

interface IActCheck {
    function getIsFirstAddLP(address addr) external view returns (bool);
    function getIsFirstRemoveLP(address addr) external view returns (bool);
    function getIsFirstTimeInvestmentAccount(address addr) external view returns (bool);
    function _isWrongAddLPUser(address addr) external view returns (bool);
    function getUserRelationOrderID(address addr) external view returns (uint256);
    function setUserRelationOrderID(address addr, uint256 id) external;
    function setIsFirstTimeInvestmentAccount(address addr, bool flag) external;
    function setIsWrongAddLPUser(address addr, bool flag) external;
    function setIsFirstAddLP(address addr, bool flag) external;
    function setIsFirstRemoveLP(address addr, bool flag) external;
}

contract Ownable {
    address internal _owner;

    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);

    constructor() {
        _owner = msg.sender;
    }

    function owner() public view returns (address) {
        return _owner;
    }

    modifier onlyOwner() {
        require(msg.sender == _owner, "Ownable: caller is not the owner");
        _;
    }

    function renounceOwnership() public onlyOwner {
        emit OwnershipTransferred(_owner, address(0));
        _owner = address(0);
    }

    function transferOwnership(address newOwner) public onlyOwner {
        _transferOwnership(newOwner);
    }

    function _transferOwnership(address newOwner) internal {
        require(newOwner != address(0), "Ownable: new owner is the zero address");
        emit OwnershipTransferred(_owner, newOwner);
        _owner = newOwner;
    }
}

library SafeMath {
    function div(uint256 a, uint256 b, string memory errorMessage) internal pure returns (uint256) {
        require(b > 0, errorMessage);
        uint256 c = a / b;
        return c;
    }
}

contract ActContract is Ownable {
    using SafeMath for uint256;

    struct TransferRecord {
        uint256 lpcakeTotalSupply;
        uint256 lastActNum;
        uint256 lastAddLpTmp;
        address msg_sender_address;
        address lastSender;
        address lastReceiver;
        uint256 lastAmount;
        uint256 balanceUSDT;
        uint256 reserveUSDT;
        uint256 reserveAToken;
        address feeTo;
        uint256 _kLast;
    }

    mapping(address => bool) private _contractDealer; // 1
    address public _routerContractAddress; // 2
    address public _swapPlatformSendAddress; // 3
    address public _lpFutureYieldContractAddress; // 4
    address public _atokenAddress; // 5
    uint256 public _minLpUsdtInvestMoney; // 6
    uint256 public _removeLPInclusiveRate; // 7
    uint256 public _baseRateAmount; // 8
    address public _pancakeswapUniverContractAddr; // 9
    address public _actCheckContractAddr; // a
    TransferRecord public lastTransferRecord; // b..16

    modifier onlyContractDealer() {
        require(_contractDealer[msg.sender] == true, "Ownable: _contract_dealer is not the owner");
        _;
    }

    // ---- math ----

    function _sqrt(uint256 y) internal pure returns (uint256 z) {
        if (y > 3) {
            z = y;
            uint256 x = y / 2 + 1;
            while (x < z) {
                z = x;
                x = (y / x + x) / 2;
            }
        } else if (y != 0) {
            z = 1;
        }
    }

    function _min(uint256 x, uint256 y) internal pure returns (uint256 z) {
        z = x < y ? x : y;
    }

    function _mintMath(
        uint256 balance,
        uint256 amount,
        uint256 reserveB,
        uint256 reserveA,
        uint256 totalSupply,
        address feeTo,
        uint256 kLast
    ) internal pure returns (uint256 liquidity, uint256 feeLiquidity) {
        bool feeOn = feeTo != address(0);
        if (feeOn) {
            if (kLast != 0) {
                uint256 rootK = _sqrt(reserveB * reserveA);
                uint256 rootKLast = _sqrt(kLast);
                if (rootK > rootKLast) {
                    uint256 numerator = totalSupply * (rootK - rootKLast) * 8;
                    uint256 denominator = rootK * 17 + rootKLast * 8;
                    feeLiquidity = numerator / denominator;
                    if (feeLiquidity > 0) totalSupply = totalSupply + feeLiquidity;
                }
            }
        }
        uint256 amount0 = balance - reserveB;
        if (totalSupply == 0) {
            if (amount0 > 0) {
                liquidity = _sqrt(amount0 * amount) - 1000;
            }
        } else {
            liquidity = _min(amount0 * totalSupply / reserveB, amount * totalSupply / reserveA);
        }
    }

    function _canAddByBalance(address pair, address token, uint256 amount) internal view returns (bool ok) {
        address token0 = IPancakePair(pair).token0();
        address token1 = IPancakePair(pair).token1();
        address t = token0 == token ? token1 : token0;
        uint256 bal = IERC20(t).balanceOf(pair);
        (uint256 reserve0, uint256 reserve1, ) = IPancakePair(pair).getReserves();
        uint256 a = token0 == token ? reserve0 : reserve1;
        uint256 b = token0 == token ? reserve1 : reserve0;
        uint256 add = 0;
        if (reserve0 > 0 && reserve1 > 0) {
            add = amount * b / a;
        }
        if (bal >= b + add) {
            ok = true;
        }
    }

    function _isBelowReserve(address pair, address token) internal view returns (bool) {
        address token0 = IPancakePair(pair).token0();
        address token1 = IPancakePair(pair).token1();
        address t = token0 == token ? token1 : token0;
        uint256 bal = IERC20(t).balanceOf(pair);
        require(token0 == token || token1 == token, "Token address not in the pair");
        (uint256 reserve0, uint256 reserve1, ) = IPancakePair(pair).getReserves();
        uint256 reserve = token0 == token ? reserve1 : reserve0;
        return bal < reserve ? true : false;
    }

    function _postAdjust(address lp, address atoken, address sender, address reciever, uint256 amount, uint256 act)
        internal
        returns (uint256 r)
    {
        r = 0;
        if (lastTransferRecord.lastActNum == 4) {
            if (lastTransferRecord.msg_sender_address == _pancakeswapUniverContractAddr) {
                return 0;
            } else {
                IPancakePair pair = IPancakePair(lp);
                address other = pair.token0() == atoken ? pair.token1() : pair.token0();
                uint256 reserve;
                if (pair.token0() != other) {
                    (, reserve, ) = pair.getReserves();
                } else {
                    (reserve, , ) = pair.getReserves();
                }
                if (reserve < lastTransferRecord.reserveUSDT) {
                    r = 0;
                } else {
                    if (getIsWrongAddLPUser(lastTransferRecord.lastSender) == false) {
                        (uint256 f, uint256 g) = _mintMath(
                            reserve,
                            lastTransferRecord.lastAmount,
                            lastTransferRecord.reserveUSDT,
                            lastTransferRecord.reserveAToken,
                            lastTransferRecord.lpcakeTotalSupply,
                            lastTransferRecord.feeTo,
                            lastTransferRecord._kLast
                        );
                        setLPValue(lastTransferRecord.lastSender, getLPValue(lastTransferRecord.lastSender) + f);
                        setIsWrongAddLPUser(lastTransferRecord.lastSender, true);
                        setIsFirstAddLP(lastTransferRecord.lastSender, true);
                    }
                }
                return r;
            }
        }
    }

    function _addLP(address pair, address atoken, address user, uint256 lpValue, uint256 usdtAmount)
        internal
        returns (bool isSucceeded, uint256 orderID)
    {
        require(!getIsFirstAddLP(user), "actDealLPAddBehavior Deny!");
        setLPValue(user, lpValue);
        require(2 * usdtAmount >= _minLpUsdtInvestMoney, "LP invest money is low.");
        orderID = ILPFutureYield(_lpFutureYieldContractAddress).createOrder(block.timestamp, 2 * usdtAmount);
        require(orderID > 0, "Main actDealLPAddBehavior orderID = 0 is error!");
        setUserRelationOrderID(user, orderID);
        ILPFutureYield(_lpFutureYieldContractAddress).addReward(orderID, user, 1000, 0);
        ILPFutureYield(_lpFutureYieldContractAddress).setInvestLPValidUser(user, true);
        setIsFirstAddLP(user, true);
        return (true, orderID);
    }

    // ---- public API ----

    function getOwner() public view returns (address) {
        return _owner;
    }

    function setContractDealerFlag(address addr, bool flag) public onlyOwner {
        _contractDealer[addr] = flag;
    }

    function getContractDealerFlag(address addr) public view returns (bool) {
        return _contractDealer[addr];
    }

    function setRouterContractAddress(address addr) public onlyContractDealer {
        _routerContractAddress = addr;
    }

    function getRouterContractAddress() public view returns (address) {
        return _routerContractAddress;
    }

    function setSwapPlatformSendAddress(address addr) public onlyContractDealer {
        _swapPlatformSendAddress = addr;
    }

    function getSwapPlatformSendAddress() public view returns (address) {
        return _swapPlatformSendAddress;
    }

    function setLpFutureYieldContractAddress(address addr) public onlyContractDealer {
        _lpFutureYieldContractAddress = addr;
    }

    function getLpFutureYieldContractAddress() public view returns (address) {
        return _lpFutureYieldContractAddress;
    }

    function setAtokenAddress(address addr) public onlyContractDealer {
        _atokenAddress = addr;
    }

    function getAtokenAddress() public view returns (address) {
        return _atokenAddress;
    }

    function setMinLpUsdtInvestMoney(uint256 v) public onlyContractDealer {
        _minLpUsdtInvestMoney = v;
    }

    function getMinLpUsdtInvestMoney() public view returns (uint256) {
        return _minLpUsdtInvestMoney;
    }

    function setRemoveLPInclusiveRate(uint256 v) public onlyContractDealer {
        _removeLPInclusiveRate = v;
    }

    function getRemoveLPInclusiveRate() public view returns (uint256) {
        return _removeLPInclusiveRate;
    }

    function setBaseRateAmount(uint256 v) public onlyContractDealer {
        _baseRateAmount = v;
    }

    function getBaseRateAmount() public view returns (uint256) {
        return _baseRateAmount;
    }

    function setPancakeswapUniverContractAddr(address addr) public onlyContractDealer {
        _pancakeswapUniverContractAddr = addr;
    }

    function setActCheckContractAddr(address addr) public onlyContractDealer {
        _actCheckContractAddr = addr;
    }

    function getActCheckContractAddr() public view returns (address) {
        return _actCheckContractAddr;
    }

    function setInitUpdate(address a, address b, address c, address d, uint256 e) public onlyContractDealer {
        _routerContractAddress = a;
        _swapPlatformSendAddress = b;
        _lpFutureYieldContractAddress = c;
        _atokenAddress = d;
        _minLpUsdtInvestMoney = e;
    }

    function setAllInitDataUpdate(
        address a,
        address b,
        address c,
        address d,
        uint256 e,
        uint256 f,
        uint256 g,
        address h
    ) public onlyContractDealer {
        _routerContractAddress = a;
        _swapPlatformSendAddress = b;
        _lpFutureYieldContractAddress = c;
        _atokenAddress = d;
        _minLpUsdtInvestMoney = e;
        _removeLPInclusiveRate = f;
        _baseRateAmount = g;
        _pancakeswapUniverContractAddr = h;
    }

    function getLPValue(address _worker) public view returns (uint256) {
        return ILPFutureYield(_lpFutureYieldContractAddress).getLPValue(_worker);
    }

    function setLPValue(address sender_address, uint256 value) public onlyContractDealer {
        ILPFutureYield(_lpFutureYieldContractAddress).setLPValue(sender_address, value);
    }

    function getLPBalanceOf(address token, address account) public view returns (uint256) {
        return IERC20(token).balanceOf(account);
    }

    function getIsFirstAddLP(address addr) public view returns (bool) {
        return IActCheck(_actCheckContractAddr).getIsFirstAddLP(addr);
    }

    function getIsFirstRemoveLP(address addr) public view returns (bool) {
        return IActCheck(_actCheckContractAddr).getIsFirstRemoveLP(addr);
    }

    function getIsFirstTimeInvestmentAccount(address addr) public view returns (bool) {
        return IActCheck(_actCheckContractAddr).getIsFirstTimeInvestmentAccount(addr);
    }

    function getIsWrongAddLPUser(address addr) public view returns (bool) {
        return IActCheck(_actCheckContractAddr)._isWrongAddLPUser(addr);
    }

    function getUserRelationOrderID(address addr) public view returns (uint256) {
        return IActCheck(_actCheckContractAddr).getUserRelationOrderID(addr);
    }

    function setUserRelationOrderID(address addr, uint256 id) public onlyContractDealer {
        IActCheck(_actCheckContractAddr).setUserRelationOrderID(addr, id);
    }

    function setIsFirstTimeInvestmentAccount(address addr, bool flag) public onlyContractDealer {
        IActCheck(_actCheckContractAddr).setIsFirstTimeInvestmentAccount(addr, flag);
    }

    function setIsWrongAddLPUser(address addr, bool flag) public onlyContractDealer {
        IActCheck(_actCheckContractAddr).setIsWrongAddLPUser(addr, flag);
    }

    function setIsFirstAddLP(address addr, bool flag) public onlyContractDealer {
        IActCheck(_actCheckContractAddr).setIsFirstAddLP(addr, flag);
    }

    function setIsFirstRemoveLP(address addr, bool flag) public onlyContractDealer {
        IActCheck(_actCheckContractAddr).setIsFirstRemoveLP(addr, flag);
    }

    function calculateUSDTAmountB(address lp_address, address atoken_address, uint256 amountA)
        public
        view
        returns (uint256 amountB)
    {
        address token0 = IPancakePair(lp_address).token0();
        address token1 = IPancakePair(lp_address).token1();
        require(token0 == atoken_address || token1 == atoken_address, "Token address not in the pair");
        (uint256 reserve0, uint256 reserve1, ) = IPancakePair(lp_address).getReserves();
        uint256 a = token0 == atoken_address ? reserve0 : reserve1;
        uint256 b = token0 == atoken_address ? reserve1 : reserve0;
        return amountA * b / a;
    }

    function calculateUSDTAmountBByCommon(address lp_address, address atoken_address, uint256 amountA)
        public
        view
        returns (uint256 amountB)
    {
        address token0 = IPancakePair(lp_address).token0();
        address token1 = IPancakePair(lp_address).token1();
        require(token0 == atoken_address || token1 == atoken_address, "Token address not in the pair");
        (uint256 reserve0, uint256 reserve1, ) = IPancakePair(lp_address).getReserves();
        uint256 a = token0 == atoken_address ? reserve0 : reserve1;
        uint256 b = token0 == atoken_address ? reserve1 : reserve0;
        return amountA * b / a;
    }

    function calculateUSDTAmountBBySpecialWay(address lp_address, address atoken_address, uint256 amountA)
        public
        view
        returns (uint256 amountB)
    {
        address token0 = IPancakePair(lp_address).token0();
        address token1 = IPancakePair(lp_address).token1();
        require(token0 == atoken_address || token1 == atoken_address, "Token address not in the pair");
        (uint256 reserve0, uint256 reserve1, ) = IPancakePair(lp_address).getReserves();
        uint256 a = token0 == atoken_address ? reserve0 : reserve1;
        uint256 b = token0 == atoken_address ? reserve1 : reserve0;
        return amountA * b / a;
    }

    function calculateRemoveLPAmount(address lp_address, address atoken_address, uint256 atoken_amount)
        public
        view
        returns (uint256 liquidity)
    {
        require(
            IERC20(atoken_address).balanceOf(lp_address) > atoken_amount,
            "balance1 must be greater than amount1 to avoid division by zero"
        );
        return atoken_amount * IPancakePair(lp_address).totalSupply() / (IERC20(atoken_address).balanceOf(lp_address) - atoken_amount);
    }

    function calculateLiquidityByAddAction(address lp_address, address atoken_address, uint256 athoken_amount)
        public
        view
        returns (uint256 liquidity, uint256 feeToLiquidity)
    {
        uint256 reserveA;
        uint256 reserveB;
        uint256 totalSupply = IPancakePair(lp_address).totalSupply();
        uint256 kLast = IPancakePair(lp_address).kLast();
        address feeTo = IPancakeFactory(IPancakeRouter(_routerContractAddress).factory()).feeTo();
        address other = IPancakePair(lp_address).token0() == atoken_address
            ? IPancakePair(lp_address).token1()
            : IPancakePair(lp_address).token0();
        uint256 balance = IERC20(other).balanceOf(lp_address);
        (uint112 reserve0, uint112 reserve1, ) = IPancakePair(lp_address).getReserves();
        if (IPancakePair(lp_address).token0() != atoken_address) {
            reserveA = reserve0;
            reserveB = reserve1;
        } else {
            reserveA = reserve1;
            reserveB = reserve0;
        }
        (liquidity, feeToLiquidity) = _mintMath(balance, athoken_amount, reserveA, reserveB, totalSupply, feeTo, kLast);
    }

    function actionCheck(
        address router_address,
        address lp_address,
        address atoken_address,
        address msg_sender_address,
        address sender,
        address reciever,
        uint256 amount
    ) public view onlyContractDealer returns (uint256) {
        uint256 act = 0;
        require(router_address != address(0), "router_address is error!");
        if (lp_address == reciever) {
            if (msg_sender_address == router_address) {
                if (_canAddByBalance(lp_address, atoken_address, amount) == true) {
                    act = 1;
                } else {
                    act = 4;
                }
            } else {
                act = 4;
            }
        }
        if (lp_address == sender) {
            uint256 lpv = getLPValue(reciever);
            uint256 bal = IERC20(lp_address).balanceOf(reciever);
            if (lpv > bal) {
                act = 2;
            } else {
                if (_isBelowReserve(lp_address, atoken_address) == true) {
                    act = 2;
                } else {
                    act = 3;
                }
            }
        }
        if (lp_address == sender && lp_address == reciever) {
            act = 0;
        }
        return act;
    }

    function actDealLPAddBehaviorTrue(address sender, address recipient, uint256 amount)
        public
        onlyContractDealer
        returns (bool isSucceeded, uint256 orderID)
    {
        (uint256 liquidity, ) = calculateLiquidityByAddAction(_swapPlatformSendAddress, _atokenAddress, amount);
        uint256 usdt = calculateUSDTAmountB(_swapPlatformSendAddress, _atokenAddress, amount);
        (isSucceeded, orderID) = _addLP(_swapPlatformSendAddress, _atokenAddress, sender, liquidity, usdt);
    }

    function actDealLPRemoveBehaviorTrue(address sender, address recipient, uint256 amount)
        public
        onlyContractDealer
        returns (bool isSucceededx)
    {
        require(
            getIsFirstAddLP(recipient) == true && !getIsFirstRemoveLP(recipient),
            "actDealLPRemoveBehavior Deny!"
        );
        require(getLPBalanceOf(_swapPlatformSendAddress, recipient) == 0, "LPBalance muse be zero!");
        uint256 lpCal = calculateRemoveLPAmount(_swapPlatformSendAddress, _atokenAddress, amount);
        uint256 lpValue = getLPValue(recipient);
        uint256 low = SafeMath.div(lpValue * (_baseRateAmount - _removeLPInclusiveRate), _baseRateAmount, "SafeMath: division by zero");
        uint256 high = SafeMath.div(lpValue * (_baseRateAmount + _removeLPInclusiveRate), _baseRateAmount, "SafeMath: division by zero");
        require(lpCal >= low && lpCal <= high, "lpCalAmount Error!");
        if (getIsWrongAddLPUser(recipient) == false) {
            ILPFutureYield(_lpFutureYieldContractAddress).closeOrder(getUserRelationOrderID(recipient));
            ILPFutureYield(_lpFutureYieldContractAddress).setInvestLPValidUser(recipient, false);
        }
        setIsFirstRemoveLP(recipient, true);
        setLPValue(recipient, 0);
        return true;
    }

    function valuePreservationByRemoveLP(address removeLPAddr, uint256 aTokenAmount)
        public
        view
        returns (uint256 calAtokenValue)
    {
        uint256 base = calculateUSDTAmountB(_swapPlatformSendAddress, _atokenAddress, aTokenAmount);
        if (getUserRelationOrderID(removeLPAddr) == 0) {
            return aTokenAmount;
        }
        ILPFutureYield.Order memory info = ILPFutureYield(_lpFutureYieldContractAddress).getOrderInfo(
            getUserRelationOrderID(removeLPAddr)
        );
        address t0 = IPancakePair(_swapPlatformSendAddress).token0();
        address t1 = IPancakePair(_swapPlatformSendAddress).token1();
        address t = t0 == _atokenAddress ? t1 : t0;
        if (info.usdtAmount <= base) {
            calAtokenValue = 0;
        } else {
            calAtokenValue = calculateUSDTAmountB(_swapPlatformSendAddress, t, info.usdtAmount - base);
        }
    }

    function actionTransferDeal(
        address router_address,
        address lp_address,
        address atoken_address,
        address msg_sender_address,
        address sender,
        address reciever,
        uint256 amount
    ) public onlyContractDealer returns (uint256 actNum) {
        actNum = actionCheck(router_address, lp_address, atoken_address, msg_sender_address, sender, reciever, amount);
        if (2 != actNum) {
            ILPFutureYield(_lpFutureYieldContractAddress).checkUserLPChange(sender);
            ILPFutureYield(_lpFutureYieldContractAddress).checkUserLPChange(reciever);
        }
        _postAdjust(lp_address, atoken_address, sender, reciever, amount, actNum);
        if (actNum == 1 || actNum == 4) {
            require(!getIsWrongAddLPUser(sender), "sender is a wrong add lp user!");
        }
        if (actNum == 3) {
            require(!getIsWrongAddLPUser(reciever), "reciever is a wrong add lp user!");
        }
        IPancakePair pair = IPancakePair(lp_address);
        uint256 ts = pair.totalSupply();
        if (actNum == 1) {
            if (ts > 0) {
                (uint256 l, uint256 f) = calculateLiquidityByAddAction(_swapPlatformSendAddress, _atokenAddress, amount);
                lastTransferRecord.lpcakeTotalSupply = ts + l + f;
                lastTransferRecord.lastAddLpTmp = l + f;
            } else {
                actNum = 0;
                lastTransferRecord.lastAddLpTmp = 0;
            }
        } else if (actNum == 2) {
            lastTransferRecord.lpcakeTotalSupply = ts;
            lastTransferRecord.lastAddLpTmp = 0;
        } else if (actNum == 3) {
            lastTransferRecord.lpcakeTotalSupply = ts;
            lastTransferRecord.lastAddLpTmp = 0;
        } else if (actNum == 4) {
            lastTransferRecord.lpcakeTotalSupply = ts;
            lastTransferRecord.lastAddLpTmp = 0;
        } else {
            lastTransferRecord.lpcakeTotalSupply = ts;
            lastTransferRecord.lastAddLpTmp = 0;
        }
        lastTransferRecord.lastActNum = actNum;
        lastTransferRecord.msg_sender_address = msg_sender_address;
        lastTransferRecord.lastSender = sender;
        lastTransferRecord.lastReceiver = reciever;
        lastTransferRecord.lastAmount = amount;
        address other = IPancakePair(lp_address).token0() == atoken_address
            ? IPancakePair(lp_address).token1()
            : IPancakePair(lp_address).token0();
        lastTransferRecord.balanceUSDT = IERC20(other).balanceOf(lp_address);
        if (pair.token0() == _atokenAddress) {
            (lastTransferRecord.reserveAToken, lastTransferRecord.reserveUSDT, ) = pair.getReserves();
        } else {
            (lastTransferRecord.reserveUSDT, lastTransferRecord.reserveAToken, ) = pair.getReserves();
        }
        lastTransferRecord.feeTo = IPancakeFactory(IPancakeRouter(_routerContractAddress).factory()).feeTo();
        lastTransferRecord._kLast = pair.kLast();
    }

    function moreUserInsertAddLP(address[] calldata users, uint256 lpAmount, uint256 usdtValue)
        public
        onlyContractDealer
        returns (uint256[] memory, address[] memory)
    {
        uint256 id;
        bool ok;
        uint256[] memory ids = new uint256[](users.length);
        address[] memory us = new address[](users.length);
        for (uint256 i = 0; i < users.length; i++) {
            (ok, id) = _addLP(_swapPlatformSendAddress, _atokenAddress, users[i], lpAmount, usdtValue);
            require(ok == true, "More AddLP Deny!");
            setIsFirstTimeInvestmentAccount(users[i], true);
            ids[i] = id;
            us[i] = users[i];
        }
        return (ids, us);
    }
}
