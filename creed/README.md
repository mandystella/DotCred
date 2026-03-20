# DotCred

**Decentralized credential and reputation system built on the Stacks blockchain — anchored to Bitcoin.**

DotCred lets organizations, DAOs, and individuals issue verifiable, tamper-proof credentials to any
Stacks principal (including `.btc` BNS name holders). Credentials are soulbound — they live on-chain
and cannot be transferred, making them a true reflection of earned reputation.

---

## Why DotCred?

Traditional credential systems (LinkedIn, certificates, CVs) rely on centralized platforms that can
be gamed, deleted, or faked. DotCred solves this by:

- Anchoring credentials to **Bitcoin finality** via the Stacks blockchain
- Tying credentials to **BNS `.btc` names** — your on-chain identity
- Making credentials **non-transferable (soulbound)** — you earn them, they're yours
- Allowing **community endorsements** — your network backs your reputation
- Letting any app or contract **verify credentials on-chain** without trusting a third party

---

## Features

| Feature | Description |
|---|---|
|  Issuer Registry | Organizations register on-chain before issuing credentials |
|  Credential Issuance | Issue typed credentials (work, education, skill, achievement) with IPFS metadata |
|  Soulbound | Credentials cannot be transferred — only revoked by the original issuer |
|  On-chain Verification | Any contract or dApp can verify a credential's validity in real-time |
|  Endorsements | Third parties endorse credentials to signal social proof |
|  BNS Native | Works natively with `.btc` names as recipient identities |

---

## Smart Contract Overview

### Public Functions

(register-issuer (name (string-utf8 100)))
(deactivate-issuer)
(remove-issuer (issuer principal))           ;; owner only
(issue-credential (recipient principal) (credential-type ...) (title ...) (metadata-uri ...))
(revoke-credential (cred-id uint))
(endorse-credential (cred-id uint))

### Read-Only Functions

(get-credential (cred-id uint))
(get-recipient-credentials (recipient principal))
(get-issuer-credentials (issuer principal))
(get-issuer (issuer principal))
(verify-credential (cred-id uint))
(get-endorsement-count (cred-id uint))
(has-endorsed (cred-id uint) (endorser principal))
(get-total-credentials)

### Error Codes

| Code | Constant | Meaning |
|---|---|---|
| u100 | ERR-NOT-AUTHORIZED | Caller doesn't have permission |
| u101 | ERR-CREDENTIAL-NOT-FOUND | Credential ID doesn't exist |
| u102 | ERR-ALREADY-EXISTS | Duplicate issuer or endorsement |
| u103 | ERR-ALREADY-REVOKED | Credential already revoked |
| u104 | ERR-INVALID-INPUT | Empty strings or bad input |
| u105 | ERR-ISSUER-NOT-REGISTERED | Caller is not a registered issuer |
| u106 | ERR-SELF-ISSUE | Issuer cannot issue to themselves |

---

## Project Structure

dotcred/
├── contracts/
│   └── dotcred.clar
├── tests/
│   └── dotcred_test.ts
├── Clarinet.toml
└── README.md

---

## Getting Started

### Prerequisites
- Clarinet v1.7.1+
- Deno (for running tests)

### Run
```bash
git clone https://github.com/mandystella/DotCred.git
cd dotcred
clarinet check
clarinet test
clarinet console
```

### Example REPL Interaction
```clarity
(contract-call? .dotcred register-issuer u"Andela")

(contract-call? .dotcred issue-credential
  'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG
  u"work"
  u"Senior Clarity Developer"
  u"ipfs://QmYourHashHere"
)

(contract-call? .dotcred verify-credential u0)
```

---

## Roadmap

- [ ] Multi-sig credential issuance (M-of-N approvers)
- [ ] Credential expiry with block height TTL
- [ ] Frontend dApp with BNS name lookup
- [ ] sBTC-staked issuer bond
- [ ] Cross-contract credential gating for DAO access
- [ ] W3C Verifiable Credential export format
