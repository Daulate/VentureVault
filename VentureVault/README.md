# VentureVault

A decentralized startup investment platform built on the Stacks blockchain, enabling founders to launch funding rounds and investors to participate in early-stage ventures with transparent, smart contract-enforced rules.

## Overview

VentureVault provides a trustless platform for startup funding where:
- Founders can launch time-bound funding rounds with specific capital targets
- Investors can contribute STX tokens to ventures they believe in
- Funds are automatically managed based on whether targets are met
- A small platform service charge is applied to successful rounds

## Features

### For Founders
- **Launch Funding Rounds**: Create ventures with customizable targets and durations
- **Transparent Tracking**: Real-time visibility of capital raised
- **Automatic Fund Distribution**: Withdraw funds only when targets are met
- **Manual Control**: Ability to close rounds early if needed

### For Investors
- **Direct Investment**: Invest STX directly into promising ventures
- **Protected Capital**: Automatic refunds if funding targets aren't met
- **Portfolio Tracking**: View all investments across different ventures
- **Risk Mitigation**: Funds locked in contract until round completion

### Platform Features
- **Service Charge**: Configurable platform fee (default 2.5%, max 10%)
- **Transparent Economics**: All transactions visible on-chain
- **Time-Bound Rounds**: Block height-based duration control

## Smart Contract Architecture

### Constants

```clarity
platform-admin        // Platform administrator address
err-admin-only       // Error: Admin-only function
err-venture-not-found // Error: Venture ID doesn't exist
err-venture-exists   // Error: Venture already exists
err-round-closed     // Error: Round is closed
err-round-open       // Error: Round still open
err-target-not-met   // Error: Funding target not reached
err-invalid-value    // Error: Invalid parameter value
err-not-authorized   // Error: Unauthorized access
err-funds-withdrawn  // Error: Funds already withdrawn
err-no-investment    // Error: No investment found
```

### Data Structures

#### Ventures Map
```clarity
{
  founder: principal,
  startup-name: string-ascii 100,
  pitch: string-ascii 500,
  target-capital: uint,
  capital-raised: uint,
  round-end: uint,
  open: bool,
  withdrawn: bool
}
```

#### Investments Map
Tracks individual investor contributions per venture.

#### Venture Investors Map
Boolean flag indicating investor participation in a venture.

## Core Functions

### Read-Only Functions

#### `get-venture`
```clarity
(get-venture (venture-id uint))
```
Returns complete venture details for a given ID.

#### `get-investment`
```clarity
(get-investment (venture-id uint) (investor principal))
```
Returns the investment amount for a specific investor in a venture.

#### `get-venture-counter`
```clarity
(get-venture-counter)
```
Returns the total number of ventures created.

#### `get-service-charge`
```clarity
(get-service-charge)
```
Returns the current platform service charge (in basis points).

#### `is-venture-funded`
```clarity
(is-venture-funded (venture-id uint))
```
Checks if a venture has met its funding target.

#### `is-round-complete`
```clarity
(is-round-complete (venture-id uint))
```
Checks if a funding round has ended based on block height.

### Public Functions

#### `launch-venture`
```clarity
(launch-venture 
  (startup-name (string-ascii 100)) 
  (pitch (string-ascii 500)) 
  (target-capital uint) 
  (round-duration uint))
```
Creates a new funding round.

**Parameters:**
- `startup-name`: Name of the startup (max 100 characters)
- `pitch`: Description of the venture (max 500 characters)
- `target-capital`: Funding goal in microSTX
- `round-duration`: Duration in blocks

**Returns:** Venture ID

**Validations:**
- Target capital must be greater than 0
- Round duration must be greater than 0

#### `invest`
```clarity
(invest (venture-id uint) (amount uint))
```
Contribute STX to a funding round.

**Parameters:**
- `venture-id`: ID of the target venture
- `amount`: Investment amount in microSTX

**Validations:**
- Round must be open
- Round must not have expired
- Amount must be greater than 0

