// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IERC20 {
    function transfer(address to, uint256 amount) external returns (bool);
}

contract C {
    address private _owner;
    uint256 public MarketValue;
    address private admin;
    address private token;
    address public AISAdress;

    error OwnableUnauthorizedAccount(address account);
    error OwnableInvalidOwner(address owner);
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);

    constructor() {
        _transferOwnership(msg.sender);
    }

    modifier onlyOwner() {
        _checkOwner();
        _;
    }

    function setAdmin(address _admin) external {
        admin = _admin;
    }

    function renounceOwnership() public virtual onlyOwner {
        _transferOwnership(address(0));
    }

    function addMarketValue(uint256 a) external {
        require(msg.sender == AISAdress, "OnlyAIS");
        MarketValue += a;
    }

    function setAIS(address _ais) external onlyOwner {
        AISAdress = _ais;
        token = _ais;
    }

    function owner() public view virtual returns (address) {
        return _owner;
    }

    function transferAIS(address to, uint256 amount) external {
        require(msg.sender == admin, "Not admin");
        IERC20(token).transfer(to, amount);
    }

    function transferOwnership(address newOwner) public virtual onlyOwner {
        if (newOwner == address(0)) {
            revert OwnableInvalidOwner(address(0));
        }
        _transferOwnership(newOwner);
    }

    function transferToken(address t, address to, uint256 amount) external {
        require(msg.sender == admin, "Not admin");
        IERC20(t).transfer(to, amount);
    }

    function _checkOwner() internal view virtual {
        if (_owner != msg.sender) {
            revert OwnableUnauthorizedAccount(msg.sender);
        }
    }

    function _transferOwnership(address newOwner) internal virtual {
        address oldOwner = _owner;
        _owner = newOwner;
        emit OwnershipTransferred(oldOwner, newOwner);
    }
}
