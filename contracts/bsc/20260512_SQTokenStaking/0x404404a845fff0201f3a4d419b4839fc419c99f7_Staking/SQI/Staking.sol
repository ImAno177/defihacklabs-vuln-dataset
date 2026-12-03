// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./IConf.sol";

interface IReferral {
    function getRootAddress() external view returns (address);
    function getReferral(address account) external view returns (address);
    function isBindReferral(address _address) external view returns (bool);
    function getDirectReferralsCount(
        address account
    ) external view returns (uint256);
    function getDirectReferrals(
        address account
    ) external view returns (address[] memory);
    function getReferrals(
        address account,
        uint256 num
    ) external view returns (address[] memory);
    function bindReferral(address _referral, address _user) external;
}

interface ISvipRewards {
    function setRewards(uint256[5] memory _rewards) external;
}

interface IToken is IERC20 {
    function V2Pair() external view returns (address);
    function recycle(uint256 amount) external;
}

interface INode {
    function dividend(uint256 amount) external;
}

library IMath {
    function min40(uint40 a, uint40 b) internal pure returns (uint40) {
        return a < b ? a : b;
    }
    function min256(uint256 a, uint256 b) internal pure returns (uint256) {
        return a < b ? a : b;
    }
}

// ===========================
// ========= Staking =========
// ===========================
contract Staking is Ownable {
    using SafeERC20 for IERC20;
    using EnumerableSet for EnumerableSet.AddressSet;

    address private _owner = 0x1df1D1e2A74Ae0F33f89244F353A87984792faD7;
    IConf public conf;

    uint256[] payRates = [10e16, 90e16];
    // 0.5%= 1000000057726176512, 0.8%=1000000092224190080, 1.3%=1000000149493359232
    uint256[] rates = [
        // 1.2%
        1000000138258269696
    ];
    uint256[] stakeDays = [30 days];
    uint256 public validAmount = 150 ether;
    uint256 public reserveURate = 10;

    // 档位阈值，保持与 teamReward 一致（单位：1e18）
    uint256[] levelKpiThresholds = [
        10_000 * 1e18, // V1
        50_000 * 1e18, // V2
        100_000 * 1e18, // V3
        500_000 * 1e18, // V4
        1_000_000 * 1e18 // V5
    ];
    // --- 等级集合（全局） ---
    EnumerableSet.AddressSet private v1Set;
    EnumerableSet.AddressSet private v2Set;
    EnumerableSet.AddressSet private v3Set;
    EnumerableSet.AddressSet private v4Set;
    EnumerableSet.AddressSet private v5Set;

    mapping(address => uint8) public userLevel;
    mapping(address => uint40) public userStakeAt;

    address public treasury = 0x1df1D1e2A74Ae0F33f89244F353A87984792faD7;

    // events
    event Staked(
        address indexed user,
        uint256 amount,
        uint256 timestamp,
        uint256 index,
        uint256 stakeTime
    );
    event RewardPaid(
        address indexed user,
        uint256 reward,
        uint40 timestamp,
        uint256 index
    );
    event Transfer(address indexed from, address indexed to, uint256 amount);

    IUniswapV2Router02 constant V2Router = IUniswapV2Router02(_V2Router);
    IERC20 constant USDT = IERC20(_USDT);

    // “合成的 LP 凭证”元数据（内部记账）
    uint8 public constant decimals = 18;
    string public constant name = "SQ Token";
    string public constant symbol = "SQ Token";

    uint256 public totalSupply;
    mapping(address => uint256) public balances;

    struct Record {
        uint40 stakeTime;
        uint256 amount;
        bool status; // 状态: false=未赎回
        uint8 stakeIndex; //  stakeDays索引
    }
    mapping(address => Record[]) public userStakeRecord;

    // Earnings Record
    struct Earnings {
        uint256 earnedAmount;
        uint8 earnedType; // 类型: 0=个人收益, 1=推荐人收益, 2=SVIP收益
        uint8 earnedLevel;
        uint40 timestamp;
    }
    mapping(address => mapping(uint8 => Earnings[])) private userEarningsRecord;

    // 团队 KPI 统计
    mapping(address => uint256) public teamTotalInvestValue;
    mapping(address => uint256) public teamVirtuallyInvestValue;
    uint8 immutable maxD = 30;

    // 一天总入金统计
    uint256 private dayLimit;
    uint40 public dayIndex; // 当前自然日
    uint256 public dayTotalIn; // 当天累计入金
    uint256 public dayInRate = 10; // 默认 10%

    // 仅 EOA
    modifier onlyEOA() {
        if (Common.isContract(msg.sender) || tx.origin != msg.sender)
            revert EOA();
        _;
    }

    constructor(address _conf) Ownable(_owner) {
        conf = IConf(_conf);
        USDT.approve(address(_V2Router), type(uint256).max);
    }

    function setConf(address _addr) external onlyOwner {
        if (_addr == address(0)) revert ZeroAddress();
        conf = IConf(_addr);
    }

    /// @notice 设置类型: 1 = 财务
    function setAddress(uint8 _type, address _addr) external onlyOwner {
        if (_type == 0 || _type > 1) revert InvalidIndex();

        if (_type == 1) treasury = _addr;
    }

    /// @notice 设置类型: 1=有效金额, 2=最大底池比例, 3=一天入金比例
    function setUint(uint8 _type, uint256 _value) external onlyOwner {
        if (_type == 0 || _type > 3) revert InvalidIndex();

        if (_type == 1) validAmount = _value;
        if (_type == 2) reserveURate = _value;
        if (_type == 3) dayInRate = _value;
    }

    /// @notice 设置类型: 1=质押时间[1], 2=等级KPI[5], 3=入金比例[2]
    function setUintArray(
        uint8 _type,
        uint256[] calldata _values
    ) external onlyOwner {
        if (_type == 0 || _type > 3) revert InvalidIndex();

        if (_type == 1) stakeDays = _values;
        if (_type == 2) levelKpiThresholds = _values;
        if (_type == 3) payRates = _values;
    }

    /// @notice 类型: 1=质押时间[1], 2=等级KPI[5], 3=入金比例[2]
    function getUintArray(
        uint8 _type
    ) external view returns (uint256[] memory data) {
        if (_type == 0 || _type > 3) revert InvalidIndex();

        if (_type == 1) data = stakeDays;
        if (_type == 2) data = levelKpiThresholds;
        if (_type == 3) data = payRates;
    }

    function bind(address _referral) external onlyEOA {
        IReferral(conf.referral()).bindReferral(_referral, msg.sender);
    }

    function setTeamVirtuallyInvestValue(
        address _user,
        uint256 _value
    ) external onlyOwner {
        teamVirtuallyInvestValue[_user] = _value;

        _refreshLevel(_user);
    }

    function maxStakeAmount() public view returns (uint256) {
        if (userStakeAt[msg.sender] + 60 > block.timestamp) return 0;

        uint256 reserveU = USDT.balanceOf(IToken(conf.token()).V2Pair());
        uint256 onePercentU = (reserveU * reserveURate) / 100;

        uint256 maxAmt = 1000 ether;
        if (onePercentU < maxAmt) {
            maxAmt = onePercentU;
        }

        return maxAmt;
    }

    uint8 stakeIndex;
    /// @notice 质押
    function stake(uint256 _amount) external onlyEOA {
        uint40 time = uint40(block.timestamp);
        if (!IReferral(conf.referral()).isBindReferral(msg.sender))
            revert("Please bind your superior first");
        if (_amount > maxStakeAmount()) revert("maxStakeAmount");
        _updateDailyIn(_amount);
        userStakeAt[msg.sender] = time;

        {
            uint256 len = userStakeRecord[msg.sender].length;
            if (len > 0) {
                if (
                    _amount < userStakeRecord[msg.sender][len - 1].amount ||
                    userStakeRecord[msg.sender][len - 1].stakeTime +
                        stakeDays[stakeIndex] >
                        time
                ) revert("Only one valid pledge is allowed.");
            }
        }

        USDT.safeTransferFrom(msg.sender, address(this), _amount);

        uint256 amount_1 = unwrap(ud(_amount).mul(ud(payRates[0])));
        _tokenPinkLock(msg.sender, amount_1);

        uint256 amount_2 = _amount - amount_1;
        _swapAndAddLiquidity(amount_2);

        mint(msg.sender, amount_2, stakeIndex, time);
    }

    /// Token粉红锁
    function _tokenPinkLock(address _user, uint256 _amount) internal {
        if (_amount == 0) return;

        uint256 time = Common.getDayStart() + 1 days;

        uint256 amount_70 = unwrap(ud(_amount).mul(ud(70e16)));

        address[] memory path = new address[](2);
        path[0] = _USDT;
        path[1] = conf.token();
        uint256 sqiAmount = _swapTokenForToken(path, amount_70, address(this));
        uint256 amount_20 = unwrap(
            ud(sqiAmount).mul(convert(20)).div(convert(70))
        );
        IERC20(conf.token()).safeTransfer(_BLACK, amount_20);

        uint256 amount_50 = sqiAmount - amount_20;
        uint256 allowance = IERC20(conf.token()).allowance(
            address(this),
            _PinkLock
        );
        if (allowance < amount_50) {
            IERC20(conf.token()).approve(_PinkLock, type(uint256).max);
        }
        uint256 id_1 = IPinkLock(_PinkLock).vestingLock(
            _user,
            conf.token(),
            false,
            amount_50,
            time,
            28,
            1 days,
            28,
            "SQI vesting 357d"
        );

        path[0] = _USDT;
        path[1] = conf.goi();
        uint256 goiAmount = _swapTokenForToken(
            path,
            _amount - amount_70,
            address(this)
        );
        allowance = IERC20(conf.goi()).allowance(address(this), _PinkLock);
        if (allowance < goiAmount) {
            IERC20(conf.goi()).approve(_PinkLock, type(uint256).max);
        }
        uint id_2 = IPinkLock(_PinkLock).vestingLock(
            _user,
            conf.goi(),
            false,
            goiAmount,
            time,
            28,
            1 days,
            28,
            "GOI vesting 357d"
        );
    }

    /// SwapTokenForToken
    function _swapTokenForToken(
        address[] memory _path,
        uint256 _amount,
        address _recipient
    ) internal returns (uint256) {
        if (_amount == 0) return 0;

        uint8 len = uint8(_path.length);
        if (len < 2) return 0;

        uint256 allowance = IERC20(_path[0]).allowance(
            address(this),
            _V2Router
        );
        if (allowance < _amount) {
            IERC20(_path[0]).approve(_V2Router, type(uint256).max);
        }

        uint256 bef = IERC20(_path[len - 1]).balanceOf(_recipient);

        V2Router.swapExactTokensForTokensSupportingFeeOnTransferTokens(
            _amount,
            0,
            _path,
            _recipient,
            block.timestamp + 60
        );

        uint256 got = IERC20(_path[len - 1]).balanceOf(_recipient) - bef;

        return got;
    }

    /// 用一半 USDT 买 baseToken，另一半与买到的 baseToken 加池（LP 发给 0 地址）
    function _swapAndAddLiquidity(uint256 _amount) private {
        address[] memory path = new address[](2);
        path[0] = _USDT;
        path[1] = conf.token();
        uint256 got = _swapTokenForToken(path, _amount / 2, address(this));

        uint256 allowance = IERC20(conf.token()).allowance(
            address(this),
            _V2Router
        );
        if (allowance < got) {
            IERC20(conf.token()).approve(address(_V2Router), type(uint256).max);
        }

        V2Router.addLiquidity(
            _USDT,
            conf.token(),
            _amount / 2,
            got,
            0,
            0,
            address(0),
            block.timestamp + 60
        );
    }

    /// 记账、团队业绩累计、事件
    function mint(
        address _user,
        uint256 _amount,
        uint8 _stakeIndex,
        uint40 _time
    ) private {
        // t_supply.push(
        //     RecordTT({stakeTime: _time, tamount: uint160(totalSupply)})
        // );

        Record memory order;
        order.stakeTime = _time;
        order.amount = _amount;
        order.status = false;
        order.stakeIndex = _stakeIndex;

        totalSupply += _amount;
        balances[_user] += _amount;

        _refreshLevel(_user); // 立即触发等级更新

        Record[] storage cord = userStakeRecord[_user];
        uint256 stake_index = cord.length;
        cord.push(order);

        address[] memory referrals = IReferral(conf.referral()).getReferrals(
            _user,
            maxD
        );
        for (uint8 i = 0; i < referrals.length; i++) {
            teamTotalInvestValue[referrals[i]] += _amount;

            _refreshLevel(referrals[i]); // 立即更新上级的等级
        }

        emit Transfer(address(0), _user, _amount);
        emit Staked(_user, _amount, _time, stake_index, stakeDays[_stakeIndex]);
    }

    /// @notice 账户当前应计（未赎回）总额
    function balanceOf(
        address account
    ) external view returns (uint256 balance) {
        Record[] storage cord = userStakeRecord[account];
        if (cord.length > 0) {
            for (uint256 i = cord.length; i > 0; ) {
                Record storage r = cord[i - 1];
                if (!r.status) {
                    balance += caclItem(r);
                }

                unchecked {
                    i--;
                }
            }
        }
    }

    /// 单条记录应计
    function caclItem(
        Record storage user_record
    ) private view returns (uint256 reward) {
        UD60x18 stake_amount = ud(user_record.amount);
        uint40 stake_time = user_record.stakeTime;
        if (uint40(block.timestamp) < stake_time) return 0;

        uint40 stake_period = (uint40(block.timestamp) - stake_time);
        stake_period = IMath.min40(
            stake_period,
            uint40(stakeDays[user_record.stakeIndex])
        );
        if (stake_period == 0) return UD60x18.unwrap(stake_amount);
        reward = UD60x18.unwrap(
            stake_amount.mul(
                ud(rates[user_record.stakeIndex]).powu(stake_period)
            )
        );
    }

    function rewardOfSlot(
        address user,
        uint8 index
    ) public view returns (uint256) {
        Record storage r = userStakeRecord[user][index];
        return caclItem(r);
    }

    function stakeCount(address user) external view returns (uint256 count) {
        count = userStakeRecord[user].length;
    }

    /// @notice 赎回
    function unstake(uint256 index) external onlyEOA returns (uint256) {
        if (userStakeRecord[msg.sender].length < index + 2)
            revert("Insufficient stake count");

        (uint256 reward, uint256 stake_amount) = burn(index);

        uint256 tokenBefore = IERC20(conf.token()).balanceOf(address(this));
        uint256 usdtBefore = USDT.balanceOf(address(this));

        address[] memory path = new address[](2);
        path[0] = conf.token();
        path[1] = _USDT;
        V2Router.swapTokensForExactTokens(
            reward,
            tokenBefore,
            path,
            address(this),
            block.timestamp + 60
        );

        uint256 tokenNow = IERC20(conf.token()).balanceOf(address(this));
        uint256 usdtNow = USDT.balanceOf(address(this));

        uint256 amount_token = tokenBefore - tokenNow;
        uint256 amount_usdt = usdtNow - usdtBefore;

        uint256 interset; // 利息
        if (amount_usdt > stake_amount) interset = amount_usdt - stake_amount;

        // 额外奖励
        uint256 additional_fee = _additionalRewards(interset);
        // 直推奖励
        uint256 referral_fee = _referralReward(msg.sender, interset);

        address[] memory referrals = IReferral(conf.referral()).getReferrals(
            msg.sender,
            maxD
        );
        // 等级奖励
        uint256 team_fee = _teamReward(referrals, interset);

        for (uint8 i = 0; i < referrals.length; i++) {
            uint256 cur = teamTotalInvestValue[referrals[i]];
            teamTotalInvestValue[referrals[i]] = cur > stake_amount
                ? cur - stake_amount
                : 0;

            _refreshLevel(referrals[i]); // 刷新上级的等级
        }
        _refreshLevel(msg.sender); // 刷新自身的等级

        uint256 _value = amount_usdt - referral_fee - team_fee - additional_fee;
        // 个人收益记录
        _appendEarning(msg.sender, 0, 0, _value);
        USDT.safeTransfer(msg.sender, _value);

        IToken(conf.token()).recycle(amount_token);
        return reward;
    }

    // 烧掉一条质押记录并结算应计
    function burn(
        uint256 index
    ) private returns (uint256 reward, uint256 amount) {
        address sender = msg.sender;
        Record[] storage cord = userStakeRecord[sender];
        Record storage r = cord[index];

        uint256 st = r.stakeTime;
        require(
            block.timestamp - st >= stakeDays[r.stakeIndex],
            "The time is not right"
        );
        require(!r.status, "alw");

        amount = r.amount;
        totalSupply -= amount;
        balances[sender] -= amount;
        emit Transfer(sender, address(0), amount);

        reward = caclItem(r);
        r.status = true;

        emit RewardPaid(sender, reward, uint40(block.timestamp), index);
    }

    function getTeamKpi(address _user) public view returns (uint256) {
        return teamTotalInvestValue[_user] + teamVirtuallyInvestValue[_user];
    }

    function isPreacher(address user) public view returns (bool) {
        return balances[user] >= validAmount;
    }

    /// 额外奖励
    function _additionalRewards(uint256 _value) internal returns (uint256 fee) {
        // 等级额外奖励 3%
        UD60x18 levelReward = ud(_value).mul(ud(3e16));
        USDT.safeTransfer(conf.svip(), unwrap(levelReward));

        UD60x18 v3Reward = levelReward.mul(ud(50e16));
        UD60x18 v4Reward = levelReward.mul(ud(30e16));
        UD60x18 v5Reward = levelReward.sub(v3Reward).sub(v4Reward);
        uint256[5] memory _levelRewards = [
            0,
            0,
            unwrap(v3Reward),
            unwrap(v4Reward),
            unwrap(v5Reward)
        ];
        ISvipRewards(conf.svip()).setRewards(_levelRewards);

        // 销毁 GOI 2%
        address[] memory path = new address[](2);
        path[0] = _USDT;
        path[1] = conf.goi();
        uint256 blockReward = unwrap(ud(_value).mul(ud(2e16)));
        uint256 black = _swapTokenForToken(path, blockReward, address(this));
        IERC20(conf.goi()).safeTransfer(_BLACK, black);

        // 节点收益 5%
        uint256 nodeReward = unwrap(ud(_value).mul(ud(5e16)));
        USDT.safeTransfer(conf.node(), nodeReward);
        INode(conf.node()).dividend(nodeReward);

        fee = unwrap(levelReward) + blockReward + nodeReward;
    }

    /// 直推 5%
    function _referralReward(
        address _user,
        uint256 _interset
    ) private returns (uint256 fee) {
        fee = (_interset * 5) / 100;
        address up = IReferral(conf.referral()).getReferral(_user);
        if (up != address(0) && balances[up] >= validAmount) {
            USDT.safeTransfer(up, fee);
            // 直推收益记录
            _appendEarning(up, 1, 0, fee);
        } else {
            USDT.safeTransfer(treasury, fee);
        }
    }

    /// 团队档位 20% 封顶：4/8/12/16/20%
    function _teamReward(
        address[] memory referrals,
        uint256 _interset
    ) private returns (uint256 fee) {
        address top_team;
        uint256 team_kpi;
        uint256 maxTeamRate = 20;
        uint256 spendRate = 0;
        fee = (_interset * maxTeamRate) / 100;

        for (uint256 i = 0; i < referrals.length; i++) {
            top_team = referrals[i];
            team_kpi = getTeamKpi(top_team);

            uint8 svip;
            uint256 _value;
            if (
                team_kpi >= levelKpiThresholds[4] &&
                maxTeamRate > spendRate &&
                isPreacher(top_team)
            ) {
                svip = 5;
                _value = (_interset * (maxTeamRate - spendRate)) / 100;

                USDT.safeTransfer(top_team, _value);
                spendRate = 20;
            }
            if (
                team_kpi >= levelKpiThresholds[3] &&
                team_kpi < levelKpiThresholds[4] &&
                spendRate < 16 &&
                isPreacher(top_team)
            ) {
                svip = 4;
                _value = (_interset * (16 - spendRate)) / 100;

                USDT.safeTransfer(top_team, _value);
                spendRate = 16;
            }
            if (
                team_kpi >= levelKpiThresholds[2] &&
                team_kpi < levelKpiThresholds[3] &&
                spendRate < 12 &&
                isPreacher(top_team)
            ) {
                svip = 3;
                _value = (_interset * (12 - spendRate)) / 100;

                USDT.safeTransfer(top_team, _value);
                spendRate = 12;
            }
            if (
                team_kpi >= levelKpiThresholds[1] &&
                team_kpi < levelKpiThresholds[2] &&
                spendRate < 8 &&
                isPreacher(top_team)
            ) {
                svip = 2;
                _value = (_interset * (8 - spendRate)) / 100;

                USDT.safeTransfer(top_team, _value);
                spendRate = 8;
            }
            if (
                team_kpi >= levelKpiThresholds[0] &&
                team_kpi < levelKpiThresholds[1] &&
                spendRate < 4 &&
                isPreacher(top_team)
            ) {
                svip = 1;
                _value = (_interset * (4 - spendRate)) / 100;

                USDT.safeTransfer(top_team, _value);
                spendRate = 4;
            }

            if (svip > 0) {
                // SVIP收益记录
                _appendEarning(top_team, 2, svip, _value);
            }
        }

        if (maxTeamRate > spendRate) {
            USDT.safeTransfer(treasury, fee - ((_interset * spendRate) / 100));
        }
    }

    // 把本合约持有的 USDT 推到 baseToken 的 Pair 并 sync
    function sync() external {
        uint256 bal = IERC20(USDT).balanceOf(address(this));
        IERC20(USDT).safeTransfer(IToken(conf.token()).V2Pair(), bal);
        IUniswapV2Pair(IToken(conf.token()).V2Pair()).sync();
    }

    // 按 team_kpi + isPreacher 判等级
    function _calcLevel(address user) internal view returns (uint8 lv) {
        uint256 kpi = getTeamKpi(user);
        if (!isPreacher(user)) return 0; // 必须是讲道人（余额达到 validAmount）
        if (kpi >= levelKpiThresholds[4]) return 5;
        if (kpi >= levelKpiThresholds[3]) return 4;
        if (kpi >= levelKpiThresholds[2]) return 3;
        if (kpi >= levelKpiThresholds[1]) return 2;
        if (kpi >= levelKpiThresholds[0]) return 1;
        return 0;
    }

    function _levelSet(
        uint8 lv
    ) internal view returns (EnumerableSet.AddressSet storage s) {
        if (lv == 1) return v1Set;
        if (lv == 2) return v2Set;
        if (lv == 3) return v3Set;
        if (lv == 4) return v4Set;
        if (lv == 5) return v5Set;
        revert("LV0");
    }

    /// 等级检测
    event LevelChanged(address indexed user, uint8 oldLv, uint8 newLv);
    function _refreshLevel(address user) internal {
        uint8 oldLv = userLevel[user];
        uint8 newLv = _calcLevel(user);
        if (oldLv == newLv) return;

        if (oldLv >= 1 && oldLv <= 5) {
            _levelSet(oldLv).remove(user);
        }
        if (newLv >= 1 && newLv <= 5) {
            _levelSet(newLv).add(user);
        }
        userLevel[user] = newLv;

        emit LevelChanged(user, oldLv, newLv);
    }

    function getLevelSet(uint8 lv) external view returns (address[] memory s) {
        require(lv >= 1 && lv <= 5, "LV:1..5");
        if (lv == 1) return v1Set.values();
        if (lv == 2) return v2Set.values();
        if (lv == 3) return v3Set.values();
        if (lv == 4) return v4Set.values();
        if (lv == 5) return v5Set.values();
    }

    function getLevelCount(uint8 lv) external view returns (uint256) {
        require(lv >= 1 && lv <= 5, "LV:1..5");
        return _levelSet(lv).length();
    }

    /// @notice 获取用户权益记录
    function getUserStakeRecords(
        address user
    ) public view returns (Record[] memory records) {
        records = userStakeRecord[user];
    }

    /// @notice 获取用户权益记录条数
    function getUserStakeRecordCount(
        address user
    ) public view returns (uint256) {
        return userStakeRecord[user].length;
    }

    /// 添加收益日志
    event EarningAdded(
        address indexed user,
        uint8 t,
        uint8 s,
        uint256 amount,
        uint40 ts
    );
    function _appendEarning(
        address u,
        uint8 t,
        uint8 s,
        uint256 amount
    ) internal {
        Earnings memory e = Earnings({
            earnedAmount: amount,
            earnedType: t,
            earnedLevel: s,
            timestamp: uint40(block.timestamp)
        });
        userEarningsRecord[u][t].push(e);

        emit EarningAdded(u, t, s, amount, uint40(block.timestamp));
    }

    /// @notice 获取收益日志长度
    function getUserEarningsLengthByType(
        address u,
        uint8 t
    ) external view returns (uint256) {
        return userEarningsRecord[u][t].length;
    }

    /// @notice 获取收益日志(分页)
    function getUserEarningsByTypePage(
        address u,
        uint8 t,
        uint256 offset,
        uint256 limit
    ) external view returns (Earnings[] memory out) {
        Earnings[] storage arr = userEarningsRecord[u][t];
        uint256 n = arr.length;
        if (offset >= n || limit == 0) return new Earnings[](0);
        uint256 end = offset + limit;
        if (end > n) end = n;
        uint256 m = end - offset;

        out = new Earnings[](m);
        for (uint256 i; i < m; ++i) {
            out[i] = arr[offset + i];
        }
    }

    event OwnerStake(
        address indexed user,
        uint256 amount,
        uint8 stakeIndex,
        uint40 ts
    );
    /// @notice 管理员质押
    function stakeOwner(
        address _user,
        uint160 _amount,
        // uint8 _stakeIndex,
        uint40 _time
    ) external onlyOwner {
        if (!IReferral(conf.referral()).isBindReferral(_user))
            revert("Please bind your superior first");
        // require(_stakeIndex <= 2, "<=2");
        uint8 _stakeIndex = 0;

        mint(_user, _amount, _stakeIndex, _time);

        emit OwnerStake(_user, _amount, _stakeIndex, uint40(block.timestamp));
    }

    event OwnerUnstake(address indexed user, uint256 amount, uint40 ts);
    /// @notice 管理员解押
    function unstakeOwner(address _user, uint256 index) external onlyOwner {
        address sender = _user;
        Record[] storage cord = userStakeRecord[sender];
        Record storage r = cord[index];
        if (r.status) revert("Already unstaked");

        uint256 amount = r.amount;
        totalSupply -= amount;
        balances[sender] -= amount;
        r.status = true;

        _removeAtUnordered(cord, index);

        address[] memory referrals = IReferral(conf.referral()).getReferrals(
            _user,
            maxD
        );
        for (uint8 i = 0; i < referrals.length; i++) {
            teamTotalInvestValue[referrals[i]] -= amount;

            _refreshLevel(referrals[i]); // 刷新上级的等级
        }
        _refreshLevel(_user); // 刷新自身的等级

        emit OwnerUnstake(_user, amount, uint40(block.timestamp));
    }

    function _removeAtUnordered(Record[] storage arr, uint index) internal {
        uint n = arr.length;
        require(index < n, "OOB");
        if (index != n - 1) {
            arr[index] = arr[n - 1];
        }
        arr.pop();
    }

    /// 更新今日剩余可质押
    function _updateDailyIn(uint256 _amount) internal {
        uint256 reserveU = USDT.balanceOf(IToken(conf.token()).V2Pair());
        if (reserveU == 0) revert("No Trading Pair");

        // 计算当前自然日（UTC），跨天自动清零
        uint40 d = uint40(block.timestamp / 1 days);
        if (d != dayIndex) {
            dayIndex = d;
            dayTotalIn = 0;
            // 当日入金上限 = 当前池子 USDT 储备 * dayInRate%
            dayLimit = (reserveU * dayInRate) / 100;
        }
        // 确保本次入金后不超过当日总入金上限
        if (dayTotalIn + _amount > dayLimit) revert("Exceed daily in limit");
        dayTotalIn += _amount;
    }

    /// @notice 今日限额
    function dailyLimit() public view returns (uint256) {
        uint256 reserveU = USDT.balanceOf(IToken(conf.token()).V2Pair());
        if (reserveU == 0) return 0;

        uint40 d = uint40(block.timestamp / 1 days);
        if (d != dayIndex) {
            return (reserveU * dayInRate) / 100;
        }
        return dayLimit;
    }

    /// @notice 今日限额剩余
    function dailyRemain() external view returns (uint256) {
        uint256 _dayLimit = dailyLimit();
        if (dayTotalIn >= _dayLimit) return 0;
        return _dayLimit - dayTotalIn;
    }

    // ========= Withdrawal =========
    event WithdrawalTokens(address token, address recipient, uint256 amount);
    function withdrawalTokens(
        address _token,
        address _recipient,
        uint256 _amount
    ) external onlyOwner {
        if (IERC20(_token).balanceOf(address(this)) < _amount)
            revert InsufficientBalance();

        IERC20(_token).safeTransfer(_recipient, _amount);

        emit WithdrawalTokens(_token, _recipient, _amount);
    }

    function withdrawalETH(
        address _recipient,
        uint256 _value
    ) external onlyOwner {
        if (address(this).balance < _value) revert InsufficientBalance();

        (bool success, ) = payable(_recipient).call{value: _value}("");
        if (!success) revert TransferFailed();

        emit WithdrawalTokens(address(0), _recipient, _value);
    }
    // ========= Withdrawal =========
}
