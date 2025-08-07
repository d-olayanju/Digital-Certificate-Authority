# Digital Certificate Authority Smart Contract

A decentralized system for managing educational credentials on the Stacks blockchain, enabling secure issuance, verification, and transfer of academic certificates.

## Overview

This smart contract creates a trustless platform where educational institutions can issue digital credentials to students, with built-in verification mechanisms and transparent tracking of credential ownership and validation history.

## Features

- **Institution Registration & Accreditation**: Educational institutions can register and await accreditation from the authority controller
- **Credential Issuance**: Accredited institutions can issue digital academic credentials to students
- **Ownership Management**: Credentials can be transferred between parties with full ownership tracking
- **Verification Trail**: Complete audit trail of all credential verification steps
- **Fee Processing**: Automated STX payments between students and institutions
- **Honors Recognition**: Special marking for honors-level credentials

## Key Components

### Data Structures

- **Educational Institutions**: Maps institution addresses to their names and accreditation status
- **Academic Credentials**: Stores credential details including issuer, holder, status, and metadata
- **Verification Trail**: Records all verification steps with timestamps and locations

### Access Control

- **Authority Controller**: Can accredit institutions (set during contract deployment)
- **Accredited Institutions**: Can issue new credentials
- **Credential Holders**: Can transfer credentials and add verification steps

## Main Functions

### Institution Management
- `register-institution(institution-name)` - Register a new educational institution
- `accredit-institution(institution)` - Accredit an institution (admin only)

### Credential Operations
- `issue-credential(credential-name, honors-level, credit-hours)` - Issue a new credential
- `transfer-credential(credential-id, new-holder)` - Transfer credential ownership
- `process-credential-fee(credential-id)` - Process STX payment for credential

### Verification & Tracking
- `add-verification-step(credential-id, verification-step, verification-location)` - Add verification record
- `verify-honors-status(credential-id)` - Check if credential is honors-level

### Read-Only Functions
- `get-credential-data(credential-id)` - Retrieve credential details
- `get-institution-data(address)` - Get institution information
- `get-verification-step(credential-id, verification-step)` - Get specific verification record

## Error Codes

- `u100` - Admin/Controller access required
- `u101` - Not a registered institution
- `u102` - Invalid credential ID
- `u103` - Invalid status update
- `u104` - Access denied
- `u105` - Institution already registered

## Usage Example

```clarity
;; 1. Register an institution
(contract-call? .certificate-authority register-institution "University of Example")

;; 2. Admin accredits the institution
(contract-call? .certificate-authority accredit-institution 'SP1234...)

;; 3. Institution issues a credential
(contract-call? .certificate-authority issue-credential "Bachelor of Science" true u120)

;; 4. Transfer credential to student
(contract-call? .certificate-authority transfer-credential u1 'SP5678...)

;; 5. Student pays credential fee
(contract-call? .certificate-authority process-credential-fee u1)
```

## Security Features

- Only accredited institutions can issue credentials
- Credential holders have exclusive transfer rights
- All state changes are timestamped with block height
- Immutable audit trail for all verification steps
- Protected admin functions for accreditation

## Token Economics

- Credential fees are paid in STX tokens
- Credit hours determine the payment amount (1 credit hour = 1 micro-STX)
- Payments flow directly from students to issuing institutions
- No platform fees or intermediaries

