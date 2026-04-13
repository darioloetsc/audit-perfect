// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Ownable2Step, Ownable} from "@openzeppelin/contracts/access/Ownable2Step.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/// @title TokenVesting
/// @notice Linear vesting schedule with cliff. Owner can revoke unvested tokens.
///         Beneficiary pulls vested tokens via `release()`.
contract TokenVesting is Ownable2Step, ReentrancyGuard {
    using SafeERC20 for IERC20;

    struct Schedule {
        address beneficiary;
        uint256 totalAmount;
        uint256 released;
        uint64 start;
        uint64 cliffEnd;
        uint64 end;
        bool revoked;
    }

    IERC20 public immutable token;
    uint256 public nextScheduleId;

    mapping(uint256 => Schedule) public schedules;

    event ScheduleCreated(uint256 indexed scheduleId, address indexed beneficiary, uint256 amount);
    event TokensReleased(uint256 indexed scheduleId, address indexed beneficiary, uint256 amount);
    event ScheduleRevoked(uint256 indexed scheduleId, uint256 unvestedReturned);

    constructor(IERC20 token_) Ownable(msg.sender) {
        require(address(token_) != address(0), "TokenVesting: zero token");
        token = token_;
    }

    /// @notice Create a new vesting schedule. Tokens must be pre-approved.
    function createSchedule(
        address beneficiary,
        uint256 totalAmount,
        uint64 start,
        uint64 cliffDuration,
        uint64 vestingDuration
    ) external onlyOwner nonReentrant returns (uint256 scheduleId) {
        require(beneficiary != address(0), "TokenVesting: zero beneficiary");
        require(totalAmount > 0, "TokenVesting: zero amount");
        require(vestingDuration > 0, "TokenVesting: zero duration");
        require(cliffDuration <= vestingDuration, "TokenVesting: cliff > duration");

        scheduleId = nextScheduleId++;

        schedules[scheduleId] = Schedule({
            beneficiary: beneficiary,
            totalAmount: totalAmount,
            released: 0,
            start: start,
            cliffEnd: start + cliffDuration,
            end: start + vestingDuration,
            revoked: false
        });

        token.safeTransferFrom(msg.sender, address(this), totalAmount);

        emit ScheduleCreated(scheduleId, beneficiary, totalAmount);
    }

    /// @notice Release vested tokens to the beneficiary.
    function release(uint256 scheduleId) external nonReentrant {
        Schedule storage s = schedules[scheduleId];
        require(msg.sender == s.beneficiary, "TokenVesting: not beneficiary");
        require(!s.revoked, "TokenVesting: revoked");

        uint256 vested = _vestedAmount(s);
        uint256 releasable = vested - s.released;
        require(releasable > 0, "TokenVesting: nothing to release");

        s.released += releasable;
        token.safeTransfer(s.beneficiary, releasable);

        emit TokensReleased(scheduleId, s.beneficiary, releasable);
    }

    /// @notice Revoke a schedule, returning unvested tokens to the owner.
    function revoke(uint256 scheduleId) external onlyOwner nonReentrant {
        Schedule storage s = schedules[scheduleId];
        require(!s.revoked, "TokenVesting: already revoked");

        uint256 vested = _vestedAmount(s);
        uint256 unvested = s.totalAmount - vested;

        s.revoked = true;
        s.totalAmount = vested;

        if (unvested > 0) {
            token.safeTransfer(owner(), unvested);
        }

        emit ScheduleRevoked(scheduleId, unvested);
    }

    /// @notice Compute vested amount for a schedule.
    function vestedAmount(uint256 scheduleId) external view returns (uint256) {
        return _vestedAmount(schedules[scheduleId]);
    }

    function _vestedAmount(Schedule storage s) internal view returns (uint256) {
        if (block.timestamp < s.cliffEnd) {
            return 0;
        }
        if (block.timestamp >= s.end) {
            return s.totalAmount;
        }
        return (s.totalAmount * (block.timestamp - s.start)) / (s.end - s.start);
    }
}