**Effects:**
- Transfers STX to contract
- Updates investment records
- Increments capital raised

#### `withdraw-capital`
```clarity
(withdraw-capital (venture-id uint))
```
Allows founders to withdraw funds from successful rounds.

**Validations:**
- Caller must be the venture founder
- Round must be complete
- Target must be met
- Funds not already withdrawn

**Effects:**
- Transfers (capital - service charge) to founder
- Transfers service charge to platform admin
- Marks venture as withdrawn and closed

#### `withdraw-investment`
```clarity
(withdraw-investment (venture-id uint))
```
Allows investors to reclaim funds from failed rounds.

**Validations:**
- Round must be complete
- Target must NOT be met
- Investor must have active investment

**Effects:**
- Transfers full investment back to investor
- Clears investment record

#### `close-venture`
```clarity
(close-venture (venture-id uint))
```
Allows founders to manually close a funding round.

**Validations:**
- Caller must be the venture founder
- Round must be open

#### `adjust-service-charge`
```clarity
(adjust-service-charge (new-charge uint))
```
Admin function to update platform service charge.

**Validations:**
- Caller must be platform admin
- Charge must be ≤ 1000 (10%)

## Usage Examples

### Launching a Venture

```clarity
(contract-call? .venture-vault launch-venture 
  "TechStartup AI" 
  "Revolutionary AI platform for small businesses" 
  u100000000000 ;; 100,000 STX
  u1440)        ;; ~10 days (assuming ~10 min blocks)
```

### Investing in a Venture

```clarity
(contract-call? .venture-vault invest 
  u0            ;; venture-id
  u5000000000)  ;; 5,000 STX
```

### Founder Withdrawing Funds

```clarity
(contract-call? .venture-vault withdraw-capital u0)
```

### Investor Reclaiming Failed Investment

```clarity
(contract-call? .venture-vault withdraw-investment u0)
```

## Economic Model

### Service Charge
- **Default**: 2.5% (250 basis points)
- **Maximum**: 10% (1000 basis points)
- Applied only to successful funding rounds
- Configurable by platform admin

### Fund Flow

**Successful Round:**
```
Investors → Contract → Founder (97.5%) + Platform (2.5%)
```

**Failed Round:**
```
Investors → Contract → Investors (100% refund)
```

## Security Considerations

### Access Control
- Only founders can withdraw capital or close their ventures
- Only platform admin can adjust service charges
- Investors can only withdraw from failed rounds

### Fund Safety
- STX locked in contract until round completion
- Automatic refunds if targets not met
- No partial withdrawals during active rounds

### Validation Checks
- All monetary amounts validated as > 0
- Round duration and timing enforced by block height
- Double-withdrawal prevention

## Block Height Mechanics

The contract uses Stacks block height for timing:
- Average block time: ~10 minutes
- 1 day ≈ 144 blocks
- 1 week ≈ 1,008 blocks
- 1 month ≈ 4,320 blocks

## Deployment

1. Deploy the contract to Stacks blockchain
2. The deploying address becomes `platform-admin`
3. Set initial service charge (default 2.5%)
4. Founders can begin launching ventures

## Integration

### Frontend Integration
```javascript
// Example using @stacks/transactions
import { openContractCall } from '@stacks/connect';

const investInVenture = async (ventureId, amount) => {
  await openContractCall({
    contractAddress: 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7',
    contractName: 'venture-vault',
    functionName: 'invest',
    functionArgs: [uintCV(ventureId), uintCV(amount)],
  });
};
```

## Limitations

- Startup name limited to 100 ASCII characters
- Pitch limited to 500 ASCII characters
- Maximum service charge capped at 10%
- Round duration based on block height (not absolute time)

## Future Enhancements

Potential improvements for future versions:
- Multi-stage funding rounds
- Governance tokens for investors
- Milestone-based fund release
- Founder reputation system
- Investment limits per round
- Whitelist functionality for private rounds