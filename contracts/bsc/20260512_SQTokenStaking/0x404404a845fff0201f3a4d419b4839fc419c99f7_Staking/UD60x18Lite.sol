// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/**
 * UD60x18 Lite - 单文件可用的 18 小数位定点数工具（链式写法）
 * - 适用：Remix / 单文件部署 / 无外部依赖
 * - 精度：18 位小数
 * - 提供：ud, convert, unwrap 以及 add/sub/mul/div/powu/sqrt/inv/avg/min/max
 *
 * 用法示例（在你的业务合约中）：
 *   import "./UD60x18Lite.sol";
 *   contract Foo {
 *       UD60x18 constant ONE = UD60x18.wrap(1e18);
 *       function demo(uint256 amt18, uint256 feeBps) external pure returns (uint256) {
 *           UD60x18 amount  = ud(amt18);                       // 已是18位数
 *           UD60x18 fee    = convert(feeBps).div(convert(1e4));// 3500 -> 0.35
 *           UD60x18 net    = amount.mul(ONE.sub(fee));         // 链式操作
 *           return unwrap(net);
 *       }
 *   }
 */

type UD60x18 is uint256;

uint256 constant SCALE = 1e18;

// ===== 基础构造/转换 =====

/// @notice 将"已是18位缩放"的整数包装为 UD60x18（例如 5e18 表示 5.0）
function ud(uint256 x) pure returns (UD60x18) {
    return UD60x18.wrap(x);
}

/// @notice 将"普通整数"转为 UD60x18（自动 * 1e18），如 5 -> 5e18
function convert(uint256 x) pure returns (UD60x18) {
    unchecked {
        require(x <= type(uint256).max / SCALE, "convert overflow");
        return UD60x18.wrap(x * SCALE);
    }
}

/// @notice 取出底层整数（18位缩放后的整数）
function unwrap(UD60x18 x) pure returns (uint256) {
    return UD60x18.unwrap(x);
}

// ===== 运算库（链式） =====

library UDLite {
    /// @notice x + y
    function add(UD60x18 x, UD60x18 y) internal pure returns (UD60x18) {
        uint256 a = unwrap(x);
        uint256 b = unwrap(y);
        uint256 c = a + b;
        require(c >= a, "add overflow");
        return UD60x18.wrap(c);
    }

    /// @notice x - y
    function sub(UD60x18 x, UD60x18 y) internal pure returns (UD60x18) {
        uint256 a = unwrap(x);
        uint256 b = unwrap(y);
        require(a >= b, "sub underflow");
        return UD60x18.wrap(a - b);
    }

    /// @notice x * y （保持 18 位小数）
    function mul(UD60x18 x, UD60x18 y) internal pure returns (UD60x18) {
        uint256 a = unwrap(x);
        uint256 b = unwrap(y);
        if (a == 0 || b == 0) return UD60x18.wrap(0);

        unchecked {
            uint256 prod = a * b;
            require(prod / a == b, "mul overflow");
            return UD60x18.wrap(prod / SCALE);
        }
    }

    /// @notice x / y （保持 18 位小数）
    function div(UD60x18 x, UD60x18 y) internal pure returns (UD60x18) {
        uint256 a = unwrap(x);
        uint256 b = unwrap(y);
        require(b != 0, "div by zero");
        unchecked {
            uint256 num = a * SCALE;
            require(a == 0 || num / a == SCALE, "div overflow");
            return UD60x18.wrap(num / b);
        }
    }

    /// @notice 1 / x
    function inv(UD60x18 x) internal pure returns (UD60x18) {
        uint256 a = unwrap(x);
        require(a != 0, "inv of zero");
        unchecked {
            return UD60x18.wrap((SCALE * SCALE) / a);
        }
    }

    /// @notice 幂：x^n（n 为非负整数），指数为整数时建议用此函数，更省 gas
    function powu(UD60x18 x, uint256 n) internal pure returns (UD60x18) {
        UD60x18 result = UD60x18.wrap(SCALE); // 1.0
        UD60x18 base = x;
        uint256 exp = n;

        if (unwrap(base) == 0) {
            return (exp == 0) ? result : UD60x18.wrap(0);
        }

        while (exp > 0) {
            if (exp & 1 == 1) {
                result = result.mul(base);
            }
            exp >>= 1;
            if (exp > 0) {
                base = base.mul(base);
            }
        }
        return result;
    }

    /// @notice x 的平方根（返回仍为 18 位小数的 UD60x18）
    function sqrt(UD60x18 x) internal pure returns (UD60x18) {
        uint256 a = unwrap(x);
        if (a == 0) return UD60x18.wrap(0);

        unchecked {
            // 返回 floor( sqrt(a * 1e18) )
            require(a <= type(uint256).max / SCALE, "sqrt overflow");
            uint256 scaled = a * SCALE;
            return UD60x18.wrap(_isqrt(scaled));
        }
    }

    /// @notice 平均值 (x + y) / 2（避免加法溢出的安全实现）
    function avg(UD60x18 x, UD60x18 y) internal pure returns (UD60x18) {
        uint256 a = unwrap(x);
        uint256 b = unwrap(y);
        // (a & b) + ((a ^ b) >> 1)  等价于 floor((a + b) / 2)，且不发生溢出
        return UD60x18.wrap((a & b) + ((a ^ b) >> 1));
    }

    /// @notice 取较小值
    function min(UD60x18 x, UD60x18 y) internal pure returns (UD60x18) {
        return unwrap(x) < unwrap(y) ? x : y;
    }

    /// @notice 取较大值
    function max(UD60x18 x, UD60x18 y) internal pure returns (UD60x18) {
        return unwrap(x) > unwrap(y) ? x : y;
    }

    // ---- 内部：整数平方根（Babylonian）----
    function _isqrt(uint256 a) private pure returns (uint256) {
        if (a == 0) return 0;
        uint256 x = a;
        uint256 y = (x + 1) >> 1;
        while (y < x) {
            x = y;
            y = (x + a / x) >> 1;
        }
        return x;
    }
}

// 让库函数以“链式”方式对 UD60x18 在全局生效
using UDLite for UD60x18 global;
