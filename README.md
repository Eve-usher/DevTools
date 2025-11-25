# DevTools

A Clarity smart contract for managing developer tool and API access subscriptions on the Stacks blockchain. This contract provides a complete subscription management system with tiered access levels, project management, and API usage tracking.

## Overview

DevTools enables developers to subscribe to API services with different tier levels (Basic, Pro, and Enterprise), manage multiple projects, and track API usage. The contract handles subscription payments in STX, manages expiration dates, and enforces tier-based limits on API calls and project counts.

## Features

- **Tiered Subscription System**: Three subscription tiers (Basic, Pro, Enterprise) with different pricing and limits
- **Flexible Duration**: Subscribe for any number of months with automatic expiration calculation
- **Subscription Management**: Create, upgrade, and cancel subscriptions
- **Project Management**: Add and manage multiple projects based on tier limits
- **API Usage Tracking**: Record and monitor API calls with tier-based rate limits
- **Revenue Tracking**: Built-in accounting for total subscriptions and revenue
- **Owner Controls**: Administrative functions for contract management and fund withdrawal

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Version**: 1.0.0
- **Clarity Version**: 3
- **Epoch**: Latest

### Subscription Tiers

| Tier | Price (per month) | API Calls/Month | Max Projects |
|------|-------------------|-----------------|--------------|
| Basic | 1 STX | 10,000 | 3 |
| Pro | 5 STX | 100,000 | 10 |
| Enterprise | 20 STX | 1,000,000 | 100 |

### Block Time Calculations

