# Electnet - Village Election System

A transparent, secure, and decentralized voting system designed for small-scale village elections built on the Stacks blockchain using Clarity smart contracts.

## Overview

Electnet provides a digital voting infrastructure that ensures election integrity, transparency, and voter privacy for village-level democratic processes. The system leverages blockchain technology to create an immutable record of all votes while maintaining voter anonymity.

## Features

### Core Functionality
- **Election Management**: Create and manage election campaigns with defined voting periods
- **Candidate Registration**: Allow candidates to register for elections with proper validation
- **Secure Voting**: Enable registered voters to cast their votes securely and privately
- **Real-time Results**: Provide transparent, real-time election result tracking
- **Voter Authentication**: Ensure only eligible voters can participate in elections
- **Election Integrity**: Prevent double voting and tampering through blockchain immutability

### Security Features
- **Voter Privacy**: Anonymous voting while maintaining election transparency
- **Anti-fraud Protection**: Built-in mechanisms to prevent vote manipulation
- **Audit Trail**: Complete immutable record of all election activities
- **Access Control**: Role-based permissions for election administrators and voters

## Smart Contracts

### 1. Election Manager Contract (`election-manager.clar`)
Handles the core election lifecycle:
- Election creation and configuration
- Voting period management
- Candidate registration
- Election state transitions
- Result compilation

### 2. Voting Contract (`voting-contract.clar`)
Manages the voting process:
- Voter registration and verification
- Vote casting and validation
- Vote privacy protection
- Anti-double voting mechanisms

## Architecture

```
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│   Village       │    │   Election      │    │   Voting        │
│   Residents     │───▶│   Manager       │───▶│   Contract      │
│                 │    │   Contract      │    │                 │
└─────────────────┘    └─────────────────┘    └─────────────────┘
                                │
                                ▼
                       ┌─────────────────┐
                       │   Stacks        │
                       │   Blockchain    │
                       └─────────────────┘
```

## Usage

### For Election Administrators
1. Deploy the contracts to the Stacks blockchain
2. Create a new election with candidates and voting period
3. Register eligible voters
4. Monitor the election process
5. Publish results after voting ends

### For Voters
1. Verify voter registration status
2. Review candidate information
3. Cast vote during the voting period
4. Verify vote was recorded correctly
5. View election results

### For Candidates
1. Register for upcoming elections
2. Submit candidate information and platform
3. Monitor vote counts in real-time
4. Access final election results

## Technical Specifications

### Blockchain: Stacks
### Smart Contract Language: Clarity
### Development Framework: Clarinet
### Testing: Vitest with TypeScript

## Project Structure

```
electnet/
├── contracts/
│   ├── election-manager.clar      # Core election management
│   └── voting-contract.clar       # Voting mechanism
├── tests/
│   ├── election-manager_test.ts   # Election manager tests
│   └── voting-contract_test.ts    # Voting contract tests
├── settings/
│   ├── Devnet.toml               # Development network settings
│   ├── Testnet.toml              # Testnet configuration
│   └── Mainnet.toml              # Mainnet configuration
├── Clarinet.toml                 # Project configuration
├── package.json                  # Node.js dependencies
└── README.md                     # This file
```

## Development Setup

### Prerequisites
- [Clarinet](https://docs.hiro.so/clarinet) installed
- [Node.js](https://nodejs.org/) (v16 or higher)
- [Git](https://git-scm.com/)

### Installation
```bash
# Clone the repository
git clone <repository-url>
cd electnet

# Install dependencies
npm install

# Run tests
npm test

# Check contract syntax
clarinet check
```

## Testing

The project includes comprehensive tests covering:
- Election creation and management
- Voter registration and verification
- Vote casting and validation
- Result compilation and transparency
- Error handling and edge cases

Run tests with:
```bash
npm test
```

## Deployment

### Development Network
```bash
clarinet integrate
```

### Testnet Deployment
```bash
clarinet deploy --testnet
```

### Mainnet Deployment
```bash
clarinet deploy --mainnet
```

## Security Considerations

- All votes are cryptographically secured on the blockchain
- Voter privacy is maintained through anonymous voting mechanisms
- Election results are tamper-proof due to blockchain immutability
- Smart contract code is open-source and auditable
- Access controls prevent unauthorized election modifications

## Contributing

1. Fork the repository
2. Create a feature branch
3. Add comprehensive tests for new functionality
4. Ensure all tests pass with `clarinet check`
5. Submit a pull request

## License

This project is open-source and available under the MIT License.

## Support

For questions, issues, or contributions, please open an issue in the GitHub repository.

---

**Electnet** - Bringing transparency and trust to village elections through blockchain technology.
