// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {GovToken} from "../src/GovToken.sol";
import {StakingVault} from "../src/StakingVault.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

contract StakingVaultTest is Test {
    GovToken token;
    StakingVault vault;
    address owner = makeAddr("owner");
    address alice = makeAddr("alice");
    address bob = makeAddr("bob");

    uint256 constant REWARD = 10_000e18;
    uint256 constant DURATION = 7 days;

    function setUp() public {
        vm.startPrank(owner);
        token = new GovToken(owner);
        vault = new StakingVault(IERC20(address(token)));

        token.transfer(alice, 100_000e18);
        token.transfer(bob, 100_000e18);
        token.approve(address(vault), type(uint256).max);
        vm.stopPrank();

        vm.prank(alice);
        token.approve(address(vault), type(uint256).max);
        vm.prank(bob);
        token.approve(address(vault), type(uint256).max);
    }

    function test_DepositAndWithdraw() public {
        vm.prank(alice);
        uint256 shares = vault.deposit(1000e18, alice);
        assertEq(shares, 1000e18);
        assertEq(vault.balanceOf(alice), 1000e18);

        vm.prank(alice);
        vault.withdraw(1000e18, alice, alice);
        assertEq(vault.balanceOf(alice), 0);
        assertEq(token.balanceOf(alice), 100_000e18);
    }

    function test_RewardDistribution() public {
        vm.prank(alice);
        vault.deposit(10_000e18, alice);

        vm.prank(owner);
        vault.notifyRewardAmount(REWARD, DURATION);

        skip(DURATION);

        uint256 earnedAmount = vault.earned(alice);
        assertApproxEqAbs(earnedAmount, REWARD, 1e18);
    }

    function test_MultipleStakersShareRewards() public {
        vm.prank(alice);
        vault.deposit(10_000e18, alice);
        vm.prank(bob);
        vault.deposit(10_000e18, bob);

        vm.prank(owner);
        vault.notifyRewardAmount(REWARD, DURATION);

        skip(DURATION);

        uint256 aliceEarned = vault.earned(alice);
        uint256 bobEarned = vault.earned(bob);
        assertApproxEqAbs(aliceEarned, REWARD / 2, 1e18);
        assertApproxEqAbs(bobEarned, REWARD / 2, 1e18);
    }

    function test_ClaimReward() public {
        vm.prank(alice);
        vault.deposit(10_000e18, alice);

        vm.prank(owner);
        vault.notifyRewardAmount(REWARD, DURATION);

        skip(DURATION);

        uint256 balBefore = token.balanceOf(alice);
        vm.prank(alice);
        vault.claimReward();
        uint256 balAfter = token.balanceOf(alice);

        assertApproxEqAbs(balAfter - balBefore, REWARD, 1e18);
    }

    function test_RevertZeroDuration() public {
        vm.prank(owner);
        vm.expectRevert("StakingVault: zero duration");
        vault.notifyRewardAmount(REWARD, 0);
    }

    function test_RevertZeroReward() public {
        vm.prank(owner);
        vm.expectRevert("StakingVault: zero reward");
        vault.notifyRewardAmount(0, DURATION);
    }
}
