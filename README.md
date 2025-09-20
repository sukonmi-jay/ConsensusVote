# ConsensusVote

ConsensusVote is a decentralized platform for network validator governance and slashing decisions on the Stacks blockchain. It enables validators to participate in consensus-based governance decisions and automated slashing mechanisms to maintain network security and integrity.

## Features

- **Validator Registration**: Stake-based validator registration system with minimum stake requirements
- **Proposal Creation**: Create governance and slashing proposals with detailed descriptions
- **Consensus Voting**: Weighted voting system based on validator stake amounts
- **Automated Execution**: Automatic proposal execution when consensus threshold is reached
- **Slashing Mechanism**: Consensus-based validator slashing for network security
- **Transparent Governance**: All proposals and votes are recorded on-chain
- **Time-bound Voting**: Fixed voting periods to ensure timely decision making

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity 2.0
- **Epoch**: 2.5
- **Minimum Validator Stake**: 1,000,000 uSTX (1 STX)
- **Consensus Threshold**: 66% of total validator stake
- **Voting Period**: 1,008 blocks (~7 days assuming 10-minute blocks)

## Architecture

### Core Components

1. **Validator Registry**: Manages validator registration, stakes, and status
2. **Proposal System**: Handles governance and slashing proposal creation and tracking
3. **Voting Mechanism**: Stake-weighted voting with anti-double-voting protection
4. **Execution Engine**: Automated proposal execution based on consensus results

### Proposal Types

- **Governance Proposals** (`PROPOSAL-TYPE-GOVERNANCE`): General governance decisions
- **Slashing Proposals** (`PROPOSAL-TYPE-SLASHING`): Validator punishment decisions

## Installation

### Prerequisites

