# 🌱 Token-Curated Registry for Certified Organic Producers

A community-maintained registry of certified organic producers built on Stacks blockchain. Economic incentives align token holders to curate a credible list of organic producers through staking and voting mechanisms.

## 🎯 Overview

This Token-Curated Registry (TCR) enables organic producers to apply for certification listing while allowing the community to challenge questionable applications. Through economic incentives, the registry maintains quality and credibility.

## ✨ Features

- 🚀 **Apply for Listing**: Organic producers can apply with stake
- ⚡ **Challenge System**: Community can challenge listings with economic backing  
- 🗳️ **Voting Mechanism**: Stakeholders vote on challenges
- 💰 **Economic Incentives**: Winners get rewards, losers forfeit stakes
- 📋 **Registry Status**: Track approved, pending, challenged, and rejected producers

## 🛠️ Usage Instructions

### For Organic Producers

#### Apply to Registry
```clarity
(contract-call? .Token-Curated-Registry apply-to-registry u2000)
```
- Minimum stake: 1000 STX (configurable)
- Status becomes "pending"
- 144 block challenge period begins

#### Finalize Application
```clarity
(contract-call? .Token-Curated-Registry finalize-application 'SP1ABC...)
```
- Call after challenge period expires
- Auto-approves if no challenges
- Stake returned to producer

### For Community Members

#### Challenge a Listing
```clarity
(contract-call? .Token-Curated-Registry challenge-listing 'SP1ABC... u1500)
```
- Challenge any pending/approved producer
- Must stake minimum amount
- Triggers voting period

#### Vote on Challenge
```clarity
(contract-call? .Token-Curated-Registry vote-on-challenge 'SP1ABC... u1 true u500)
```
- `true` = support challenge (remove producer)
- `false` = oppose challenge (keep producer)
- Stake your voting power

#### Resolve Challenge
```clarity
(contract-call? .Token-Curated-Registry resolve-challenge 'SP1ABC... u1)
```
- Call after voting period ends
- Distributes stakes based on outcome
- Updates producer status

### Query Functions

#### Check Producer Status
```clarity
(contract-call? .Token-Curated-Registry get-listing 'SP1ABC...)
```

#### Verify Approval
```clarity
(contract-call? .Token-Curated-Registry is-approved 'SP1ABC...)
```

#### Get Challenge Details
```clarity
(contract-call? .Token-Curated-Registry get-challenge 'SP1ABC... u1)
```

## ⚙️ Configuration

Contract owner can adjust parameters:

```clarity
(contract-call? .Token-Curated-Registry set-minimum-stake u2000)
(contract-call? .Token-Curated-Registry set-challenge-period u288)
(contract-call? .Token-Curated-Registry set-voting-period u288)
```

## 📊 Status Types

- **pending** 🟡 - Applied, awaiting challenge period
- **challenged** 🔴 - Under community review
- **approved** ✅ - Verified organic producer
- **rejected** ❌ - Failed community challenge

## 🏗️ Technical Details

- **Language**: Clarity Smart Contract
- **Blockchain**: Stacks
- **Default Periods**: 144 blocks (~24 hours)
- **Minimum Stake**: 1000 STX (configurable)

## 🚀 Getting Started

1. Clone this repository
2. Install Clarinet: `npm install -g @hirosystems/clarinet`
3. Deploy contract: `clarinet deploy`
4. Interact via Clarinet console or web interface

## 📝 Contract Functions

| Function | Purpose | Access |
|----------|---------|--------|
| `apply-to-registry` | Submit producer application | Public |
| `challenge-listing` | Challenge a producer | Public |
| `vote-on-challenge` | Vote on challenges | Public |
| `resolve-challenge` | Finalize challenge outcome | Public |
| `finalize-application` | Complete unchallenged applications | Public |
| `get-listing` | View producer details | Read-only |
| `is-approved` | Check approval status | Read-only |

## 🤝 Contributing

1. Fork the repository
2. Create feature branch
3. Submit pull request with clear description

## 📄 License

MIT License - see LICENSE file for details.

---

Built with ❤️ for sustainable agriculture and blockchain innovation 🌾
