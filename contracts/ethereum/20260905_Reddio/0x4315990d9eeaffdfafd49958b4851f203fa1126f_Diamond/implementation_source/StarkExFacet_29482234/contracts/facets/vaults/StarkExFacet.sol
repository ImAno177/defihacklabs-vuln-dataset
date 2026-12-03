// SPDX-License-Identifier: Apache-2.0.
pragma solidity ^0.8.24;

import {Ownable} from "../../utils/Ownable.sol";
import {IVTokenGenerator} from "../../interfaces/IVTokenGenerator.sol";
import {VToken} from "./VToken.sol";
import {LibDiamond} from "../../libraries/LibDiamond.sol";
import {IInvestmentManager} from "../../interfaces/IInvestmentManager.sol";
import {IVault} from "../../interfaces/IVault.sol";
import "hardhat/console.sol";

contract StarkExFacet is Ownable {
  struct Withdrawal {
    address receiver;
    uint256 amount;
    address vTokenAddress;
  }

  address constant NATIVE_ETH_ADDRESS =
    0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE;

  event WithdrawalProcessed(address[] indexed receiver, uint256[] amount, address[] vTokenAddress);  
  event WithdrawalQueued(address[] indexed receiver, uint256[] amount, address[] vTokenAddress);

  bytes32 constant STARKEXFACET_STORAGE_POSITION =
    keccak256("diamond.standard.starkExFacet.storage");
  
  struct StarkExStorage {
    Withdrawal[] l2WithdrawQueue;
    mapping(address => mapping(address => bool)) queuedReceivers;
  }

  modifier onlyOperator() {
    require(IInvestmentManager(address(this)).isOperator(msg.sender), "Caller is not an operator");
    _;
  }

  function _starkExStorage() internal pure returns (StarkExStorage storage ds) {
    bytes32 position = STARKEXFACET_STORAGE_POSITION;
    assembly {
      ds.slot := position
    }
  }

  function burnVToken(address receiver, uint256 amount, address vTokenAddress) external onlyOwner {
    require(receiver != address(0), "StarkExFacet: Invalid receiver address");
    require(amount > 0, "StarkExFacet: Invalid burn amount");

    VToken vToken = VToken(vTokenAddress);
    vToken.burn(receiver, amount);
}

  function clearL2WithdrawQueue() external onlyOwner {
    StarkExStorage storage starkEx = _starkExStorage();
    uint256 queueLength = starkEx.l2WithdrawQueue.length;
    require(queueLength > 0, "StarkExFacet: No withdrawals to clear");

    for (uint256 i = 0; i < queueLength; i++) {
        Withdrawal memory withdrawal = starkEx.l2WithdrawQueue[i];
        address receiver = withdrawal.receiver;
        address vTokenAddress = withdrawal.vTokenAddress;

        starkEx.queuedReceivers[receiver][vTokenAddress] = false;
    }

    delete starkEx.l2WithdrawQueue;
  }


  function l2WithdrawQueueList() public view returns (Withdrawal[] memory) {
    StarkExStorage storage starkEx = _starkExStorage();
    uint256 length = starkEx.l2WithdrawQueue.length;

    Withdrawal[] memory withdrawals = new Withdrawal[](length); 

    for (uint256 i = 0; i < length; i++) {
        withdrawals[i] = starkEx.l2WithdrawQueue[i];
    }

    return withdrawals;
}


  function receiveWithdrawalsFromL2(Withdrawal[] calldata withdrawals) external onlyOperator {
    uint256 len = withdrawals.length;
    require(len > 0, "StarkExFacet: No withdrawals to process");
    StarkExStorage storage starkEx = _starkExStorage();

    address[] memory receiverList = new address[](len);
    uint256[] memory amountList = new uint256[](len);
    address[] memory vTokenAddresseList = new address[](len);

    for (uint256 i = 0; i < len; i++) {
      Withdrawal calldata withdrawal = withdrawals[i];

      address receiver = withdrawal.receiver;
      uint256 amount = withdrawal.amount;
      address vTokenAddress = withdrawal.vTokenAddress;

      require(receiver != address(0), "StarkExFacet: Invalid receiver address");
      require(amount > 0, "StarkExFacet: Invalid withdrawal amount");

      require(!starkEx.queuedReceivers[receiver][vTokenAddress], "StarkExFacet: Receiver with this vToken already in queue");
        
      starkEx.l2WithdrawQueue.push(withdrawal);

      starkEx.queuedReceivers[receiver][vTokenAddress] = true;

      receiverList[i] = receiver;
      amountList[i] = amount;
      vTokenAddresseList[i] = vTokenAddress;
    }

    emit WithdrawalQueued(receiverList, amountList, vTokenAddresseList);
  }


  function finishWithdrawals(uint256 batchSize) external onlyOwner {
    require(batchSize > 0 && batchSize <= 50, "StarkExFacet: Invalid batch size");

    StarkExStorage storage starkEx = _starkExStorage();
    uint256 queueLength = starkEx.l2WithdrawQueue.length;

    require(queueLength > 0, "StarkExFacet: No withdrawals to process");

    uint256 processCount = queueLength < batchSize ? queueLength : batchSize;

    address[] memory receiverList = new address[](processCount);
    uint256[] memory amountList = new uint256[](processCount);
    address[] memory vTokenAddresseList = new address[](processCount);

    for (uint256 i = 0; i < processCount; i++) {
      Withdrawal memory withdrawal = starkEx.l2WithdrawQueue[queueLength - 1];
      address receiver = withdrawal.receiver;
      uint256 amount = withdrawal.amount;
      address vTokenAddress = withdrawal.vTokenAddress;

      require(receiver != address(0), "StarkExFacet: Invalid receiver address");
      require(amount > 0, "StarkExFacet: Invalid withdrawal amount");

      
      starkEx.l2WithdrawQueue.pop();
      starkEx.queuedReceivers[receiver][vTokenAddress] = false;

      receiverList[i] = receiver;
      amountList[i] = amount;
      vTokenAddresseList[i] = vTokenAddress;

      executeWithdrawal(receiver, amount, vTokenAddress);

      queueLength--;
    }

    emit WithdrawalProcessed(receiverList, amountList, vTokenAddresseList);
  }

  function executeWithdrawal(
    address receiver,
    uint256 amount,
    address vTokenAddress
  ) private {
    IVault vault = IVault(address(this));

    if (vTokenAddress == vault.ethVTokenAddress()) {
      executeEthWithdrawal(receiver, amount, vTokenAddress);
    } else {
      executeErc20Withdrawal(
        receiver,
        amount,
        vTokenAddress
      );
    }
  }

  function executeEthWithdrawal(
    address receiver,
    uint256 amount,
    address vTokenAddress
  ) private {
    VToken vToken = VToken(vTokenAddress);
    vToken.mint(receiver, amount);
  }

  function executeErc20Withdrawal(
    address receiver,
    uint256 amount,
    address vTokenAddress
  ) private {
    VToken vToken = VToken(vTokenAddress);
    vToken.mint(receiver, amount);
  }
}
