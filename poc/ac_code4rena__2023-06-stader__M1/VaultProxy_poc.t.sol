// SPDX-License-Identifier: MIT
// sample_id: ac_code4rena/2023-06-stader__M1
// Bug: StaderConfig.updateAdmin revokes DEFAULT_ADMIN_ROLE from oldAdmin even when _admin == oldAdmin, permanently locking out the admin role.
// Test: Calls updateAdmin(admin) when accountsMap[ADMIN] is already admin, showing admin loses DEFAULT_ADMIN_ROLE and can no longer call updateAdmin.
pragma solidity ^0.8.16;

import "forge-std/Test.sol";
import "../../contracts/code4rena/2023-06-stader/M1_VaultProxy/StaderConfig.sol";

contract MinimalProxy {
    address private immutable impl;

    constructor(address _impl) {
        impl = _impl;
    }

    fallback() external payable {
        address target = impl;
        assembly {
            calldatacopy(0, 0, calldatasize())
            let result := delegatecall(gas(), target, 0, calldatasize(), 0, 0)
            returndatacopy(0, 0, returndatasize())
            switch result
            case 0 { revert(0, returndatasize()) }
            default { return(0, returndatasize()) }
        }
    }
}

contract VaultProxyPocTest is Test {
    StaderConfig public config;
    address public initialAdmin = address(0xA11CE);
    address public admin = address(0xB0B);
    address public ethDeposit = address(0xDEAD);

    function setUp() public {
        StaderConfig impl = new StaderConfig();
        MinimalProxy proxy = new MinimalProxy(address(impl));
        config = StaderConfig(address(proxy));
        config.initialize(initialAdmin, ethDeposit);

        vm.prank(initialAdmin);
        config.updateAdmin(admin);
        assertTrue(config.hasRole(config.DEFAULT_ADMIN_ROLE(), admin));
    }

    function test_updateAdmin_revokesSameAdminRole() public {
        vm.prank(admin);
        config.updateAdmin(admin);

        assertFalse(config.hasRole(config.DEFAULT_ADMIN_ROLE(), admin));

        vm.prank(admin);
        vm.expectRevert();
        config.updateAdmin(address(0xCAFE));
    }
}
