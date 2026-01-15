# ProxyVault

Digital proxy voting protocol enabling annual meeting participation and corporate resolution voting through permissioned token delegation and vote escrow mechanics.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions](#contract-functions)
- [Data Structures](#data-structures)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [Error Codes](#error-codes)
- [License](#license)

## Overview

ProxyVault is a decentralized corporate governance protocol built on the Stacks blockchain using Clarity smart contracts. It enables organizations to conduct transparent, verifiable annual meetings and corporate resolution voting with full on-chain auditability.

The protocol supports permissioned voting through whitelisted participants, token-based voting power, proxy delegation for third-party representation, and vote escrow mechanics to ensure commitment during voting periods.

## Features

### Core Governance Capabilities

- **Annual Meeting Management**: Create and manage corporate meetings with configurable start/end blocks and quorum thresholds
- **Resolution Voting**: Propose and vote on corporate resolutions with three voting options (For, Against, Abstain)
- **Quorum Enforcement**: Automatic quorum threshold validation for resolution passage

### Token-Based Voting

- **Governance Token**: Native fungible token (SIP-010 compatible) representing voting power
- **Voting Power Calculation**: Combined balance of held tokens plus delegated power
- **Token Minting**: Owner-controlled minting for distribution to shareholders

### Proxy Delegation System

- **Permissioned Delegation**: Delegate voting power to approved proxy voters
- **Meeting-Specific Delegation**: Delegations are scoped to specific meetings
- **Revocable Delegations**: Delegators can revoke before votes are cast
- **Proxy Vote Casting**: Delegates can vote on behalf of their delegators

### Vote Escrow Mechanics

- **Token Locking**: Escrow tokens for the duration of a meeting
- **Time-Locked Release**: Tokens remain locked until meeting end block
- **Automatic Unlock**: Release escrowed tokens after voting period concludes

### Access Control

- **Permissioned Voters**: Whitelist system for meeting participation
- **Owner Administration**: Contract owner manages meetings, resolutions, and permissions
- **Meeting-Scoped Permissions**: Per-meeting voter whitelisting

## Technical Specifications

| Specification | Details |
|---------------|---------|
| Blockchain | Stacks |
| Language | Clarity |
| Version | 1.0.0 |
| Token Standard | SIP-010 (Fungible Token) |
| Vote Options | For (1), Against (2), Abstain (3) |

### Contract Architecture

```
ProxyVault_contract/
├── contracts/
│   └── ProxyVault.clar    # Main contract
├── tests/                  # Test suite
├── settings/              # Network configurations
├── Clarinet.toml          # Project configuration
└── vitest.config.js       # Test configuration
```

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v1.0.0 or higher)
- [Node.js](https://nodejs.org/) (v16 or higher)
- [Git](https://git-scm.com/)

### Setup

1. Clone the repository:

```bash
git clone https://github.com/your-org/ProxyVault.git
cd ProxyVault
```

2. Install dependencies:

```bash
cd ProxyVault_contract
npm install
```

3. Verify Clarinet installation:

```bash
clarinet --version
```

4. Check contract syntax:

```bash
clarinet check
```

5. Run tests:

```bash
clarinet test
```

## Usage Examples

### Creating an Annual Meeting

```clarity
;; Create a new annual meeting
;; Parameters: name, start-block, end-block, quorum-threshold
(contract-call? .ProxyVault create-meeting
    "Annual Shareholder Meeting 2024"
    u100000    ;; Start block
    u100500    ;; End block (500 blocks later)
    u1000000   ;; Quorum: 1M tokens required
)
```

### Adding Permissioned Voters

```clarity
;; Whitelist a voter for a specific meeting
(contract-call? .ProxyVault add-permissioned-voter
    u1                                              ;; Meeting ID
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; Voter address
)
```

### Creating a Resolution

```clarity
;; Add a resolution to an existing meeting
(contract-call? .ProxyVault create-resolution
    u1                                    ;; Meeting ID
    "Approve Q4 Dividend Distribution"    ;; Title
    "Proposal to distribute $0.50 per share dividend for Q4 2024"  ;; Description
)
```

### Escrowing Tokens for Voting

```clarity
;; Lock tokens for a meeting (increases commitment)
(contract-call? .ProxyVault escrow-tokens
    u1       ;; Meeting ID
    u50000   ;; Amount to escrow
)
```

### Delegating Voting Power

```clarity
;; Delegate votes to a proxy
(contract-call? .ProxyVault delegate-votes
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; Delegate address
    u1                                           ;; Meeting ID
    u25000                                       ;; Amount to delegate
)
```

### Casting a Vote

```clarity
;; Vote on a resolution (1=For, 2=Against, 3=Abstain)
(contract-call? .ProxyVault cast-vote
    u1   ;; Resolution ID
    u1   ;; Vote FOR
)
```

### Casting a Proxy Vote

```clarity
;; Vote on behalf of a delegator
(contract-call? .ProxyVault cast-proxy-vote
    u1                                           ;; Resolution ID
    u1                                           ;; Vote FOR
    'SP1234567890ABCDEF...                       ;; On behalf of (delegator)
)
```

### Querying Results

```clarity
;; Check if a resolution passed
(contract-call? .ProxyVault did-resolution-pass u1)

;; Get detailed resolution results
(contract-call? .ProxyVault get-resolution-results u1)

;; Get voter's total voting power for a meeting
(contract-call? .ProxyVault get-total-voting-power
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
    u1
)
```

## Contract Functions

### Administrative Functions (Owner Only)

| Function | Parameters | Description |
|----------|------------|-------------|
| `mint-governance-tokens` | `amount: uint`, `recipient: principal` | Mint new governance tokens |
| `create-meeting` | `name: string-ascii`, `start-block: uint`, `end-block: uint`, `quorum-threshold: uint` | Create a new annual meeting |
| `create-resolution` | `meeting-id: uint`, `title: string-ascii`, `description: string-ascii` | Add a resolution to a meeting |
| `add-permissioned-voter` | `meeting-id: uint`, `voter: principal` | Whitelist a voter for a meeting |
| `remove-permissioned-voter` | `meeting-id: uint`, `voter: principal` | Remove voter from whitelist |
| `close-meeting` | `meeting-id: uint` | Manually close a meeting |

### User Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `escrow-tokens` | `meeting-id: uint`, `amount: uint` | Lock tokens for a meeting |
| `release-escrow` | `meeting-id: uint` | Release tokens after meeting ends |
| `delegate-votes` | `delegate: principal`, `meeting-id: uint`, `amount: uint` | Delegate voting power |
| `revoke-delegation` | None | Revoke active delegation |
| `cast-vote` | `resolution-id: uint`, `vote-option: uint` | Vote on a resolution |
| `cast-proxy-vote` | `resolution-id: uint`, `vote-option: uint`, `on-behalf-of: principal` | Vote as proxy |
| `finalize-resolution` | `resolution-id: uint` | Finalize resolution after voting ends |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-meeting` | `meeting-id: uint` | Meeting details |
| `get-resolution` | `resolution-id: uint` | Resolution details |
| `get-vote` | `resolution-id: uint`, `voter: principal` | Vote record |
| `get-delegation` | `delegator: principal` | Delegation details |
| `get-delegate-power` | `delegate: principal`, `meeting-id: uint` | Total delegated power |
| `get-escrow` | `owner: principal`, `meeting-id: uint` | Escrow details |
| `check-permission` | `meeting-id: uint`, `voter: principal` | Permission status |
| `get-token-balance` | `account: principal` | Token balance |
| `get-total-voting-power` | `voter: principal`, `meeting-id: uint` | Combined voting power |
| `get-total-supply` | None | Total token supply |
| `get-meeting-count` | None | Number of meetings |
| `get-resolution-count` | None | Number of resolutions |
| `did-resolution-pass` | `resolution-id: uint` | Resolution outcome |
| `get-resolution-results` | `resolution-id: uint` | Detailed vote counts |

## Data Structures

### Meeting

```clarity
{
    name: (string-ascii 64),
    start-block: uint,
    end-block: uint,
    quorum-threshold: uint,
    is-active: bool,
    creator: principal
}
```

### Resolution

```clarity
{
    meeting-id: uint,
    title: (string-ascii 128),
    description: (string-ascii 256),
    votes-for: uint,
    votes-against: uint,
    votes-abstain: uint,
    total-voting-power: uint,
    is-finalized: bool
}
```

### Vote

```clarity
{
    vote-option: uint,
    voting-power: uint,
    is-proxy-vote: bool,
    delegated-from: (optional principal)
}
```

### Delegation

```clarity
{
    delegate: principal,
    meeting-id: uint,
    delegated-amount: uint,
    is-active: bool
}
```

### Escrow

```clarity
{
    amount: uint,
    lock-until-block: uint,
    is-locked: bool
}
```

## Deployment Guide

### Local Development (Devnet)

1. Start the Clarinet console:

```bash
cd ProxyVault_contract
clarinet console
```

2. Deploy and interact with the contract in the REPL.

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Generate deployment plan:

```bash
clarinet deployments generate --testnet
```

3. Apply deployment:

```bash
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`

2. Ensure sufficient STX for deployment fees

3. Generate and review deployment plan:

```bash
clarinet deployments generate --mainnet
```

4. Apply deployment (requires confirmation):

```bash
clarinet deployments apply --mainnet
```

### Post-Deployment Setup

1. Mint initial governance tokens to shareholders
2. Create the first annual meeting
3. Add permissioned voters to the whitelist
4. Create resolutions for voting

## Security Notes

### Access Control

- **Owner Privileges**: The contract owner (deployer) has exclusive rights to mint tokens, create meetings/resolutions, and manage voter permissions. Ensure the owner address is secured with appropriate key management practices.
- **Permissioned Voting**: Only whitelisted addresses can vote in meetings. This prevents unauthorized participation but requires careful management of the voter list.

### Token Security

- **Escrow Mechanism**: Tokens transferred to escrow are held by the contract. The release function includes proper checks but users should verify meeting end blocks before escrowing.
- **Delegation Risks**: Delegated voting power grants the delegate full authority to vote on behalf of the delegator. Delegators should only delegate to trusted parties.

### Voting Integrity

- **Single Vote Enforcement**: Each address can only vote once per resolution, preventing double-voting attacks.
- **Time-Locked Voting**: Votes can only be cast during the active voting period (between start and end blocks).
- **Finalization Protection**: Resolutions cannot receive votes after finalization.

### Recommendations

1. **Audit Before Mainnet**: Conduct a thorough security audit before deploying to mainnet with real assets.
2. **Multi-Sig Ownership**: Consider using a multi-signature wallet as the contract owner for production deployments.
3. **Voter Verification**: Implement off-chain KYC/verification before adding addresses to the permissioned voter list.
4. **Quorum Settings**: Set appropriate quorum thresholds to prevent low-participation manipulation.
5. **Block Time Estimates**: Account for variable block times when setting meeting durations.

### Known Limitations

- Delegations are one-to-one (one delegator to one delegate per meeting)
- Voters can only have one active delegation at a time
- No partial vote changes after casting
- No weighted voting tiers (all tokens have equal weight)

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks required permissions |
| u101 | ERR-MEETING-NOT-FOUND | Specified meeting does not exist |
| u102 | ERR-RESOLUTION-NOT-FOUND | Specified resolution does not exist |
| u103 | ERR-ALREADY-VOTED | Voter has already cast a vote |
| u104 | ERR-VOTING-CLOSED | Voting period has ended |
| u105 | ERR-INSUFFICIENT-TOKENS | Insufficient token balance |
| u106 | ERR-INVALID-DELEGATE | Invalid or unauthorized delegate |
| u107 | ERR-SELF-DELEGATION | Cannot delegate to self |
| u108 | ERR-TOKENS-ESCROWED | Tokens are currently escrowed |
| u109 | ERR-NO-ESCROW-FOUND | No escrow record found |
| u110 | ERR-ESCROW-LOCKED | Escrow is still time-locked |
| u111 | ERR-MEETING-EXISTS | Meeting already exists |
| u112 | ERR-RESOLUTION-EXISTS | Resolution already exists |
| u113 | ERR-INVALID-VOTE | Invalid vote option provided |
| u114 | ERR-NOT-PERMISSIONED | Voter not on whitelist |
| u115 | ERR-ALREADY-DELEGATED | Active delegation already exists |
| u116 | ERR-MEETING-NOT-ACTIVE | Meeting is not currently active |

## License

This project is licensed under the MIT License. See the LICENSE file for details.

---

Built with Clarity on Stacks
