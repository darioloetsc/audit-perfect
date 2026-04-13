// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {GovToken} from "../src/GovToken.sol";
import {TokenVesting} from "../src/TokenVesting.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

contract TokenVestingTest is Test {
    GovToken token;
    TokenVesting vesting;
    address owner = makeAddr("owner");
    address beneficiary = makeAddr("beneficiary");

    uint256 constant VEST_AMOUNT = 1_000_000e18;
    uint64 constant CLIFF = 90 days;
    uint64 constant DURATION = 365 days;

    function setUp() public {
        vm.startPrank(owner);
        token = new GovToken(owner);
        vesting = new TokenVesting(IERC20(address(token)));
        token.approve(address(vesting), type(uint256).max);
        vm.stopPrank();
    }

    function test_CreateSchedule() public {
        vm.prank(owner);
        uint256 id = vesting.createSchedule(
            beneficiary, VEST_AMOUNT, uint64(block.timestamp), CLIFF, DURATION
        );
        assertEq(id, 0);
        assertEq(token.balanceOf(address(vesting)), VEST_AMOUNT);
    }

    function test_NothingBeforeCliff() public {
        uint64 start = uint64(block.timestamp);
        vm.prank(owner);
        uint256 id = vesting.createSchedule(beneficiary, VEST_AMOUNT, start, CLIFF, DURATION);

        skip(CLIFF - 1);
        assertEq(vesting.vestedAmount(id), 0);

        vm.prank(beneficiary);
        vm.expectRevert("TokenVesting: nothing to release");
        vesting.release(id);
    }

    function test_LinearVestingAfterCliff() public {
        uint64 start = uint64(block.timestamp);
        vm.prank(owner);
        uint256 id = vesting.createSchedule(beneficiary, VEST_AMOUNT, start, CLIFF, DURATION);

        skip(DURATION / 2);
        uint256 vested = vesting.vestedAmount(id);
        assertApproxEqAbs(vested, VEST_AMOUNT / 2, 1e18);
    }

    function test_FullVestingAtEnd() public {
        uint64 start = uint64(block.timestamp);
        vm.prank(owner);
        uint256 id = vesting.createSchedule(beneficiary, VEST_AMOUNT, start, CLIFF, DURATION);

        skip(DURATION);
        assertEq(vesting.vestedAmount(id), VEST_AMOUNT);
    }

    function test_Release() public {
        uint64 start = uint64(block.timestamp);
        vm.prank(owner);
        uint256 id = vesting.createSchedule(beneficiary, VEST_AMOUNT, start, CLIFF, DURATION);

        skip(DURATION);

        vm.prank(beneficiary);
        vesting.release(id);
        assertEq(token.balanceOf(beneficiary), VEST_AMOUNT);
    }

    function test_Revoke() public {
        uint64 start = uint64(block.timestamp);
        vm.prank(owner);
        uint256 id = vesting.createSchedule(beneficiary, VEST_AMOUNT, start, CLIFF, DURATION);

        skip(DURATION / 2);

        uint256 ownerBalBefore = token.balanceOf(owner);
        vm.prank(owner);
        vesting.revoke(id);
        uint256 returned = token.balanceOf(owner) - ownerBalBefore;

        assertApproxEqAbs(returned, VEST_AMOUNT / 2, 1e18);
    }

    function test_RevertReleaseAfterRevoke() public {
        uint64 start = uint64(block.timestamp);
        vm.prank(owner);
        uint256 id = vesting.createSchedule(beneficiary, VEST_AMOUNT, start, CLIFF, DURATION);

        skip(DURATION / 2);
        vm.prank(owner);
        vesting.revoke(id);

        vm.prank(beneficiary);
        vm.expectRevert("TokenVesting: revoked");
        vesting.release(id);
    }

    function test_RevertNotBeneficiary() public {
        uint64 start = uint64(block.timestamp);
        vm.prank(owner);
        uint256 id = vesting.createSchedule(beneficiary, VEST_AMOUNT, start, CLIFF, DURATION);

        skip(DURATION);
        vm.prank(owner);
        vm.expectRevert("TokenVesting: not beneficiary");
        vesting.release(id);
    }
}
