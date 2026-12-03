// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title GDCMain
/// @notice GDC 主业务合约：入金、算力、按算力分红、分红资格、代投、数据迁移。
///         接收 GDCToken 转来的卖出推荐/节点 BNB，在同一交易内按入金规则即时发放。
///         每日燃烧由 GDCToken 执行，回调本合约登记轮次与按算力分发的 GDC。
/// @dev 依赖：
///         - GDCToken（代币 + 禁买 + 卖出识别）
///         - R.sol（Referrals，推荐关系）
///         推荐关系本身不在这里，走外部 Referrals。

// ---------------------------------------------------------------------------
// 接口
// ---------------------------------------------------------------------------

interface IERC20Token {
    function transfer(address to, uint256 amount) external returns (bool);
    function balanceOf(address account) external view returns (uint256);
    function approve(address spender, uint256 amount) external returns (bool);
    function pair() external view returns (address);
    function referrals() external view returns (address);
    function companyAccount() external view returns (address);
    function rewardAccount() external view returns (address);
    function totalSold(address account) external view returns (uint256);
    function transferWhitelist(address account) external view returns (bool);
    function blacklist(address account) external view returns (bool);
    function isLiquidityPool(address account) external view returns (bool);
    /// @notice 代币合约登记的最近交易区块，用于入金/卖出共用同区块限频。
    function lastTradeBlock(address account) external view returns (uint256);
}

interface IReferrals {
    function getReferral(address account) external view returns (address);
    function isBindReferral(address account) external view returns (bool);
    function bindReferralByDealer(address referral, address user) external;
    function getReferrals(address account, uint256 num) external view returns (address[] memory);
    /// @notice 关系树根地址；没有上级的入金用户默认挂到它下面。
    function rootAddress() external view returns (address);
}

interface IUniswapV2Router02 {
    function WETH() external pure returns (address);
    function swapExactETHForTokensSupportingFeeOnTransferTokens(
        uint256 amountOutMin,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external payable;
    function addLiquidityETH(
        address token,
        uint256 amountTokenDesired,
        uint256 amountTokenMin,
        uint256 amountETHMin,
        address to,
        uint256 deadline
    ) external payable returns (uint256 amountToken, uint256 amountETH, uint256 liquidity);
}

interface IUniswapV2Pair {
    function balanceOf(address account) external view returns (uint256);
    function transfer(address to, uint256 value) external returns (bool);
    function sync() external;
}

// ---------------------------------------------------------------------------
// Ownable
// ---------------------------------------------------------------------------

abstract contract Ownable {
    error OWNABLE_ERROR();

    address private _owner;

    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);

    constructor(address initialOwner) {
        if (initialOwner == address(0)) revert OWNABLE_ERROR();
        _owner = initialOwner;
        emit OwnershipTransferred(address(0), initialOwner);
    }

    modifier onlyOwner() {
        if (msg.sender != _owner) revert OWNABLE_ERROR();
        _;
    }

    function owner() public view returns (address) {
        return _owner;
    }

    function transferOwnership(address newOwner) public onlyOwner {
        if (newOwner == address(0)) revert OWNABLE_ERROR();
        address oldOwner = _owner;
        _owner = newOwner;
        emit OwnershipTransferred(oldOwner, newOwner);
    }
}

// ---------------------------------------------------------------------------
// 主业务合约
// ---------------------------------------------------------------------------

