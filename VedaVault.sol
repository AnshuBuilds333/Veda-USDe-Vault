// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/**
 * @title VedaUltimateVault
 * @author AnshuBuilds333
 * @notice Compliant Veda Vault with 3-day queue and Multi-Manager system.
 */
contract VedaUltimateVault is ReentrancyGuard {
    
    address public constant USDe = 0x4c9eDd5852CD333f082Fa19c6703B8d073932752;
    address public immutable externalAuthority; 
    uint256 public constant WITHDRAW_DELAY = 3 days;

    // Requirement: List of multiple manager addresses
    mapping(address => bool) public isManager;
    bool public isPaused;

    struct WithdrawalRequest {
        uint128 amount;
        uint64 timestamp;
    }

    mapping(address => WithdrawalRequest) public withdrawalRequests;

    event ManagerAdded(address indexed manager);
    event ManagerRemoved(address indexed manager);
    event WithdrawalRequested(address indexed user, uint256 amount, uint256 unlockTime);

    error Unauthorized();
    error TimelockActive(uint256 timeLeft);

    modifier onlyAuthority() {
        if (msg.sender != externalAuthority) revert Unauthorized();
        _;
    }

    constructor(address _authority) {
        externalAuthority = _authority;
    }

    // Requirement: Manager addresses added/removed by external authority
    function addManager(address _manager) external onlyAuthority {
        isManager[_manager] = true;
        emit ManagerAdded(_manager);
    }

    function removeManager(address _manager) external onlyAuthority {
        isManager[_manager] = false;
        emit ManagerRemoved(_manager);
    }

    // Requirement: Deposit USDe
    function deposit(uint128 _amount) external nonReentrant {
        IERC20(USDe).transferFrom(msg.sender, address(this), _amount);
    }

    // Requirement: 3-day withdraw queue
    function requestWithdraw(uint128 _amount) external {
        withdrawalRequests[msg.sender] = WithdrawalRequest({
            amount: _amount,
            timestamp: uint64(block.timestamp)
        });
        emit WithdrawalRequested(msg.sender, _amount, block.timestamp + WITHDRAW_DELAY);
    }

    function completeWithdraw() external nonReentrant {
        WithdrawalRequest storage req = withdrawalRequests[msg.sender];
        if (block.timestamp < req.timestamp + WITHDRAW_DELAY) 
            revert TimelockActive((req.timestamp + WITHDRAW_DELAY) - block.timestamp);
        
        uint128 amount = req.amount;
        delete withdrawalRequests[msg.sender];
        IERC20(USDe).transfer(msg.sender, amount);
    }
}
