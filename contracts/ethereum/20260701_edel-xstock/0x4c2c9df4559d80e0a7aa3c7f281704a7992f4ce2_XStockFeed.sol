// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

interface IDataStreamsConsumer {
    struct StreamData {
        string name;
        int192 price;
        int192 tokenizedPrice;
        int192 currentMultiplier;
        int192 newMultiplier;
        uint32 activationDateTime;
        uint32 observationsTimestamp;
        uint64 lastUpdateTimestamp;
        uint32 marketStatus;
        bool active;
        bool initialized;
    }
    function getPrice(bytes32 feedId) external view returns (int192 price, uint32 timestamp);
    function getStreamData(bytes32 feedId) external view returns (StreamData memory);
}

interface IERC4626Like {
    function convertToAssets(uint256 shares) external view returns (uint256);
}

library Panic {
    uint256 internal constant UNDER_OVERFLOW = 0x11;
    uint256 internal constant DIVISION_BY_ZERO = 0x12;

    function panic(uint256 code) internal pure {
        assembly {
            mstore(0x00, 0x4e487b71)
            mstore(0x20, code)
            revert(0x1c, 0x24)
        }
    }
}

library Math {
    function toUint(bool b) internal pure returns (uint256 u) {
        assembly {
            u := iszero(iszero(b))
        }
    }

    function ternary(bool condition, uint256 a, uint256 b) internal pure returns (uint256) {
        unchecked {
            return b ^ ((a ^ b) * toUint(condition));
        }
    }

    function mul512(uint256 a, uint256 b) internal pure returns (uint256 high, uint256 low) {
        assembly {
            let mm := mulmod(a, b, not(0))
            low := mul(a, b)
            high := sub(sub(mm, low), lt(mm, low))
        }
    }

    function mulDiv(uint256 x, uint256 y, uint256 denominator) internal pure returns (uint256 result) {
        unchecked {
            (uint256 high, uint256 low) = mul512(x, y);
            if (high == 0) {
                return low / denominator;
            }
            if (denominator <= high) {
                Panic.panic(ternary(denominator == 0, Panic.DIVISION_BY_ZERO, Panic.UNDER_OVERFLOW));
            }
            uint256 remainder;
            assembly {
                remainder := mulmod(x, y, denominator)
                high := sub(high, gt(remainder, low))
                low := sub(low, remainder)
            }
            uint256 twos = denominator & (0 - denominator);
            assembly {
                denominator := div(denominator, twos)
                low := div(low, twos)
                twos := add(div(sub(0, twos), twos), 1)
            }
            low |= high * twos;
            uint256 inverse = (3 * denominator) ^ 2;
            inverse *= 2 - denominator * inverse;
            inverse *= 2 - denominator * inverse;
            inverse *= 2 - denominator * inverse;
            inverse *= 2 - denominator * inverse;
            inverse *= 2 - denominator * inverse;
            inverse *= 2 - denominator * inverse;
            result = low * inverse;
            return result;
        }
    }
}

contract XStockFeed {
    error ZeroPrice();

    IDataStreamsConsumer public immutable CONSUMER;
    address public immutable WRAPPED_XSTOCK_TOKEN;
    bytes32 public immutable FEED_ID;
    uint256 public immutable ONE_WRAPPED_TOKEN;

    constructor() {
        CONSUMER = IDataStreamsConsumer(0x49b87E8Ba8371782C7e2c34485D1cdAc3eC2b530);
        WRAPPED_XSTOCK_TOKEN = 0x1630F08370917E79df0B7572395a5e907508bBBc;
        FEED_ID = 0x000a724ccab2a885eaeb8d56c54eda31f467564681f6e8dd32c5b64d40110054;
        ONE_WRAPPED_TOKEN = 1e18;
    }

    function decimals() external pure returns (uint8) { return 8; }
    function version() external pure returns (uint256) { return 1; }
    function description() external pure returns (string memory) {
        return "EdelStreams for XStocks - powered by Chainlink Data Streams";
    }

    function getRawPrice() external view returns (int192, uint32) {
        return CONSUMER.getPrice(FEED_ID);
    }

    function _price() internal view returns (int256 answer, uint32 t) {
        (int192 p, uint32 ts) = CONSUMER.getPrice(FEED_ID);
        t = ts;
        answer = int256(p) / 1e10;
    }

    function latestAnswer() external view returns (int256) {
        (int192 p, ) = CONSUMER.getPrice(FEED_ID);
        if (p <= 0) revert ZeroPrice();
        int256 a = int256(p) / 1e10;
        uint256 assets = IERC4626Like(WRAPPED_XSTOCK_TOKEN).convertToAssets(ONE_WRAPPED_TOKEN);
        uint256 r = Math.mulDiv(uint256(a), assets, ONE_WRAPPED_TOKEN);
        return int256(r);
    }

    function latestTimestamp() external view returns (uint256) {
        (, uint32 t) = CONSUMER.getPrice(FEED_ID);
        return t;
    }

    function getStreamData() external view returns (IDataStreamsConsumer.StreamData memory) {
        return CONSUMER.getStreamData(FEED_ID);
    }

    function latestRoundData() external view returns (uint80 roundId, int256 answer, uint256 startedAt, uint256 updatedAt, uint80 answeredInRound) {
        (int192 p, uint32 t) = CONSUMER.getPrice(FEED_ID);
        uint256 assets = IERC4626Like(WRAPPED_XSTOCK_TOKEN).convertToAssets(ONE_WRAPPED_TOKEN);
        uint256 r = Math.mulDiv(uint256(int256(p) / 1e10), assets, ONE_WRAPPED_TOKEN);
        roundId = uint80(t);
        answer = int256(r);
        startedAt = t;
        updatedAt = t;
        answeredInRound = uint80(t);
    }
}
