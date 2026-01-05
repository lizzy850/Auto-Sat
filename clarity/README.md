# AutoSat 

> Automated Stacking Yield Aggregator for the Stacks Ecosystem

AutoSat is a smart contract protocol that automatically optimizes STX stacking yields by intelligently allocating funds across multiple stacking pools. Users deposit STX once and receive liquid staking tokens (lstSTX) while AutoSat maximizes their Bitcoin rewards through automated rebalancing.

## Features

 **Auto-Optimization** - Automatically allocates STX to highest-yielding stacking pools
 **Liquid Staking** - Receive lstSTX tokens that represent your stacked STX
 **BTC Rewards** - Earn Bitcoin rewards from stacking without managing pool selection
 **Multi-Pool Strategy** - Diversifies across multiple pools for optimal risk-adjusted returns
 **Non-Custodial** - Smart contract-based, you maintain control of your assets

## How It Works

1. **Deposit STX** → Receive lstSTX (liquid staking tokens)
2. **Auto-Allocation** → Protocol distributes your STX to optimal pools
3. **Earn Rewards** → Accumulate BTC rewards from stacking
4. **Withdraw Anytime** → Burn lstSTX to redeem your STX + rewards

## Smart Contract Architecture

### Core Functions

#### User Functions
- `deposit(amount)` - Deposit STX and receive lstSTX
- `withdraw(lst-amount)` - Burn lstSTX and withdraw STX
- `claim-rewards()` - Claim accumulated BTC rewards

#### Read-Only Functions
- `get-exchange-rate()` - Current lstSTX/STX exchange rate
- `get-user-balance(user)` - User's deposit information
- `get-user-rewards(user)` - Pending and claimed BTC rewards
- `get-pool-info(pool-id)` - Stacking pool details and APY

#### Admin Functions (Protocol Management)
- `add-stacking-pool(pool-address, apy)` - Add new pool to strategy
- `update-pool-apy(pool-id, new-apy)` - Update pool APY (oracle-fed)
- `allocate-to-pool(pool-id, amount)` - Rebalance strategy
- `distribute-rewards(user, btc-amount)` - Distribute BTC to users

## Installation & Setup

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- [Stacks CLI](https://docs.stacks.co/build-apps/references/stacks-cli) (optional)

### Local Development

```bash
# Clone the repository
git clone https://github.com/lizzy850/Auto-Sat.git
cd autosat

# Check contract syntax
clarinet check

# Run tests
clarinet test

# Start local development environment
clarinet integrate
```

### Project Structure

```
autosat/
├── contracts/
│   └── autosat-vault.clar          # Main vault contract
├── tests/
│   └── autosat-vault_test.ts       # Contract tests
├── settings/
│   └── Devnet.toml                 # Network configurations
├── Clarinet.toml                   # Project configuration
└── README.md
```

## Deployment

### Testnet Deployment

```bash
# Deploy to testnet
clarinet deploy --testnet

# Verify contract
stx deploy contracts/autosat-vault.clar --testnet
```

### Mainnet Deployment

```bash
# Deploy to mainnet (requires wallet setup)
clarinet deploy --mainnet
```

## Usage Examples

### Deposit STX

```clarity
;; Deposit 1000 STX
(contract-call? .autosat-vault deposit u1000000000)

;; Returns: (ok u1000000000) - lstSTX received
```

### Check Balance

```clarity
;; Check your balance
(contract-call? .autosat-vault get-user-balance tx-sender)

;; Returns: 
;; {
;;   stx-amount: u1000000000,
;;   lst-stx-amount: u1000000000,
;;   deposit-height: u100,
;;   last-claim-height: u100
;; }
```

### Withdraw STX

```clarity
;; Withdraw 500 lstSTX worth of STX
(contract-call? .autosat-vault withdraw u500000000)

;; Returns: (ok u500000000) - STX withdrawn
```

### Claim Rewards

```clarity
;; Claim pending BTC rewards
(contract-call? .autosat-vault claim-rewards)

;; Returns: (ok u50000) - BTC satoshis claimed
```

## Security Considerations

 **Auditing** - Contract should be audited before mainnet deployment
 **Emergency Pause** - Admin can pause deposits in case of emergency
 **Non-Upgradeable** - Contract is immutable once deployed
 **Protocol Fee** - 2% fee on rewards (adjustable by admin, max 10%)

## Roadmap

### Phase 1: Core Protocol 
-  Basic vault functionality
-  Liquid staking token (lstSTX)
-  Multi-pool support
-  Reward distribution

### Phase 2: Optimization 
- [ ] Automated rebalancing algorithm
- [ ] Pool reputation scoring
- [ ] Gas optimization
- [ ] Oracle integration for APY feeds

### Phase 3: Advanced Features 
- [ ] Frontend dApp interface
- [ ] Mobile notifications
- [ ] Cross-chain yield strategies
- [ ] DAO governance for pool selection

### Phase 4: Ecosystem Integration 
- [ ] sBTC integration
- [ ] DEX integrations for lstSTX
- [ ] Institutional vaults
- [ ] API for third-party integrations