// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {GovToken} from "../src/GovToken.sol";

contract GovTokenTest is Test {
    GovToken token;
    address holder = makeAddr("holder");

    function setUp() public {
        token = new GovToken(holder);
    }

    function test_InitialSupply() public view {
        assertEq(token.totalSupply(), token.MAX_SUPPLY());
        assertEq(token.balanceOf(holder), token.MAX_SUPPLY());
    }

    function test_RevertZeroAddress() public {
        vm.expectRevert("GovToken: zero address");
        new GovToken(address(0));
    }

    function test_DelegateAndVotingPower() public {
        vm.prank(holder);
        token.delegate(holder);
        assertEq(token.getVotes(holder), token.MAX_SUPPLY());
    }

    function test_Transfer() public {
        address bob = makeAddr("bob");
        vm.prank(holder);
        token.transfer(bob, 1000e18);
        assertEq(token.balanceOf(bob), 1000e18);
        assertEq(token.balanceOf(holder), token.MAX_SUPPLY() - 1000e18);
    }

    function test_PermitNonces() public view {
        assertEq(token.nonces(holder), 0);
    }
}
