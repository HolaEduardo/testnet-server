# Popcorn Identity Server - Security Infrastructure

## Architecture: Bank-Grade Governance
This server is a critical component of the Popcorn governance protocol. It acts as an **Identity Provider** for high-integrity wallets (Signers and Council members) using a combination of Web3Auth and custom RSA-signed JWTs.

### Core Security Principles
1. **Infrastructure Segregation**: This server should manage ONLY one group of identities (e.g., only Signers OR only Council). NEVER host both Signer and Council identities on the same physical server or under the same RSA private key. Host them in independent microservices.
2. **Logic vs. Custody**: The server manages execution identities (Smart Accounts), but the final authority resides in the Smart Contracts' internal MultiSig logic (`MultiSigBase`).
3. **Identity Sovereignty**: Each `walletId` managed by this server has its own deterministic EOA and Smart Account.

### API Entry Points

#### 1. EOA Deployment (Traditional TX)
- **Endpoint**: `POST /wallet/deploy`
- **Use Case**: Used **ONLY** for deploying the initial infrastructure (e.g., `DeployFactory`).
- **Mechanism**: Signs and sends a transaction directly from the EOA private key.

#### 2. UserOperation Orchestration (Account Abstraction)
- **Endpoint**: `POST /multisig/send`
- **Use Case**: Used for **ALL** other protocol operations (Core contracts, Products, Role configuration).
- **Mechanism**: Orchestrates a `UserOperation` via a Bundler (Pimlico) using the MetaMask Smart Account. This allows batching multiple contract deployments or calls into a single transaction.

### Governance Roles (6-Wallet Strategy)
To maintain protocol integrity, 6 distinct identities are required:
- **Signer 1, 2, 3**: Operation consensus (requires 2/3 for daily tasks).
- **Council 1, 2, 3**: Emergency recovery and guardian interventions (requires 2/3 for rescue tasks).

### Technical Requirements
- **RSA Private Key**: Located in `secrets/private.key`. Used to sign the JWTs that Web3Auth validates to release the EOA keys.
- **Request Limits**: JSON payload limit is set to **10MB** to support large contract bytecodes.
- **Node Environment**: Requires a PostgreSQL database to track proposal history and confirmed transaction hashes.

---
**WARNING**: Compromising this server allows an attacker to propose transactions, but they still need to compromise a second independent server (reached the threshold) to execute any critical action.
