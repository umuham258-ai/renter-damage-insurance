A blockchain-based insurance system that allows renters to purchase tokenized property damage coverage. The platform uses smart oracles to verify damage claims before processing payouts, ensuring transparency and automated claim settlement.

## Overview

This decentralized insurance platform provides renters with on-chain property damage coverage. Renters can purchase insurance policies by paying premiums, file claims when damage occurs, and receive automated payouts once oracles confirm the validity of their claims.

## Key Features

- **Policy Purchase**: Renters buy insurance policies with customizable coverage amounts and duration
- **Premium Calculation**: Dynamic premium pricing based on coverage amount and policy length
- **Claim Filing**: Policyholders submit damage claims with evidence hashes
- **Oracle Verification**: Trusted oracles review and approve legitimate claims
- **Automated Payouts**: Approved claims trigger instant on-chain payments
- **Policy Management**: Track active policies, expiration dates, and coverage limits
- **Claim History**: Complete audit trail of all claims and their status
- **Oracle Governance**: Multi-oracle system for claim verification

## Smart Contract Architecture

The system consists of a single comprehensive contract that handles:

1. Policy registration and premium collection
2. Claim submission and tracking
3. Oracle-based claim verification
4. Payout processing
5. Administrative functions

## How It Works

1. **Purchase Policy**: Renter pays a premium and receives a policy token with specified coverage
2. **File Claim**: During policy validity, renter submits a claim with damage details and evidence
3. **Oracle Review**: Authorized oracles examine the claim and vote on its validity
4. **Claim Approval**: Once sufficient oracle votes are collected, claim status updates
5. **Payout**: Approved claims automatically distribute funds to the policyholder

## Security Features

- Only active policies can file claims
- Claims cannot exceed coverage limits
- Multiple oracle verification required
- Time-locked policies prevent immediate claims after purchase
- Administrative controls for oracle management

## Getting Started

### Prerequisites

- Clarinet CLI installed
- Stacks wallet for testing

### Installation

```bash
cd renter-damage-insurance
clarinet check
clarinet test
```

### Running Tests

```bash
clarinet test
```

### Deployment

Configure your deployment settings in `Clarinet.toml` and deploy using:

```bash
clarinet deploy
```

## Contract Functions

### Public Functions

- `purchase-policy`: Buy a new insurance policy
- `file-claim`: Submit a damage claim
- `verify-claim`: Oracle function to validate claims
- `process-payout`: Process approved claim payouts
- `add-oracle`: Admin function to authorize new oracles
- `remove-oracle`: Admin function to revoke oracle access

### Read-Only Functions

- `get-policy`: Retrieve policy details
- `get-claim`: Retrieve claim information
- `get-active-policies`: Count active policies
- `is-policy-active`: Check if policy is still valid
- `calculate-premium`: Estimate premium for coverage parameters

## Configuration

Premium rates, oracle thresholds, and other parameters can be adjusted in the contract constants.

## License

MIT License