The contract uses Stacks block heights for time tracking:
- Approximately 4,320 blocks per month (based on ~10 minute block times)
- Subscription duration is calculated as: `duration-months * 4320 blocks`

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed on your system
- Stacks wallet for deployment and testing
- Node.js and npm (optional, for additional tooling)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd DevTools
```

2. Navigate to the contract directory:
```bash
cd DevTools_contract
```

3. Verify the contract compiles:
```bash
clarinet check
```

4. Run tests (if available):
```bash
clarinet test
```

## Usage Examples

### Subscribing to a Tier

Subscribe to the Pro tier for 3 months:

```clarity
(contract-call? .DevTools subscribe u2 u3)
```

This will:
- Charge 15 STX (5 STX * 3 months)
- Set expiration to current block height + 12,960 blocks
- Create or update your subscription

### Checking Subscription Status

Check if a subscription is active:

```clarity
(contract-call? .DevTools is-subscription-active 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

Get full subscription details:

```clarity
(contract-call? .DevTools get-subscription 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### Upgrading Subscription

Upgrade from Basic to Pro tier:

```clarity
(contract-call? .DevTools upgrade-subscription u2)
```

Note: You can only upgrade to a higher tier, not downgrade.

### Managing Projects

Add a new project:

```clarity
(contract-call? .DevTools add-project u1 "my-awesome-app")
```

Deactivate a project:

```clarity
(contract-call? .DevTools deactivate-project u1)
```

### Recording API Usage

Record an API call (increments usage counter):

```clarity
(contract-call? .DevTools record-api-call)
```

Check if user can make API calls:

```clarity
(contract-call? .DevTools can-make-api-call 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

## Contract Functions Documentation

### Public Functions

#### subscribe
```clarity
(subscribe (tier uint) (duration-months uint))
```
Creates a new subscription or extends an existing one.
- **Parameters**:
  - `tier`: Subscription tier (1=Basic, 2=Pro, 3=Enterprise)
  - `duration-months`: Number of months to subscribe
- **Payment**: Automatically transfers STX based on tier and duration
- **Returns**: `(ok true)` on success
- **Errors**:
  - `err-invalid-tier` (u103): Invalid tier specified
  - `err-invalid-duration` (u105): Duration must be greater than 0

#### cancel-subscription
```clarity
(cancel-subscription)
```
Cancels the caller's subscription immediately.
- **Returns**: `(ok true)` on success
- **Errors**: `err-not-found` (u101): No subscription exists

#### upgrade-subscription
```clarity
(upgrade-subscription (new-tier uint))
```
Upgrades to a higher tier without changing expiration date.
- **Parameters**: `new-tier`: Target tier (must be higher than current)
- **Returns**: `(ok true)` on success
- **Errors**:
  - `err-not-found` (u101): No subscription exists
  - `err-invalid-tier` (u103): Invalid tier or downgrade attempt
  - `err-subscription-expired` (u104): Subscription has expired

#### add-project
```clarity
(add-project (project-id uint) (project-name (string-ascii 50)))
```
Adds a new project to the user's account.
- **Parameters**:
  - `project-id`: Unique identifier for the project
  - `project-name`: Project name (max 50 ASCII characters)
- **Returns**: `(ok true)` on success
- **Errors**:
  - `err-not-found` (u101): No active subscription
  - `err-already-exists` (u102): Project ID already used
  - `err-invalid-tier` (u103): Project limit reached for tier
  - `err-subscription-expired` (u104): Subscription has expired

#### deactivate-project
```clarity
(deactivate-project (project-id uint))
```
Deactivates a project without deleting it.
- **Parameters**: `project-id`: Project to deactivate
- **Returns**: `(ok true)` on success
- **Errors**: `err-not-found` (u101): Project not found

#### record-api-call
```clarity
(record-api-call)
```
Records an API call and increments the usage counter.
- **Returns**: `(ok true)` on success
- **Errors**:
  - `err-not-found` (u101): No subscription exists
  - `err-invalid-tier` (u103): API call limit reached
  - `err-subscription-expired` (u104): Subscription has expired

#### reset-api-calls
```clarity
(reset-api-calls (user principal))
```
Resets API call counter for a user (owner only).
- **Parameters**: `user`: Principal to reset
- **Returns**: `(ok true)` on success
- **Errors**:
  - `err-owner-only` (u100): Caller is not contract owner
  - `err-not-found` (u101): User not found

#### withdraw
```clarity
(withdraw (amount uint) (recipient principal))
```
Withdraws STX from contract (owner only).
- **Parameters**:
  - `amount`: Amount in micro-STX to withdraw
  - `recipient`: Destination principal
- **Returns**: `(ok true)` on success
- **Errors**: `err-owner-only` (u100): Caller is not contract owner

### Read-Only Functions

#### get-subscription
```clarity
(get-subscription (user principal))
```
Returns subscription details for a user.
- **Returns**: `(optional { tier, expiration, created-at, api-calls-used })`

#### is-subscription-active
```clarity
(is-subscription-active (user principal))
```
Checks if a subscription is currently active.
- **Returns**: `(ok bool)` - true if active, false otherwise

#### get-tier-info
```clarity
(get-tier-info (tier uint))
```
Returns limits for a specific tier.
- **Returns**: `(optional { api-calls-per-month, max-projects })`

#### get-project
```clarity
(get-project (user principal) (project-id uint))
```
Retrieves project details.
- **Returns**: `(optional { name, created-at, is-active })`

#### get-user-project-count
```clarity
(get-user-project-count (user principal))
```
Returns the number of projects for a user.
- **Returns**: `(ok uint)`

#### get-total-subscriptions
```clarity
(get-total-subscriptions)
```
Returns total number of subscriptions created.
- **Returns**: `(ok uint)`

#### get-total-revenue
```clarity
(get-total-revenue)
```
Returns total revenue collected in micro-STX.
- **Returns**: `(ok uint)`

#### get-contract-balance
```clarity
(get-contract-balance)
```
Returns current STX balance of the contract.
- **Returns**: `(ok uint)`

#### can-make-api-call
```clarity
(can-make-api-call (user principal))
```
Checks if a user can make an API call based on subscription and limits.
- **Returns**: `(ok bool)`

## Deployment Guide

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

3. Verify the deployment:
```bash
clarinet deployments check --testnet
```

### Mainnet Deployment

1. Review and configure `settings/Mainnet.toml`

2. Ensure you have sufficient STX for deployment fees

3. Deploy to mainnet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

4. Document the deployed contract address for future reference

### Post-Deployment

After deployment, verify:
- Contract is deployed at the expected address
- Tier limits are properly initialized (check with `get-tier-info`)
- Owner controls are functioning (test with a small withdrawal)

## Security Notes

### Access Control

- **Owner-only functions**: `reset-api-calls` and `withdraw` can only be called by the contract deployer
- **User isolation**: Users can only manage their own subscriptions and projects
- **No admin override**: Contract owner cannot modify user subscriptions directly

### Payment Security

- Payments are transferred atomically during subscription
- Failed transfers will revert the entire transaction
- No partial state updates on payment failure

### Best Practices

1. **Subscription Management**:
   - Always check subscription expiration before performing actions
   - Renew subscriptions before expiration to avoid service interruption
   - Monitor API usage to avoid hitting rate limits

2. **Project Management**:
   - Use unique project IDs to avoid conflicts
   - Deactivate unused projects to free up slots if needed
   - Project names are immutable once created

3. **API Usage**:
   - Implement client-side rate limiting to avoid hitting contract limits
   - Call `can-make-api-call` before making API requests
   - API counters reset monthly (requires owner to call `reset-api-calls`)

### Known Limitations

- No automatic subscription renewal (requires manual renewal before expiration)
- API call counters require manual reset by contract owner each month
- No refund mechanism for cancelled subscriptions
- Subscription downgrades are not supported (only upgrades)
- Project data is not deleted, only deactivated

### Audit Status

This contract has not undergone a professional security audit. Use at your own risk, especially on mainnet. Consider:
- Conducting a security audit before mainnet deployment
- Starting with testnet deployment for thorough testing
- Implementing additional monitoring and safeguards

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Function can only be called by contract owner |
| u101 | err-not-found | Requested resource not found |
| u102 | err-already-exists | Resource already exists (duplicate) |
| u103 | err-invalid-tier | Invalid tier or tier limit exceeded |
| u104 | err-subscription-expired | Subscription has expired |
| u105 | err-invalid-duration | Invalid duration specified |
| u106 | err-insufficient-payment | Payment amount is insufficient |

## Contributing

Contributions are welcome! Please ensure:
- Code follows Clarity best practices
- All functions include appropriate error handling
- Changes are tested on testnet before proposing
- Documentation is updated to reflect changes

## License

Please refer to the LICENSE file in the repository for licensing information.

## Support

For issues, questions, or contributions:
- Open an issue in the repository
- Review existing documentation in the `docs/` directory
- Check Clarity documentation at [Clarity Language](https://docs.stacks.co/clarity)

## Acknowledgments

Built with Clarinet and the Stacks blockchain ecosystem.
