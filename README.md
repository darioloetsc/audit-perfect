# Governance Token & Staking Platform

A governance token ecosystem featuring an ERC-20 voting token, ERC-4626 staking vault with reward distribution, linear token vesting with cliff, and on-chain governance via OpenZeppelin Governor + Timelock.

## Contracts

- **GovToken** -- ERC-20 with ERC20Votes and ERC20Permit extensions. Fixed 100M supply.
- **StakingVault** -- ERC-4626 vault wrapping GovToken with time-weighted reward distribution.
- **TokenVesting** -- Linear vesting with cliff, revocable by owner, pull-pattern release.
- **TimelockGovernor** -- Governor with counting, quorum, and timelock execution.

## Build & Test

```bash
forge build
forge test
```

## Deploy

```bash
forge script script/Deploy.s.sol --broadcast --rpc-url <RPC_URL>
```
