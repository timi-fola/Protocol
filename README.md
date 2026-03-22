# Protocol

Therapeutic method IP registry on the Stacks blockchain. Protocol enables inventors, research institutions, and pharmaceutical companies to register, manage, and license treatment protocols, clinical workflows, and medical procedure innovations. Each protocol advances through a structured regulatory pipeline with on-chain milestone tracking, contributor revenue sharing, and IP dispute resolution.

---

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Contract Architecture](#contract-architecture)
  - [Status Lifecycle](#status-lifecycle)
  - [Milestone Types](#milestone-types)
  - [License Types](#license-types)
  - [Error Codes](#error-codes)
- [Contract Functions](#contract-functions)
  - [Admin Functions](#admin-functions)
  - [Protocol Registration](#protocol-registration)
  - [Status Management](#status-management)
  - [Milestone Tracking](#milestone-tracking)
  - [Licensing](#licensing)
  - [Disputes](#disputes)
  - [Read-Only Functions](#read-only-functions)
- [Installation](#installation)
- [Testing](#testing)
- [Deployment](#deployment)
- [Usage Examples](#usage-examples)
- [Security Considerations](#security-considerations)

---

## Overview

Protocol is a Clarity smart contract deployed on the Stacks blockchain. It provides a trustless, auditable registry for therapeutic method intellectual property. Owners register protocols with a SHA-256 hash of the full IP document, advance the protocol through each clinical trial phase, attach regulatory milestones with supporting evidence hashes, and grant exclusive or non-exclusive licenses to partners. All state transitions are enforced on-chain, creating an immutable record for regulatory, legal, and commercial purposes.

---

## Features

- **Protocol Registration** - Register treatment protocols, clinical workflows, and medical procedure innovations with an on-chain IP document hash and full metadata.
- **Sequential Regulatory Pipeline** - Enforce one-step-at-a-time status progression from Draft through Pre-Clinical, Phase I-III trials, Regulatory Submission, Approval, and Market. Revocation is available from any stage.
- **Regulatory Milestone Tracking** - Attach up to 32 milestones per protocol. Each milestone records a target block, an evidence hash, and the identity of the verifying party.
- **Approved Verifier Network** - The contract owner designates trusted verifiers (e.g., regulatory bodies or auditors) who can independently attest milestone completion.
- **Contributor Revenue Sharing** - Record co-owner and contributor relationships with per-contributor share percentages expressed in basis points.
- **Flexible Licensing** - Grant exclusive, non-exclusive, or sublicensable licenses with per-territory and per-royalty configurations. Licenses can be time-bounded or perpetual.
- **Sublicense Tracking** - Licensees holding a sublicensable license can mark it as sublicensed on-chain.
- **IP Dispute Resolution** - Any principal can file a dispute against a protocol. The contract owner acts as arbitrator and records the final outcome on-chain.
- **Ownership Transfer** - Owners of transferable protocols can assign ownership to a new principal.
- **IP Document Versioning** - Update the IP hash after protocol revisions; the contract auto-increments a version counter.

---

## Contract Architecture

### Status Lifecycle

Protocols move through the following statuses in strict sequential order. Revocation (`STATUS-REVOKED`) is permitted from any status.

| Value | Constant | Description |
|-------|----------|-------------|
| 0 | `STATUS-DRAFT` | Initial draft or pre-clinical concept |
| 1 | `STATUS-PRECLINICAL` | Pre-clinical research phase |
| 2 | `STATUS-PHASE1` | Phase I clinical trial |
| 3 | `STATUS-PHASE2` | Phase II clinical trial |
| 4 | `STATUS-PHASE3` | Phase III clinical trial |
| 5 | `STATUS-REGULATORY` | Regulatory submission and review |
| 6 | `STATUS-APPROVED` | Regulatory approval granted |
| 7 | `STATUS-MARKET` | On market or in active clinical use |
| 8 | `STATUS-REVOKED` | Approval revoked or protocol discontinued |

### Milestone Types

| Value | Constant | Description |
|-------|----------|-------------|
| 0 | `MILESTONE-IND` | Investigational New Drug application |
| 1 | `MILESTONE-PHASE1-START` | Phase I trial initiation |
| 2 | `MILESTONE-PHASE1-END` | Phase I trial completion |
| 3 | `MILESTONE-PHASE2-START` | Phase II trial initiation |
| 4 | `MILESTONE-PHASE2-END` | Phase II trial completion |
| 5 | `MILESTONE-PHASE3-START` | Phase III trial initiation |
| 6 | `MILESTONE-PHASE3-END` | Phase III trial completion |
| 7 | `MILESTONE-NDA` | New Drug or Procedure Application filing |
| 8 | `MILESTONE-APPROVAL` | Regulatory approval received |
| 9 | `MILESTONE-LAUNCH` | Commercial or clinical launch |
| 10 | `MILESTONE-CUSTOM` | Custom milestone defined by the owner |

### License Types

| Value | Constant | Description |
|-------|----------|-------------|
| 0 | `LICENSE-EXCLUSIVE` | Exclusive license in the specified territory |
| 1 | `LICENSE-NON-EXCLUSIVE` | Non-exclusive license |
| 2 | `LICENSE-SUBLICENSABLE` | License that may be further sublicensed |

### Error Codes

| Code | Constant | Meaning |
|------|----------|---------|
| u100 | `ERR-NOT-AUTHORIZED` | Caller does not have the required role |
| u101 | `ERR-NOT-FOUND` | Protocol, license, milestone, or dispute does not exist |
| u102 | `ERR-ALREADY-EXISTS` | Entity already exists |
| u103 | `ERR-INVALID-STATUS` | Status value or transition is invalid |
| u104 | `ERR-INVALID-PARAMS` | One or more parameters are out of range or empty |
| u105 | `ERR-NOT-OWNER` | Caller is not the protocol owner |
| u106 | `ERR-MILESTONE-NOT-FOUND` | Milestone ID does not exist |
| u107 | `ERR-MILESTONE-COMPLETE` | Milestone has already been completed |
| u108 | `ERR-LICENSE-EXPIRED` | License has passed its expiry block |
| u109 | `ERR-NOT-LICENSEE` | Caller is not the license holder |
| u110 | `ERR-TRANSFER-NOT-ALLOWED` | Protocol is not marked as transferable |

---

## Contract Functions

### Admin Functions

#### `set-verifier`

```clarity
(define-public (set-verifier (verifier principal) (active bool)))
```

Adds or deactivates an approved regulatory milestone verifier.

| Parameter | Type | Description |
|-----------|------|-------------|
| `verifier` | `principal` | The address to grant or revoke verifier status |
| `active` | `bool` | `true` to activate, `false` to deactivate |

**Authorization:** Contract owner only.  
**Returns:** `(ok true)` on success.

---

### Protocol Registration

#### `register-protocol`

```clarity
(define-public (register-protocol
    (title            (string-ascii 128))
    (description      (string-ascii 512))
    (protocol-type    (string-ascii 64))
    (therapeutic-area (string-ascii 64))
    (ip-hash          (string-ascii 64))
    (transferable     bool)))
```

Registers a new therapeutic protocol. Assigns a monotonically increasing protocol ID and records the caller as owner. The protocol is created with `STATUS-DRAFT`.

| Parameter | Type | Description |
|-----------|------|-------------|
| `title` | `string-ascii 128` | Human-readable name of the protocol (must be non-empty) |
| `description` | `string-ascii 512` | Full description of the therapeutic method |
| `protocol-type` | `string-ascii 64` | Category such as `"treatment"`, `"workflow"`, or `"procedure"` |
| `therapeutic-area` | `string-ascii 64` | Medical domain such as `"oncology"` or `"cardiology"` |
| `ip-hash` | `string-ascii 64` | SHA-256 hex digest of the IP document (must be non-empty) |
| `transferable` | `bool` | Whether ownership can be transferred to another principal |

**Returns:** `(ok uint)` where the uint is the new protocol ID.

---

#### `update-ip-hash`

```clarity
(define-public (update-ip-hash (protocol-id uint) (new-hash (string-ascii 64))))
```

Replaces the IP document hash after a revision. Increments the protocol version counter.

| Parameter | Type | Description |
|-----------|------|-------------|
| `protocol-id` | `uint` | ID of the protocol to update |
| `new-hash` | `string-ascii 64` | SHA-256 hex digest of the revised IP document |

**Authorization:** Protocol owner only.  
**Returns:** `(ok true)` on success.

---

#### `add-contributor`

```clarity
(define-public (add-contributor (protocol-id uint) (contributor principal) (share-bps uint)))
```

Associates a contributor with a protocol and records their revenue share.

| Parameter | Type | Description |
|-----------|------|-------------|
| `protocol-id` | `uint` | ID of the target protocol |
| `contributor` | `principal` | Address of the contributor |
| `share-bps` | `uint` | Revenue share in basis points (0-10000, where 10000 = 100%) |

**Authorization:** Protocol owner only.  
**Returns:** `(ok true)` on success.

---

#### `transfer-ownership`

```clarity
(define-public (transfer-ownership (protocol-id uint) (new-owner principal)))
```

Transfers protocol ownership to a new principal. Only permitted when the protocol was registered with `transferable` set to `true`.

| Parameter | Type | Description |
|-----------|------|-------------|
| `protocol-id` | `uint` | ID of the protocol to transfer |
| `new-owner` | `principal` | Address of the incoming owner |

**Authorization:** Current protocol owner only.  
**Returns:** `(ok true)` on success.

---

### Status Management

#### `advance-status`

```clarity
(define-public (advance-status (protocol-id uint) (new-status uint)))
```

Advances the protocol to the next status in the regulatory pipeline. Transitions must be sequential (current status + 1). Jumping multiple steps in a single call is not permitted. Revocation is always permitted regardless of current status.

| Parameter | Type | Description |
|-----------|------|-------------|
| `protocol-id` | `uint` | ID of the protocol to advance |
| `new-status` | `uint` | Target status value (0-8) |

**Authorization:** Protocol owner only.  
**Returns:** `(ok true)` on success.

---

#### `revoke-protocol`

```clarity
(define-public (revoke-protocol (protocol-id uint)))
```

Sets the protocol status to `STATUS-REVOKED` immediately, regardless of the current status.

| Parameter | Type | Description |
|-----------|------|-------------|
| `protocol-id` | `uint` | ID of the protocol to revoke |

**Authorization:** Protocol owner or contract owner.  
**Returns:** `(ok true)` on success.

---

### Milestone Tracking

#### `add-milestone`

```clarity
(define-public (add-milestone
    (protocol-id    uint)
    (milestone-type uint)
    (label          (string-ascii 128))
    (notes          (string-ascii 512))
    (target-block   uint)
    (evidence-hash  (string-ascii 64))))
```

Attaches a new regulatory milestone to a protocol. Each protocol supports a maximum of 32 milestones.

| Parameter | Type | Description |
|-----------|------|-------------|
| `protocol-id` | `uint` | ID of the parent protocol |
| `milestone-type` | `uint` | Milestone category (0-10, see Milestone Types table) |
| `label` | `string-ascii 128` | Short descriptive label (must be non-empty) |
| `notes` | `string-ascii 512` | Detailed notes or context |
| `target-block` | `uint` | Stacks block height by which completion is expected |
| `evidence-hash` | `string-ascii 64` | SHA-256 hash of the supporting evidence document |

**Authorization:** Protocol owner only.  
**Returns:** `(ok uint)` where the uint is the new milestone ID.

---

#### `complete-milestone`

```clarity
(define-public (complete-milestone (milestone-id uint) (evidence-hash (string-ascii 64))))
```

Marks a milestone as achieved. Records the block height at completion and the address of the verifying party.

| Parameter | Type | Description |
|-----------|------|-------------|
| `milestone-id` | `uint` | ID of the milestone to complete |
| `evidence-hash` | `string-ascii 64` | SHA-256 hash of the completion evidence |

**Authorization:** Protocol owner or any approved verifier.  
**Returns:** `(ok true)` on success.

---

#### `update-milestone-notes`

```clarity
(define-public (update-milestone-notes (milestone-id uint) (notes (string-ascii 512)) (target-block uint)))
```

Updates the notes and target block of an incomplete milestone. Cannot be called after a milestone is marked complete.

| Parameter | Type | Description |
|-----------|------|-------------|
| `milestone-id` | `uint` | ID of the milestone to update |
| `notes` | `string-ascii 512` | Revised notes |
| `target-block` | `uint` | Revised expected completion block |

**Authorization:** Protocol owner only.  
**Returns:** `(ok true)` on success.

---

### Licensing

#### `grant-license`

```clarity
(define-public (grant-license
    (protocol-id  uint)
    (licensee     principal)
    (license-type uint)
    (territory    (string-ascii 64))
    (royalty-bps  uint)
    (duration     uint)))
```

Grants a license for a protocol to a licensee. Each protocol supports a maximum of 64 licenses.

| Parameter | Type | Description |
|-----------|------|-------------|
| `protocol-id` | `uint` | ID of the protocol being licensed |
| `licensee` | `principal` | Address of the license recipient |
| `license-type` | `uint` | License category (0=exclusive, 1=non-exclusive, 2=sublicensable) |
| `territory` | `string-ascii 64` | Geographic or regulatory territory (e.g., `"US"`, `"EU"`, `"global"`) |
| `royalty-bps` | `uint` | Royalty rate in basis points (0-10000) |
| `duration` | `uint` | License duration in Stacks blocks; use `u0` for a perpetual license |

**Authorization:** Protocol owner only.  
**Returns:** `(ok uint)` where the uint is the new license ID.

---

#### `revoke-license`

```clarity
(define-public (revoke-license (license-id uint)))
```

Deactivates an active license. The license record is preserved on-chain with `active` set to `false`.

| Parameter | Type | Description |
|-----------|------|-------------|
| `license-id` | `uint` | ID of the license to revoke |

**Authorization:** Licensor (the principal who granted the license) only.  
**Returns:** `(ok true)` on success.

---

#### `mark-sublicensed`

```clarity
(define-public (mark-sublicensed (license-id uint)))
```

Records that a sublicensable license has been further sublicensed. Only valid for licenses of type `LICENSE-SUBLICENSABLE`.

| Parameter | Type | Description |
|-----------|------|-------------|
| `license-id` | `uint` | ID of the sublicensable license |

**Authorization:** Licensee only.  
**Returns:** `(ok true)` on success.

---

### Disputes

#### `file-dispute`

```clarity
(define-public (file-dispute
    (protocol-id   uint)
    (respondent    principal)
    (reason        (string-ascii 512))
    (evidence-hash (string-ascii 64))))
```

Files an IP dispute regarding a protocol. Any principal can act as claimant.

| Parameter | Type | Description |
|-----------|------|-------------|
| `protocol-id` | `uint` | ID of the protocol under dispute |
| `respondent` | `principal` | Address of the party being disputed |
| `reason` | `string-ascii 512` | Description of the dispute (must be non-empty) |
| `evidence-hash` | `string-ascii 64` | SHA-256 hash of the supporting evidence document |

**Returns:** `(ok uint)` where the uint is the new dispute ID.

---

#### `resolve-dispute`

```clarity
(define-public (resolve-dispute (dispute-id uint) (outcome (string-ascii 128))))
```

Resolves an open dispute. The contract owner acts as on-chain arbitrator and records the final outcome.

| Parameter | Type | Description |
|-----------|------|-------------|
| `dispute-id` | `uint` | ID of the dispute to resolve |
| `outcome` | `string-ascii 128` | Description of the resolution decision |

**Authorization:** Contract owner only.  
**Returns:** `(ok true)` on success.

---

### Read-Only Functions

#### `get-protocol`

```clarity
(define-read-only (get-protocol (protocol-id uint)))
```

Returns the full protocol record or `none` if the protocol does not exist.

---

#### `get-protocol-status`

```clarity
(define-read-only (get-protocol-status (protocol-id uint)))
```

Returns `(ok uint)` with the current status value, or `ERR-NOT-FOUND`.

---

#### `get-contributor-share`

```clarity
(define-read-only (get-contributor-share (protocol-id uint) (contributor principal)))
```

Returns the contributor record including `share-bps`, or `none` if the contributor is not registered.

---

#### `get-milestone`

```clarity
(define-read-only (get-milestone (milestone-id uint)))
```

Returns the full milestone record or `none`.

---

#### `get-milestone-id-at`

```clarity
(define-read-only (get-milestone-id-at (protocol-id uint) (idx uint)))
```

Returns the milestone ID stored at position `idx` in a protocol's milestone index, or `none`.

---

#### `get-milestone-count`

```clarity
(define-read-only (get-milestone-count (protocol-id uint)))
```

Returns `(ok uint)` with the total number of milestones attached to a protocol, or `ERR-NOT-FOUND`.

---

#### `get-license`

```clarity
(define-read-only (get-license (license-id uint)))
```

Returns the full license record or `none`.

---

#### `get-license-id-at`

```clarity
(define-read-only (get-license-id-at (protocol-id uint) (idx uint)))
```

Returns the license ID stored at position `idx` in a protocol's license index, or `none`.

---

#### `get-license-count`

```clarity
(define-read-only (get-license-count (protocol-id uint)))
```

Returns `(ok uint)` with the total number of licenses granted for a protocol, or `ERR-NOT-FOUND`.

---

#### `is-license-active`

```clarity
(define-read-only (is-license-active (license-id uint)))
```

Returns `(ok true)` if the license exists, has `active` set to `true`, and either is perpetual (`expiry-block = u0`) or the current block height is less than the expiry block. Returns `(ok false)` otherwise, or `ERR-NOT-FOUND` if the license does not exist.

---

#### `get-dispute`

```clarity
(define-read-only (get-dispute (dispute-id uint)))
```

Returns the full dispute record or `none`.

---

#### `is-verifier`

```clarity
(define-read-only (is-verifier (addr principal)))
```

Returns `true` if the address is registered as an active verifier, `false` otherwise.

---

#### `get-nonces`

```clarity
(define-read-only (get-nonces))
```

Returns a map containing the current ID counters for all entity types:

```clarity
{
  protocols:  uint,
  milestones: uint,
  licenses:   uint,
  disputes:   uint
}
```

---

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2.0.0 or later
- [Node.js](https://nodejs.org/) v18 or later (for test scripts)
- [Stacks CLI](https://docs.hiro.so/stacks-cli) (for mainnet/testnet deployment)

### Install Clarinet

On macOS with Homebrew:

```bash
brew install clarinet
```

On Linux or Windows (via installer script):

```bash
curl -L https://github.com/hirosystems/clarinet/releases/latest/download/clarinet-linux-x64.tar.gz | tar xz
sudo mv clarinet /usr/local/bin
```

Verify the installation:

```bash
clarinet --version
```

### Clone the Repository

```bash
git clone https://github.com/your-org/protocol.git
cd protocol
```

### Project Structure

```
protocol/
├── contracts/
│   └── Protocol.clar
├── tests/
│   └── protocol.test.ts
├── Clarinet.toml
└── README.md
```

### Initialize with Clarinet

If starting from scratch, initialize a new Clarinet project and add the contract:

```bash
clarinet new protocol
cd protocol
clarinet contract new Protocol
```

Copy the contents of `Protocol.clar` into `contracts/Protocol.clar`.

---

## Testing

Run the full test suite using Clarinet's built-in test runner:

```bash
clarinet test
```

Run tests with verbose output:

```bash
clarinet test --reporter=verbose
```

Launch the Clarinet console to interact with the contract manually:

```bash
clarinet console
```

Example console interaction:

```clarity
;; Register a protocol
(contract-call? .Protocol register-protocol
  "Targeted Oncology Infusion Protocol v1"
  "A standardized treatment workflow for targeted oncology drug delivery."
  "treatment"
  "oncology"
  "a3f1c2d4e5b6a7f8c9d0e1f2a3b4c5d6e7f8a9b0c1d2e3f4a5b6c7d8e9f0a1b2"
  true)

;; Advance to pre-clinical
(contract-call? .Protocol advance-status u0 u1)

;; Add a Phase I start milestone
(contract-call? .Protocol add-milestone
  u0
  u1
  "Phase I Trial Initiation"
  "First patient enrolled at Memorial Research Center."
  u150000
  "b1c2d3e4f5a6b7c8d9e0f1a2b3c4d5e6f7a8b9c0d1e2f3a4b5c6d7e8f9a0b1c2")
```

---

## Deployment

### Testnet Deployment

1. Configure your testnet account in `Clarinet.toml` or export your private key:

```bash
export STACKS_PRIVATE_KEY=<your-testnet-private-key>
```

2. Deploy using the Stacks CLI:

```bash
stx deploy_contract Protocol contracts/Protocol.clar \
  --testnet \
  --fee 2000 \
  --nonce <your-nonce>
```

Alternatively, use [Hiro Platform](https://platform.hiro.so) for a guided deployment workflow.

3. Verify deployment by querying the contract on the [Stacks Explorer (testnet)](https://explorer.hiro.so/?chain=testnet).

### Mainnet Deployment

1. Ensure you have sufficient STX for transaction fees (minimum recommended: 1 STX).

2. Deploy using the Stacks CLI pointed at mainnet:

```bash
stx deploy_contract Protocol contracts/Protocol.clar \
  --mainnet \
  --fee 5000 \
  --nonce <your-nonce>
```

3. After deployment, call `set-verifier` to register at least one trusted verifier before registering live protocols:

```bash
stx call_contract_func \
  <your-address> Protocol set-verifier \
  --args "'<verifier-address>" true \
  --mainnet
```

4. Confirm the deployment on the [Stacks Explorer (mainnet)](https://explorer.hiro.so).

### Post-Deployment Checklist

- [ ] Verify the contract owner address matches the deploying wallet.
- [ ] Register at least one approved verifier via `set-verifier`.
- [ ] Register your first protocol via `register-protocol`.
- [ ] Confirm `get-nonces` returns the expected initial counters.
- [ ] Run a test `advance-status` call to confirm status transitions are functioning.

---

## Usage Examples

### Registering a Protocol and Advancing Through Phases

```clarity
;; Step 1: Register
(contract-call? .Protocol register-protocol
  "Cardio Rehabilitation Workflow"
  "Standardized post-cardiac-event rehabilitation procedure."
  "workflow"
  "cardiology"
  "e3f4a5b6c7d8e9f0a1b2c3d4e5f6a7b8c9d0e1f2a3b4c5d6e7f8a9b0c1d2e3f4"
  true)
;; => (ok u0)

;; Step 2: Move to pre-clinical
(contract-call? .Protocol advance-status u0 u1)

;; Step 3: Move to Phase I
(contract-call? .Protocol advance-status u0 u2)
```

### Granting a Time-Bounded Exclusive License

```clarity
;; Grant an exclusive 2-year license (~105,120 blocks at ~10 min/block)
(contract-call? .Protocol grant-license
  u0
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ
  u0
  "US"
  u500
  u105120)
;; => (ok u0)
```

### Checking License Validity

```clarity
(contract-call? .Protocol is-license-active u0)
;; => (ok true)  ;; if within expiry block
```

### Filing and Resolving a Dispute

```clarity
;; File a dispute
(contract-call? .Protocol file-dispute
  u0
  'SP3FBR2AGK5H9QBDH3EEN6DF8EK8JY7RX8QJ5SVTE
  "Unauthorized clinical use of registered procedure."
  "f1a2b3c4d5e6f7a8b9c0d1e2f3a4b5c6d7e8f9a0b1c2d3e4f5a6b7c8d9e0f1a2")
;; => (ok u0)

;; Resolve (contract owner only)
(contract-call? .Protocol resolve-dispute u0 "Ruling in favor of claimant. Cease and desist issued.")
```

---

## Security Considerations

**Contract Owner Authority** - The deploying address is permanently recorded as `CONTRACT-OWNER` at deploy time. This address can add and remove verifiers, act as dispute arbitrator, and revoke any protocol. Protect this key carefully.

**IP Hash Integrity** - The contract stores SHA-256 hashes of IP documents but does not verify their contents or the integrity of the hashing process. Owners are responsible for generating and verifying hashes off-chain before submission.

**Sequential Status Enforcement** - `advance-status` enforces that the next status is exactly `current + 1`. This prevents skipping clinical phases, but owners must ensure off-chain clinical processes actually correspond to on-chain status changes.

**Milestone Limits** - Each protocol is capped at 32 milestones and 64 licenses. Plan your milestone and licensing structure before registering protocols on mainnet.

**Verifier Trust** - Approved verifiers can mark any milestone as complete. Only grant verifier status to principals whose identities and authority are independently verified.

**Revocation Finality** - Once a protocol is revoked it cannot be re-activated. There is no un-revoke function.

**Perpetual Licenses** - Licenses created with `duration = u0` never expire. Review licensing terms carefully before granting perpetual rights.

**No On-Chain Royalty Disbursement** - `royalty-bps` and `share-bps` are stored as informational records. This contract does not automatically collect or distribute funds; royalty enforcement must be handled off-chain or via a separate payment contract.