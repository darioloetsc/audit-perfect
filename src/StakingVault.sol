// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {ERC4626} from "@openzeppelin/contracts/token/ERC20/extensions/ERC4626.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {Ownable2Step, Ownable} from "@openzeppelin/contracts/access/Ownable2Step.sol";

/// @title StakingVault
/// @notice ERC-4626 vault that wraps GovToken and distributes time-weighted
///         staking rewards funded by the owner.
contract StakingVault is ERC4626, Ownable2Step, ReentrancyGuard {
    using SafeERC20 for IERC20;
    using Math for uint256;

    uint256 public rewardRate;
    uint256 public lastUpdateTime;
    uint256 public rewardPerTokenStored;
    uint256 public periodFinish;

    mapping(address => uint256) public userRewardPerTokenPaid;
    mapping(address => uint256) public rewards;

    event RewardAdded(uint256 reward, uint256 duration);
    event RewardPaid(address indexed user, uint256 reward);

    constructor(
        IERC20 asset_
    ) ERC4626(asset_) ERC20("Staked GOV", "sGOV") Ownable(msg.sender) {}

    // --- Reward management (owner only) --------------------------------------

    /// @notice Fund a new reward period.
    /// @param reward  Total reward tokens to distribute.
    /// @param duration Duration in seconds over which rewards vest.
    function notifyRewardAmount(uint256 reward, uint256 duration) external onlyOwner nonReentrant {
        require(duration > 0, "StakingVault: zero duration");
        require(reward > 0, "StakingVault: zero reward");

        _updateReward(address(0));

        IERC20(asset()).safeTransferFrom(msg.sender, address(this), reward);

        if (block.timestamp >= periodFinish) {
            rewardRate = reward / duration;
        } else {
            uint256 remaining = periodFinish - block.timestamp;
            uint256 leftover = remaining * rewardRate;
            rewardRate = (reward + leftover) / duration;
        }

        require(rewardRate > 0, "StakingVault: rate is zero");

        lastUpdateTime = block.timestamp;
        periodFinish = block.timestamp + duration;

        emit RewardAdded(reward, duration);
    }

    // --- Reward accounting ---------------------------------------------------

    function rewardPerToken() public view returns (uint256) {
        uint256 supply = totalSupply();
        if (supply == 0) {
            return rewardPerTokenStored;
        }
        uint256 elapsed = _lastTimeRewardApplicable() - lastUpdateTime;
        return rewardPerTokenStored + (elapsed * rewardRate * 1e18) / supply;
    }

    function earned(address account) public view returns (uint256) {
        uint256 balance = balanceOf(account);
        return (balance * (rewardPerToken() - userRewardPerTokenPaid[account])) / 1e18 + rewards[account];
    }

    function claimReward() external nonReentrant {
        _updateReward(msg.sender);
        uint256 reward = rewards[msg.sender];
        if (reward > 0) {
            rewards[msg.sender] = 0;
            IERC20(asset()).safeTransfer(msg.sender, reward);
            emit RewardPaid(msg.sender, reward);
        }
    }

    // --- ERC-4626 overrides with reward bookkeeping --------------------------

    function _deposit(address caller, address receiver, uint256 assets, uint256 shares) internal override nonReentrant {
        _updateReward(receiver);
        super._deposit(caller, receiver, assets, shares);
    }

    function _withdraw(
        address caller,
        address receiver,
        address owner_,
        uint256 assets,
        uint256 shares
    ) internal override nonReentrant {
        _updateReward(owner_);
        super._withdraw(caller, receiver, owner_, assets, shares);
    }

    // --- Internal helpers ----------------------------------------------------

    function _lastTimeRewardApplicable() internal view returns (uint256) {
        return block.timestamp < periodFinish ? block.timestamp : periodFinish;
    }

    function _updateReward(address account) internal {
        rewardPerTokenStored = rewardPerToken();
        lastUpdateTime = _lastTimeRewardApplicable();
        if (account != address(0)) {
            rewards[account] = earned(account);
            userRewardPerTokenPaid[account] = rewardPerTokenStored;
        }
    }
}