- Node.js (v16 or higher)
- Clarinet CLI
- Stacks CLI (optional, for deployment)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd ConsensusVote
```

2. Navigate to the contract directory:
```bash
cd ConsensusVote_contract
```

3. Install dependencies:
```bash
npm install
```

4. Run tests:
```bash
npm test
```

## Usage Examples

### Validator Registration

```clarity
;; Register as a validator with 5 STX stake
(contract-call? .ConsensusVote register-validator u5000000)
```

### Creating a Governance Proposal

```clarity
;; Create a governance proposal
(contract-call? .ConsensusVote create-proposal
  u1  ;; PROPOSAL-TYPE-GOVERNANCE
  none  ;; no target for governance proposals
  "Protocol Upgrade"
  "Proposal to upgrade the network protocol to version 2.1"
)
```

### Creating a Slashing Proposal

```clarity
;; Create a slashing proposal against a validator
(contract-call? .ConsensusVote create-proposal
  u2  ;; PROPOSAL-TYPE-SLASHING
  (some 'SP1ABC123...)  ;; target validator principal
  "Validator Misconduct"
  "Proposal to slash validator for double-signing violations"
)
```

### Voting on Proposals

```clarity
;; Vote in favor of proposal #1
(contract-call? .ConsensusVote vote u1 true)

;; Vote against proposal #1
(contract-call? .ConsensusVote vote u1 false)
```

### Executing Proposals

```clarity
;; Execute proposal #1 after voting period ends
(contract-call? .ConsensusVote execute-proposal u1)
```

## Contract Functions Documentation

### Public Functions

#### `register-validator`
Registers a new validator with the specified stake amount.
- **Parameters**: `stake` (uint) - Amount to stake in uSTX
- **Requirements**: Stake must be >= 1,000,000 uSTX
- **Returns**: `(response bool uint)`

#### `create-proposal`
Creates a new governance or slashing proposal.
- **Parameters**:
  - `proposal-type` (uint) - 1 for governance, 2 for slashing
  - `target` (optional principal) - Target validator for slashing (required for slashing proposals)
  - `title` (string-ascii 50) - Proposal title
  - `description` (string-ascii 500) - Detailed description
- **Requirements**: Caller must be an active validator
- **Returns**: `(response uint uint)` - Proposal ID on success

#### `vote`
Cast a vote on an active proposal.
- **Parameters**:
  - `proposal-id` (uint) - ID of the proposal to vote on
  - `vote-for` (bool) - true for support, false for opposition
- **Requirements**: Caller must be active validator, voting period must be active, no double voting
- **Returns**: `(response bool uint)`

#### `execute-proposal`
Execute a proposal that has reached consensus after the voting period ends.
- **Parameters**: `proposal-id` (uint) - ID of the proposal to execute
- **Requirements**: Voting period ended, consensus threshold met, not already executed
- **Returns**: `(response bool uint)`

### Read-Only Functions

#### `get-validator`
Retrieve validator information.
- **Parameters**: `validator` (principal)
- **Returns**: `(optional {stake: uint, is-active: bool, registration-height: uint})`

#### `get-proposal`
Retrieve proposal details.
- **Parameters**: `proposal-id` (uint)
- **Returns**: `(optional {proposer: principal, proposal-type: uint, ...})`

#### `get-vote`
Retrieve vote information for a specific voter and proposal.
- **Parameters**: `proposal-id` (uint), `voter` (principal)
- **Returns**: `(optional {vote: bool, voting-power: uint, voted-at: uint})`

#### `has-consensus`
Check if a proposal has reached the consensus threshold.
- **Parameters**: `proposal-id` (uint)
- **Returns**: `bool`

#### `get-proposal-count`
Get the total number of proposals created.
- **Returns**: `uint`

#### `get-total-validator-stake`
Get the total stake of all validators.
- **Returns**: `uint`

## Deployment Guide

### Local Development (Devnet)

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy the contract:
```clarity
::deploy_contracts
```

### Testnet Deployment

1. Configure your Testnet settings in `settings/Testnet.toml`
2. Deploy using Clarinet:
```bash
clarinet deployments apply --network testnet
```

### Mainnet Deployment

1. Configure your Mainnet settings in `settings/Mainnet.toml`
2. Ensure thorough testing on Testnet first
3. Deploy using Clarinet:
```bash
clarinet deployments apply --network mainnet
```

## Security Notes

### Security Considerations

- **Stake Requirements**: Minimum stake requirement prevents spam proposals and votes
- **Time Locks**: Voting periods prevent rushed decisions and allow proper deliberation
- **Consensus Threshold**: 66% threshold ensures strong majority support for proposals
- **Anti-Double Voting**: Each validator can only vote once per proposal
- **Validator Authentication**: Only registered, active validators can participate

### Known Limitations

- **Simplified Staking**: Current implementation uses basic STX transfer for staking (production should use proper staking pools)
- **No Stake Slashing**: Slashing currently only deactivates validators (stake redistribution not implemented)
- **No Proposal Cancellation**: Proposals cannot be cancelled once created
- **Fixed Parameters**: Consensus threshold and voting periods are hardcoded

### Best Practices

1. **Validator Due Diligence**: Thoroughly vet validators before allowing registration
2. **Proposal Review**: Carefully review all proposals before voting
3. **Monitoring**: Implement monitoring for validator behavior and proposal outcomes
4. **Emergency Procedures**: Establish procedures for handling critical security issues

## Testing

Run the test suite:
```bash
npm test
```

Run tests with coverage:
```bash
npm run test:report
```

Watch mode for development:
```bash
npm run test:watch
```

## Error Codes

- `u100`: ERR-NOT-AUTHORIZED - Caller is not authorized for this action
- `u101`: ERR-INVALID-PROPOSAL - Invalid proposal parameters
- `u102`: ERR-PROPOSAL-NOT-FOUND - Proposal ID does not exist
- `u103`: ERR-ALREADY-VOTED - Validator has already voted on this proposal
- `u104`: ERR-VOTING-PERIOD-ENDED - Voting period has ended/not ended as required
- `u105`: ERR-INSUFFICIENT-STAKE - Stake amount below minimum requirement
- `u106`: ERR-VALIDATOR-NOT-FOUND - Validator not found in registry
- `u107`: ERR-PROPOSAL-NOT-EXECUTABLE - Proposal cannot be executed (insufficient consensus or already executed)
- `u108`: ERR-INVALID-VALIDATOR - Invalid validator (already registered or target not found)

## Contributing

Please read the contributing guidelines before submitting pull requests. Ensure all tests pass and follow the established code style.

## License

This project is licensed under the ISC License.