// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Script, console} from "forge-std/Script.sol";
import {GovToken} from "../src/GovToken.sol";
import {StakingVault} from "../src/StakingVault.sol";
import {TokenVesting} from "../src/TokenVesting.sol";
import {TimelockGovernor} from "../src/TimelockGovernor.sol";
import {TimelockController} from "@openzeppelin/contracts/governance/TimelockController.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IVotes} from "@openzeppelin/contracts/governance/utils/IVotes.sol";

contract Deploy is Script {
    function run() external {
        address deployer = msg.sender;
        vm.startBroadcast();

        GovToken token = new GovToken(deployer);
        console.log("GovToken:", address(token));

        StakingVault vault = new StakingVault(IERC20(address(token)));
        console.log("StakingVault:", address(vault));

        TokenVesting vesting = new TokenVesting(IERC20(address(token)));
        console.log("TokenVesting:", address(vesting));

        address[] memory proposers = new address[](0);
        address[] memory executors = new address[](1);
        executors[0] = address(0); // anyone can execute

        TimelockController timelock = new TimelockController(1 days, proposers, executors, deployer);

        TimelockGovernor governor = new TimelockGovernor(IVotes(address(token)), timelock);
        console.log("TimelockGovernor:", address(governor));

        timelock.grantRole(timelock.PROPOSER_ROLE(), address(governor));
        timelock.grantRole(timelock.CANCELLER_ROLE(), address(governor));
        timelock.revokeRole(timelock.DEFAULT_ADMIN_ROLE(), deployer);
        console.log("TimelockController:", address(timelock));

        vm.stopBroadcast();
    }
}