contract GDCMain is Ownable {
    error Reentrancy();
    error UnexpectedBnb();
    error InvalidDepositAmount();
    error InvalidBeneficiary();
    error UnauthorizedRelayer();
    error DepositRefAlreadyProcessed();
    error MigrationSealed();
    error MigrationLengthMismatch();
    error MigrationBatchTooLarge();
    error InvalidRewardPerBatch();
    error ZeroAddress();
    error RelayerAlreadySet();
    error OnlyGdcToken();
    error InvalidRewardValue();
    error ContractDepositNotAllowed();
    error SameBlockTrade();
    error Blacklisted(address account);
    error PendingDistribution();
    error InvalidDeflationNotification();
    error NotDistributor();
    error InvalidLpRecipient();
    error NoReserveDividend();
    error InvalidReserveDividend();

    // ---- 入金 / 卖出拆分比例 ----
    uint256 private constant REFERRAL_RATIO = 26;
    uint256 private constant REWARD_RATIO = 4;
    uint256 private constant NODE_RATIO = 15;
    uint256 private constant LP_RATIO = 55;
    uint256 private constant REFERRAL_DEPTH = 15;
    uint256 private constant NODE_REWARD_DEPTH = 30;

    uint256 private constant BASE_PERCENT = 10_000;
    uint256 private constant BNB_PAYOUT_GAS = 50_000;

    // ---- 通缩参数 ----
    uint256 private constant COMPENSATION_START_ROUND = 7;
    uint256 private constant COMPENSATION_CAP_ROUNDS = 200;

    uint256 private constant DEFLATION_ELIGIBILITY_ROUNDS = 30;
    uint256 private constant QUALIFIED_SELL_RATIO = 15;
    uint256 private constant MAX_MIGRATION_BATCH = 200;
    uint256 private constant MAX_REWARD_PER_BATCH = 200;

    address public constant DEAD = 0x000000000000000000000000000000000000dEaD;
    address public constant ROUTER_ADDR = 0x10ED43C718714eb63d5aA57B78B54704E256024E;
    address public constant WBNB_ADDR = 0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c;

    // ---- 外部依赖 ----
    IERC20Token public immutable gdc;
    IReferrals public immutable referrals;
    /// @notice R.sol 的关系树根地址（R.sol 里无 setter，部署时读一次即可）。
    address public immutable rootAddress;
    IUniswapV2Router02 public immutable ROUTER;
    address public immutable WBNB;
    address public immutable pair;

    // ---- 代投钱包：owner 设置一次后锁定 ----
    address public relayer;
    bool private _relayerSet;

    // ---- 入金额度 ----
    uint256 public minAmount;
    uint256 public maxAmount;

    /// @notice 入金加池产生的 LP 收款地址（管理员地址）；owner 可改，部署时默认为部署者。
    address public lpRecipient;

    /// @notice 入金区块记录；与代币的 lastTradeBlock 共同实现「入金/卖出共用一个区块额度」。
    mapping(address => uint256) public lastDepositBlock;

    // ---- 算力 ----
    mapping(address => uint256) public userPower;
    uint256 public totalPower;
    mapping(address => uint256) public userDepositPower;
    uint256 public totalDepositPower;

    // ---- 分红轮次：由代币每日通缩回调同步 ----
    uint256 public deflationCount;
    /// @notice 分红资格轮次；每日通缩轮和预留卖出分红轮都会推进一次。
    uint256 public eligibilityRound;

    // ---- 分红进度 ----
    uint256 public originalDeflationReward;
    uint256 public distributionRemaining;
    uint256 public totalPowerSnapshot;
    address[] public lpHolders;
    uint256 public lpHoldersLengthSnapshot;
    uint256 public lpHolderIndex;
    uint256 public distributionId;
    /// @notice 每笔池底卖出产生的 85% GDC 累计池；当前轮分发期间仍可继续累积到下一轮。
    uint256 public pendingReserveDividend;
    /// @notice 当前正在分发的是否为预留卖出分红。
    bool public reserveDistributionRound;
    mapping(address => uint256) public userPowerSnapshotId;
    mapping(address => uint256) public userPowerAtSnapshot;
    mapping(address => bool) public isLpHolder;

    // ---- 分红调用白名单：只有白名单可调用按算力分发 ----
    mapping(address => bool) public distributeWhitelist;

    // ---- 用户 / 门闸 ----
    mapping(address => bool) public hasDeposited;
    mapping(address => uint256) public effectiveReferralCount;

    // ---- 累计实收奖励：按奖励类型分别记账，任何人（含公司账户）都能查到 ----
    /// @notice 累计通过「推荐奖」路径实收的 BNB；公司名下的是不合格层、链尾剩余等代收部分。
    mapping(address => uint256) public referralRewardBNB;
    /// @notice 累计通过「节点极差」路径实收的 BNB；公司名下的是节点剩余。
    mapping(address => uint256) public nodeRewardBNB;
    /// @notice 累计通过「每日通缩分红」实收的 GDC；被销毁的份额不计入。
    mapping(address => uint256) public dividendGDC;

    enum NodeLevel { None, Small, Big, Agent, Super, Operation }
    mapping(address => NodeLevel) public nodeLevel;

    // ---- 分红资格 ----
    mapping(address => uint256) public firstDepositDeflationCount;
    mapping(address => uint256) public deflationSellBase;
    mapping(address => uint256) public deflationSellCycleStartCount;
    mapping(address => uint256) public consumedSellBaseline;

    // ---- 代投 / 迁移 ----
    mapping(bytes32 => bool) public processedDepositRefs;
    bool public migrationSealed;

    bool private _swapping;

    // ---- 事件 ----
    event Deposit(address indexed user, uint256 amount, uint256 powerAdded);
    event DepositFor(address indexed relayer, address indexed beneficiary, uint256 amount, uint256 powerAdded);
    event DepositForClaim(address indexed relayer, address indexed beneficiary, uint256 amount, bytes32 indexed refId, uint256 powerAdded);
    event DistributeLpRewards(uint256 indexed totalPower_, uint256 indexed proportion, uint256 indexed amount);
    event DistributionRemainderReturned(uint256 amount);
    event ReferralRewardAccumulated(address indexed recipient, uint8 indexed level, uint256 amount);
    event NodeRewardDistributed(address indexed user, address indexed node, uint8 level, uint256 diffRate, uint256 amount);
    event NodeRewardRemainder(address indexed user, uint256 amount);
    event SellRewardsDistributed(address indexed seller, uint256 referralBNB, uint256 nodeBNB);
    event BnbPayoutFallback(address indexed intendedRecipient, uint256 amount);
    event LpLeftoverReturned(address indexed user, uint256 amount);
    event LpForwarded(address indexed user, address indexed recipient, uint256 amount);
    event LpRecipientUpdated(address indexed previousRecipient, address indexed newRecipient);
    event DeflationSellBaseIncreased(address indexed user, uint256 amount, uint256 newBase, uint256 cycleStart);
    event DailyDeflationReceived(uint256 indexed round, uint256 rewardAmount, uint256 distributionId);
    event ReserveDividendAccumulated(uint256 amount, uint256 pendingAmount);
    event ReserveDistributionStarted(uint256 amount, uint256 distributionId);
    event QualifiedSellCleared(address indexed user, uint256 sellBase, uint256 newSells, uint256 deflationCount);
    event DistributeWhitelistUpdated(address indexed account, bool enabled);
    event UserStateMigrated(address indexed user, uint256 batchIndex);
    event MigrationSealedEvent();
    event RelayerSet(address indexed relayer);

    modifier nonReentrant() {
        if (_swapping) revert Reentrancy();
        _swapping = true;
        _;
        _swapping = false;
    }

    constructor(address gdc_) Ownable(msg.sender) {
        if (gdc_ == address(0)) revert ZeroAddress();
        gdc = IERC20Token(gdc_);

        ROUTER = IUniswapV2Router02(ROUTER_ADDR);
        referrals = IReferrals(gdc.referrals());
        rootAddress = referrals.rootAddress();
        if (companyAccount() == address(0) || rewardAccount() == address(0)) revert ZeroAddress();

        WBNB = WBNB_ADDR;
        pair = gdc.pair();

        // 授权 Router 动用本合约 GDC，用于加池
        gdc.approve(ROUTER_ADDR, type(uint256).max);

        minAmount = 0.1 ether;
        maxAmount = 3 ether;

        lpRecipient = msg.sender;

        hasDeposited[companyAccount()] = true;
        hasDeposited[rewardAccount()] = true;
    }

    /// @notice 收款配置统一来自 Token，保留原有查询 ABI，避免两份账户配置不同步。
    function companyAccount() public view returns (address) { return gdc.companyAccount(); }
    function rewardAccount() public view returns (address) { return gdc.rewardAccount(); }

    /// @notice 一次查完某地址三类奖励的累计实收额。
    function rewardSummary(address account)
        external
        view
        returns (uint256 referralBNB, uint256 nodeBNB, uint256 dividendGDCAmount)
    {
        return (referralRewardBNB[account], nodeRewardBNB[account], dividendGDC[account]);
    }

    /// @notice 仅 Token 可转入本次卖出推荐/节点奖；即时发放，不登记入金或增加算力。
    function onSellRewards(address seller, uint256 referralBNB, uint256 nodeBNB) external payable nonReentrant {
        if (msg.sender != address(gdc)) revert OnlyGdcToken();
        if (seller == address(0)) revert InvalidBeneficiary();
        if (msg.value != referralBNB + nodeBNB) revert InvalidRewardValue();

        _distributeReferralBNB(seller, referralBNB);
        _distributeNodeBNB(seller, nodeBNB);
        emit SellRewardsDistributed(seller, referralBNB, nodeBNB);
    }

    // -----------------------------------------------------------------------
    // 入金入口
    // -----------------------------------------------------------------------

    /// @notice 用户直接转 BNB 入金
    receive() external payable {
        uint256 value = msg.value;
        if (value == 0) return;

        if (_swapping) {
            if (msg.sender == address(ROUTER) || msg.sender == WBNB) return;
            if (msg.sender == tx.origin) {
                (bool ok, ) = payable(msg.sender).call{value: value}("");
                require(ok, "BNB transfer failed");
                return;
            }
            revert UnexpectedBnb();
        }

        // 需求 4.1：普通入金必须是交易发起地址本人；智能合约钱包需加入交易白名单。
        if (msg.sender != tx.origin && !gdc.transferWhitelist(msg.sender)) revert ContractDepositNotAllowed();

        if (!gdc.transferWhitelist(msg.sender) && (value < minAmount || value > maxAmount)) {
            (bool ok, ) = payable(msg.sender).call{value: value}("");
            require(ok, "BNB transfer failed");
            return;
        }

        uint256 powerAdded = _processDeposit(msg.sender, value);
        emit Deposit(msg.sender, value, powerAdded);
    }

    /// @notice 指定钱包代用户入金（算力记用户）
    function depositFor(address beneficiary) external payable nonReentrant {
        uint256 value = msg.value;
        if (value == 0) return;
        _validateDepositFor(beneficiary, value);
        uint256 powerAdded = _processDeposit(beneficiary, value);
        emit DepositFor(msg.sender, beneficiary, value, powerAdded);
    }

    /// @notice 幂等代投入金：同一 refId 只能成功一次（商城订单防重）
    function depositForClaim(address beneficiary, bytes32 refId) external payable nonReentrant {
        if (processedDepositRefs[refId]) revert DepositRefAlreadyProcessed();
        uint256 value = msg.value;
        if (value == 0) return;
        _validateDepositFor(beneficiary, value);
        processedDepositRefs[refId] = true;
        uint256 powerAdded = _processDeposit(beneficiary, value);
        emit DepositForClaim(msg.sender, beneficiary, value, refId, powerAdded);
    }

    function _validateDepositFor(address beneficiary, uint256 value) internal view {
        if (msg.sender != relayer) revert UnauthorizedRelayer();
        if (beneficiary == address(0)) revert InvalidBeneficiary();
        if (gdc.blacklist(msg.sender)) revert Blacklisted(msg.sender);
        if (!gdc.transferWhitelist(msg.sender) && (value < minAmount || value > maxAmount)) {
            revert InvalidDepositAmount();
        }
    }

    // -----------------------------------------------------------------------
    // 入金核心
    // -----------------------------------------------------------------------

    function _processDeposit(address beneficiary, uint256 value) internal returns (uint256 powerAdded) {
        _swapping = true;

        _checkDepositParticipants(beneficiary);
        _enforceDepositBlock();

        // 无推荐人时挂到关系树 rootAddress：R.sol 只要求推荐人是 root 或已有上级，因此这里不会失败。
        if (referrals.getReferral(beneficiary) == address(0)) {
            try referrals.bindReferralByDealer(rootAddress, beneficiary) {} catch {}
        }

        bool isFirstDeposit = !hasDeposited[beneficiary];
        if (isFirstDeposit) {
            hasDeposited[beneficiary] = true;
            firstDepositDeflationCount[beneficiary] = deflationCount;
            address referrer = referrals.getReferral(beneficiary);
            if (referrer != address(0)) {
                effectiveReferralCount[referrer] = effectiveReferralCount[referrer] + 1;
            }
        }

        // 算力：本金 + 后期补偿（7 轮后每轮 +1%，最多 +200%）
        userDepositPower[beneficiary] = userDepositPower[beneficiary] + value;
        totalDepositPower = totalDepositPower + value;

        uint256 compensationPower = 0;
        if (deflationCount > COMPENSATION_START_ROUND) {
            uint256 rounds = deflationCount - COMPENSATION_START_ROUND;
            if (rounds > COMPENSATION_CAP_ROUNDS) rounds = COMPENSATION_CAP_ROUNDS;
            compensationPower = (value * rounds * 100) / BASE_PERCENT;
        }
        uint256 totalUserPower = value + compensationPower;

        _snapshotUserPowerIfNeeded(beneficiary);
        userPower[beneficiary] = userPower[beneficiary] + totalUserPower;
        totalPower = totalPower + totalUserPower;
        powerAdded = totalUserPower;

        _addLpHolder(beneficiary);

        // 拆分：55% 加池 / 26% 推荐 / 15% 节点 / 4% 奖励账户
        uint256 referralAmount = (value * REFERRAL_RATIO) / 100;
        uint256 nodeAmount = (value * NODE_RATIO) / 100;
        uint256 rewardAmt = (value * REWARD_RATIO) / 100;
        uint256 lpAmount = (value * LP_RATIO) / 100;
        uint256 halfLp = lpAmount / 2;

        uint256 gdcBefore = gdc.balanceOf(address(this));
        uint256 tokenAmt = _swapEthForGdc(halfLp);
        (uint256 minted, uint256 ethUsed) = _addLiquidityEth(halfLp, tokenAmt);
        _forwardLp(minted);
        _returnGdcLeftover(gdcBefore);

        uint256 ethLeftover = halfLp - ethUsed;
        if (ethLeftover > 0) _sendBNB(companyAccount(), ethLeftover);

        _sendBNB(rewardAccount(), rewardAmt);
        _distributeReferralBNB(beneficiary, referralAmount);
        _distributeNodeBNB(beneficiary, nodeAmount);

        _swapping = false;
    }

    /// @notice 需求 7.3：黑名单地址不能入金，也不能作为代投受益人。
    function _checkDepositParticipants(address beneficiary) internal view {
        if (gdc.blacklist(tx.origin)) revert Blacklisted(tx.origin);
        if (gdc.blacklist(beneficiary)) revert Blacklisted(beneficiary);
    }

    /// @notice 需求 7.3：同一 tx.origin 每区块只能成功入金或卖出一次，合计一次；白名单豁免。
    function _enforceDepositBlock() internal {
        if (gdc.transferWhitelist(tx.origin)) return;
        if (lastDepositBlock[tx.origin] == block.number || gdc.lastTradeBlock(tx.origin) == block.number) {
            revert SameBlockTrade();
        }
        lastDepositBlock[tx.origin] = block.number;
    }

    // -----------------------------------------------------------------------
    // 每日燃烧分红登记（由 GDCToken 回调）
    // -----------------------------------------------------------------------

    /// @notice 代币每日燃烧后把分红 GDC 转回本合约并调用本方法登记当轮额度。
    ///         上一轮未分发完时拒绝新轮次，避免两轮资金混算。
    function onDailyDeflation(uint256 round, uint256 rewardAmount) external nonReentrant {
        if (msg.sender != address(gdc)) revert OnlyGdcToken();
        if (round != deflationCount + 1) revert InvalidDeflationNotification();
        if (originalDeflationReward != 0 || distributionRemaining != 0) revert PendingDistribution();

        deflationCount = round;
        eligibilityRound++;
        distributionId++;
        originalDeflationReward = rewardAmount;
        distributionRemaining = rewardAmount;
        lpHolderIndex = 0;
        reserveDistributionRound = false;

        // 需求 9：分母与持有人名单在「登记本轮」时固定，而不是等到首次发放。
        // 这样登记之后才入金的人既不是分子、也不会被算进分母，本轮额度能按登记时的算力分完。
        totalPowerSnapshot = totalPower;
        lpHoldersLengthSnapshot = lpHolders.length;

        emit DailyDeflationReceived(round, rewardAmount, distributionId);
    }

    /// @notice GDCToken 在每笔 2100 万池底模式卖出中登记 85% GDC；只累计，不阻塞连续卖出。
    /// @dev GDC 已由 ReserveDistributor 先转入本合约；余额必须覆盖当前轮剩余与全部累计额度。
    function onReserveDividend(uint256 amount) external nonReentrant {
        if (msg.sender != address(gdc)) revert OnlyGdcToken();
        if (amount == 0) revert InvalidRewardValue();
        uint256 nextPending = pendingReserveDividend + amount;
        if (gdc.balanceOf(address(this)) < distributionRemaining + nextPending) {
            revert InvalidReserveDividend();
        }
        pendingReserveDividend = nextPending;
        emit ReserveDividendAccumulated(amount, nextPending);
    }

    /// @notice 把当前累计的预留卖出奖励冻结成一轮；分发期间的新奖励继续累计到下一轮。
    function startReserveDistribution() external nonReentrant returns (uint256 amount) {
        if (!distributeWhitelist[msg.sender]) revert NotDistributor();
        if (originalDeflationReward != 0 || distributionRemaining != 0) revert PendingDistribution();
        amount = pendingReserveDividend;
        if (amount == 0) revert NoReserveDividend();

        pendingReserveDividend = 0;
        eligibilityRound++;
        distributionId++;
        originalDeflationReward = amount;
        distributionRemaining = amount;
        lpHolderIndex = 0;
        totalPowerSnapshot = totalPower;
        lpHoldersLengthSnapshot = lpHolders.length;
        reserveDistributionRound = true;

        emit ReserveDistributionStarted(amount, distributionId);
    }

    /// @notice 只有分红白名单可调用；按既有算力快照分批发放，调用者不能指定收款人。
    ///         batchSize 为本批最多发放人数。
    function distributeRewards(uint256 batchSize) external nonReentrant returns (uint256 usersProcessed) {
        if (!distributeWhitelist[msg.sender]) revert NotDistributor();
        if (batchSize == 0 || batchSize > MAX_REWARD_PER_BATCH) revert InvalidRewardPerBatch();
        return _executeDistribute(batchSize);
    }

    // -----------------------------------------------------------------------
    // 分红
    // -----------------------------------------------------------------------

    function _snapshotUserPowerIfNeeded(address user) internal {
        if (!_hasActiveDistributionRound()) return;
        if (userPowerSnapshotId[user] == distributionId) return;
        userPowerAtSnapshot[user] = userPower[user];
        userPowerSnapshotId[user] = distributionId;
    }

    function _distributionPowerFor(address user) internal view returns (uint256) {
        if (userPowerSnapshotId[user] == distributionId) {
            return userPowerAtSnapshot[user];
        }
        return userPower[user];
    }

    function _hasActiveDistributionRound() internal view returns (bool) {
        return originalDeflationReward > 0;
    }

    function _executeDistribute(uint256 batchSize) internal returns (uint256 usersProcessed) {
        if (originalDeflationReward > 0 && distributionRemaining == 0 && lpHolderIndex > 0) {
            _finalizeDistribution();
            return 0;
        }

        if (originalDeflationReward == 0 || distributionRemaining == 0) return 0;

        uint256 snapshotTotalPower = totalPowerSnapshot;
        uint256 snapshotLength = lpHoldersLengthSnapshot;

        // 登记时没有任何算力或没有持有人：本轮无人可分，整笔回池并结束本轮，避免轮次卡住。
        if (snapshotTotalPower == 0 || snapshotLength == 0) {
            _finalizeDistribution();
            return 0;
        }

        uint256 batch = batchSize;
        uint256 end = lpHolderIndex + batch;
        if (end > snapshotLength) end = snapshotLength;

        uint256 precision = 1e15;

        for (uint256 i = lpHolderIndex; i < end; i++) {
            address user = lpHolders[i];
            // 黑名单/池子不能作为分红收款人；跳过，未发部分最终回池，避免卡住批次。
            if (gdc.blacklist(user) || gdc.isLiquidityPool(user)) continue;
            uint256 userPowerAmount = _distributionPowerFor(user);
            if (userPowerAmount == 0) continue;

            uint256 rewardAmount = (originalDeflationReward * userPowerAmount) / snapshotTotalPower;
            rewardAmount = (rewardAmount / precision) * precision;

            if (rewardAmount > distributionRemaining) {
                rewardAmount = distributionRemaining;
            }

            // 分红前先同步「达标卖出」资格：本周期累计真实卖出达标则清空周期、恢复资格。
            _syncQualifiedSell(user);

            if (rewardAmount > 0) {
                address recipient = _isDeflationRewardEligible(user) ? user : DEAD;
                gdc.transfer(recipient, rewardAmount);
                distributionRemaining -= rewardAmount;
                if (recipient == user) {
                    dividendGDC[user] += rewardAmount;
                    _increaseDeflationSellBase(user, rewardAmount);
                }
            }

            uint256 proportion = (userPowerAmount * (100 * BASE_PERCENT)) / snapshotTotalPower;
            emit DistributeLpRewards(snapshotTotalPower, proportion, rewardAmount);
            usersProcessed++;

            if (distributionRemaining == 0) {
                _finalizeDistribution();
                return usersProcessed;
            }
        }

        lpHolderIndex = end;
        if (lpHolderIndex >= snapshotLength) {
            _finalizeDistribution();
        }
    }

    function _finalizeDistribution() internal {
        if (distributionRemaining > 0) {
            gdc.transfer(pair, distributionRemaining);
            IUniswapV2Pair(pair).sync();
            emit DistributionRemainderReturned(distributionRemaining);
        }
        distributionRemaining = 0;
        lpHolderIndex = 0;
        originalDeflationReward = 0;
        totalPowerSnapshot = 0;
        lpHoldersLengthSnapshot = 0;
        reserveDistributionRound = false;
    }

    // -----------------------------------------------------------------------
    // 分红资格
    // -----------------------------------------------------------------------

    function _isDeflationRewardEligible(address user) internal view returns (bool) {
        if (!hasDeposited[user]) return false;
        if (deflationSellBase[user] == 0) return true;
        return eligibilityRound <= deflationSellCycleStartCount[user] + DEFLATION_ELIGIBILITY_ROUNDS;
    }

    function _increaseDeflationSellBase(address user, uint256 amount) internal {
        if (amount == 0) return;
        uint256 oldBase = deflationSellBase[user];
        if (oldBase == 0) {
            deflationSellCycleStartCount[user] = eligibilityRound;
            consumedSellBaseline[user] = gdc.totalSold(user);
        }
        uint256 newBase = oldBase + amount;
        deflationSellBase[user] = newBase;
        emit DeflationSellBaseIncreased(user, amount, newBase, deflationSellCycleStartCount[user]);
    }

    /// @notice 从代币读取累计卖出，判定本周期是否达标（累计卖出 ≥ 分红基数 15%）。
    ///         达标即清空本周期记录，资格重新开始；下一次分红再开启新周期。
    function _syncQualifiedSell(address user) internal {
        uint256 sellBase = deflationSellBase[user];
        if (sellBase == 0) return;
        uint256 newSells = gdc.totalSold(user) - consumedSellBaseline[user];
        if (newSells * 100 >= sellBase * QUALIFIED_SELL_RATIO) {
            deflationSellBase[user] = 0;
            deflationSellCycleStartCount[user] = 0;
            consumedSellBaseline[user] = gdc.totalSold(user);
            emit QualifiedSellCleared(user, sellBase, newSells, eligibilityRound);
        }
    }

    // -----------------------------------------------------------------------
    // 推荐 / 节点奖励
    // -----------------------------------------------------------------------

    function _distributeReferralBNB(address user, uint256 totalBNB) internal {
        if (totalBNB == 0) return;

        uint8[15] memory rates = [uint8(2), 3, 3, 3, 5, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1];
        address[] memory chain = referrals.getReferrals(user, REFERRAL_DEPTH);

        uint256 distributed = 0;
        for (uint256 i = 0; i < chain.length; i++) {
            address ref = chain[i];
            if (ref == address(0)) break;

            uint256 level = i + 1;
            uint256 levelAmount = (totalBNB * rates[i]) / 26;
            bool qualified = _isReferralQualified(ref, level);
            address recipient = qualified ? ref : companyAccount();
            address paidTo = _sendBNB(recipient, levelAmount);
            if (paidTo != address(0)) referralRewardBNB[paidTo] += levelAmount;
            emit ReferralRewardAccumulated(recipient, uint8(level), levelAmount);
            distributed += levelAmount;
        }

        uint256 remaining = totalBNB - distributed;
        if (remaining > 0) {
            address paidTo = _sendBNB(companyAccount(), remaining);
            if (paidTo != address(0)) referralRewardBNB[paidTo] += remaining;
        }
    }

    function _isReferralQualified(address ref, uint256 level) internal view returns (bool) {
        if (!hasDeposited[ref] && ref != companyAccount()) return false;
        uint256 count = effectiveReferralCount[ref];
        if (count >= 8) return true;
        if (count >= 5) return level <= 5;
        if (count >= 3) return level <= 4;
        if (count >= 1) return level == 1;
        return false;
    }

    function _distributeNodeBNB(address user, uint256 nodePool) internal {
        if (nodePool == 0) return;

        address[] memory chain = referrals.getReferrals(user, NODE_REWARD_DEPTH);
        uint256 highest = 0;
        uint256 distributed = 0;

        for (uint256 i = 0; i < chain.length; i++) {
            address node = chain[i];
            if (node == address(0)) break;

            NodeLevel level = nodeLevel[node];
            if (level == NodeLevel.None) continue;
            if (i >= _nodeMaxDepth(level)) continue;

            uint256 rate = _nodeRate(level);
            if (rate > highest) {
                uint256 diff = rate - highest;
                uint256 payout = (nodePool * diff) / NODE_RATIO;
                if (payout > 0) {
                    address paidTo = _sendBNB(node, payout);
                    if (paidTo != address(0)) nodeRewardBNB[paidTo] += payout;
                    distributed += payout;
                    emit NodeRewardDistributed(user, node, uint8(level), diff, payout);
                }
                highest = rate;
                if (highest >= NODE_RATIO) break;
            }
        }

        uint256 remainder = nodePool - distributed;
        if (remainder > 0) {
            address paidTo = _sendBNB(companyAccount(), remainder);
            if (paidTo != address(0)) nodeRewardBNB[paidTo] += remainder;
            emit NodeRewardRemainder(user, remainder);
        }
    }

    function _nodeRate(NodeLevel level) internal pure returns (uint256) {
        if (level == NodeLevel.Small) return 5;
        if (level == NodeLevel.Big) return 10;
        if (level == NodeLevel.Agent) return 13;
        if (level == NodeLevel.Super || level == NodeLevel.Operation) return 15;
        return 0;
    }

    function _nodeMaxDepth(NodeLevel level) internal pure returns (uint256) {
        if (level == NodeLevel.Small) return 10;
        if (level == NodeLevel.Big) return 15;
        if (level == NodeLevel.Agent) return 20;
        if (level == NodeLevel.Super || level == NodeLevel.Operation) return 30;
        return 0;
    }

    // -----------------------------------------------------------------------
    // DEX 底层
    // -----------------------------------------------------------------------

    function _swapEthForGdc(uint256 ethAmount) internal returns (uint256 gdcOut) {
        if (ethAmount == 0) return 0;
        address[] memory path = new address[](2);
        path[0] = WBNB;
        path[1] = address(gdc);

        uint256 before = gdc.balanceOf(address(this));
        ROUTER.swapExactETHForTokensSupportingFeeOnTransferTokens{value: ethAmount}(
            0, path, address(this), block.timestamp
        );
        gdcOut = gdc.balanceOf(address(this)) - before;
    }

    function _addLiquidityEth(uint256 ethAmount, uint256 gdcAmount) internal returns (uint256 minted, uint256 ethUsed) {
        if (ethAmount == 0 || gdcAmount == 0) return (0, 0);
        uint256 lpBefore = IUniswapV2Pair(pair).balanceOf(address(this));
        (, uint256 amountETH, ) = ROUTER.addLiquidityETH{value: ethAmount}(
            address(gdc), gdcAmount, 0, 0, address(this), block.timestamp
        );
        minted = IUniswapV2Pair(pair).balanceOf(address(this)) - lpBefore;
        ethUsed = amountETH;
    }

    /// @notice 入金加池产生的 LP 交给管理员地址；管理员自行决定持有或撤池。
    function _forwardLp(uint256 minted) internal {
        if (minted == 0) return;
        address recipient = lpRecipient;
        IUniswapV2Pair(pair).transfer(recipient, minted);
        emit LpForwarded(msg.sender, recipient, minted);
    }

    function _returnGdcLeftover(uint256 gdcBefore) internal {
        uint256 current = gdc.balanceOf(address(this));
        if (current <= gdcBefore) return;
        uint256 leftover = current - gdcBefore;
        if (leftover > 0) {
            gdc.transfer(pair, leftover);
            IUniswapV2Pair(pair).sync();
            emit LpLeftoverReturned(msg.sender, leftover);
        }
    }

    function _addLpHolder(address account) internal {
        if (!isLpHolder[account]) {
            isLpHolder[account] = true;
            lpHolders.push(account);
        }
    }

    // -----------------------------------------------------------------------
    // 管理员
    // -----------------------------------------------------------------------

    function setMinAmount(uint256 amount) external onlyOwner {
        minAmount = amount;
    }

    function setMaxAmount(uint256 amount) external onlyOwner {
        maxAmount = amount;
    }

    /// @notice 设置入金加池产生的 LP 收款地址（
    function setLpRecipient(address recipient) external onlyOwner {
        address previous = lpRecipient;
        lpRecipient = recipient;
        emit LpRecipientUpdated(previous, recipient);
    }

    /// @notice 指定代投钱包，
    function setRelayer(address relayer_) external onlyOwner {
        if (relayer_ == address(0)) revert ZeroAddress();
        relayer = relayer_;
        _relayerSet = true;
        emit RelayerSet(relayer_);
    }

    function setNodeLevels(address[] calldata accounts, NodeLevel[] calldata levels) external onlyOwner {
        if (_swapping) revert Reentrancy();
        uint256 n = accounts.length;
        if (n != levels.length) revert MigrationLengthMismatch();
        for (uint256 i = 0; i < n; i++) {
            if (accounts[i] != address(0)) {
                nodeLevel[accounts[i]] = levels[i];
            }
        }
    }

    /// @notice 设置可调用按算力分发的地址。
    function setDistributeWhitelist(address account, bool enabled) external onlyOwner {
        distributeWhitelist[account] = enabled;
        emit DistributeWhitelistUpdated(account, enabled);
    }

    /// @notice 迁移：批量导入老用户算力 / 入金状态（推荐关系在 R.sol 单独导）
    function migrateUserStateBatch(
        address[] calldata userAccounts,
        uint256[] calldata userDepositPower_,
        uint256[] calldata userPower_,
        uint256[] calldata effectiveReferralCount_,
        uint256 batchIndex
    ) external onlyOwner {
        if (migrationSealed) revert MigrationSealed();
        uint256 n = userAccounts.length;
        if (
            n != userDepositPower_.length ||
            n != userPower_.length ||
            n != effectiveReferralCount_.length
        ) revert MigrationLengthMismatch();
        if (n > MAX_MIGRATION_BATCH) revert MigrationBatchTooLarge();

        for (uint256 i = 0; i < n; i++) {
            address user = userAccounts[i];
            if (hasDeposited[user]) continue;

            hasDeposited[user] = true;
            userDepositPower[user] = userDepositPower_[i];
            _snapshotUserPowerIfNeeded(user);
            userPower[user] = userPower_[i];
            effectiveReferralCount[user] = effectiveReferralCount_[i];

            totalDepositPower += userDepositPower_[i];
            totalPower += userPower_[i];

            _addLpHolder(user);
            emit UserStateMigrated(user, batchIndex);
        }
    }

    function migrateProcessedRefs(bytes32[] calldata refIds) external onlyOwner {
        if (migrationSealed) revert MigrationSealed();
        for (uint256 i = 0; i < refIds.length; i++) {
            processedDepositRefs[refIds[i]] = true;
        }
    }

    function sealMigration() external onlyOwner {
        migrationSealed = true;
        emit MigrationSealedEvent();
    }

    // -----------------------------------------------------------------------
    // 收款兜底
    // -----------------------------------------------------------------------

    /// @notice 发送 BNB；收款失败时改打公司账户。返回实际收款人（金额为 0 时返回零地址）。
    function _sendBNB(address to, uint256 amount) internal returns (address paidTo) {
        if (amount == 0 || to == address(0)) return address(0);
        (bool ok, ) = payable(to).call{value: amount, gas: BNB_PAYOUT_GAS}("");
        if (ok) return to;

        emit BnbPayoutFallback(to, amount);
        (bool fallbackOk, ) = payable(companyAccount()).call{value: amount, gas: BNB_PAYOUT_GAS}("");
        require(fallbackOk, "BNB transfer failed");
        return companyAccount();
    }
}
