# 🏥 Medical Research Funding Pool

A decentralized funding platform built on Stacks blockchain that connects medical researchers with donors to fund critical research projects.

## 🚀 Features

- **Researcher Registration**: Scientists can register with their credentials and institutional affiliation
- **Proposal Submission**: Submit detailed research proposals with funding goals and timelines
- **Community Voting**: Stakeholders vote on research proposals to guide funding decisions
- **Transparent Funding**: Direct contributions to approved research projects
- **Reputation System**: Track researcher success and build community trust
- **Refund Mechanism**: Automatic refunds if funding goals aren't met
- **Emergency Controls**: Administrative pause and deadline extension capabilities

## 📋 Contract Functions

### For Researchers 👩‍🔬

**Register as Researcher**
```clarity
(contract-call? .Medical-Research-Funding-Pool register-researcher "Dr. Jane Smith" "Harvard Medical School")
```

**Submit Research Proposal**
```clarity
(contract-call? .Medical-Research-Funding-Pool submit-proposal 
  "Cancer Immunotherapy Research" 
  "Investigating novel CAR-T cell therapies for solid tumors" 
  u1000000 
  u1008)  ;; ~1 week in blocks
```

**Extend Proposal Deadline**
```clarity
(contract-call? .Medical-Research-Funding-Pool extend-proposal-deadline u1 u144)  ;; +1 day
```

### For Donors 💰

**Contribute to Specific Proposal**
```clarity
(contract-call? .Medical-Research-Funding-Pool contribute-to-proposal u1)
```

**Donate to General Pool**
```clarity
(contract-call? .Medical-Research-Funding-Pool donate-to-pool)
```

**Request Refund** (if proposal fails)
```clarity
(contract-call? .Medical-Research-Funding-Pool refund-contributor u1)
```

### For Community 🗳️

**Vote on Proposals**
```clarity
(contract-call? .Medical-Research-Funding-Pool vote-on-proposal u1 true)  ;; Vote YES
```

### Read-Only Functions 📊

**Get Proposal Details**
```clarity
(contract-call? .Medical-Research-Funding-Pool get-proposal u1)
```

**Check Funding Progress**
```clarity
(contract-call? .Medical-Research-Funding-Pool calculate-funding-progress u1)
```

**View Pool Statistics**
```clarity
(contract-call? .Medical-Research-Funding-Pool get-funding-statistics)
```

**Get Researcher Information**
```clarity
(contract-call? .Medical-Research-Funding-Pool get-researcher u1)
```

## 🔧 Setup & Development

### Prerequisites
- [Clarinet](https://docs.hiro.so/stacks/clarinet)
- Node.js 16+

### Installation
```bash
git clone <repository-url>
cd Medical-Research-Funding-Pool
clarinet check
npm install
npm test
```

### Testing
```bash
clarinet check          # Syntax validation
npm test                # Unit tests
clarinet console        # Interactive testing
```

## 🏗️ Contract Architecture

### Data Structures
- **Researchers**: Verified scientists with reputation scores
- **Proposals**: Research funding requests with goals and timelines  
- **Votes**: Community decisions on proposal approval
- **Contributions**: Donor funding records
- **Donor Stats**: Contribution history and impact tracking

### Key Features
- ✅ Researcher verification and reputation tracking
- ✅ Time-bound proposals with automatic expiration
- ✅ Community voting mechanism for proposal approval
- ✅ Transparent fund management and distribution
- ✅ Automatic refunds for failed funding goals
- ✅ Emergency pause and administrative controls

## 🛡️ Security Features

- Owner-only administrative functions
- Input validation and error handling
- Automatic fund management with STX transfers
- Time-based proposal lifecycle management
- Double-voting prevention
- Overflow protection in calculations

## 📈 Usage Flow

1. **Researcher Registration**: Scientists register with credentials
2. **Proposal Creation**: Submit research proposals with funding goals
3. **Community Review**: Stakeholders vote on proposal merit
4. **Admin Approval**: Contract owner approves highly-voted proposals
5. **Funding Period**: Donors contribute to approved proposals
6. **Fund Release**: Successful proposals receive funding automatically
7. **Reputation Update**: Researcher reputation improves with successful projects

## 🤝 Contributing

This project aims to democratize medical research funding through blockchain technology. Contributions welcome!

## 📄 License

MIT License - See LICENSE file for details
