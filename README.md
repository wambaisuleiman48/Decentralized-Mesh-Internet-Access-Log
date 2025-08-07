# 🌐 Decentralized Mesh Internet Access Log

Track usage, access points, and contributors of mesh networks using on-chain microtransactions powered by Stacks blockchain.

## 📋 Overview

This smart contract enables decentralized mesh network management where:
- 📡 Contributors register access points and earn STX
- 👥 Users pay for internet access via microtransactions  
- 📊 All usage and earnings are tracked on-chain
- 🏆 Contributors build reputation through service quality

## 🚀 Features

- **Access Point Registration** 📍 - Register mesh network nodes with location, bandwidth, and pricing
- **Usage Sessions** ⏱️ - Track user sessions with data consumption and automatic billing
- **Microtransactions** 💰 - Pay for internet access using STX tokens
- **Contributor Earnings** 💎 - Automatic payment distribution to access point owners
- **Reputation System** ⭐ - Build trust through successful service provision
- **Network Analytics** 📈 - View total stats across the mesh network

## 🛠️ Usage Instructions

### For Access Point Providers

1. **Register Your Access Point** 📡
```clarity
(contract-call? .Decentralized-Mesh-Internet-Access register-access-point 
  "Downtown Coffee Shop" 
  u100000000  ; 100 Mbps bandwidth
  u1000)      ; 1000 micro-STX per MB
```

2. **Manage Access Point Status** 🔧
```clarity
(contract-call? .Decentralized-Mesh-Internet-Access update-access-point-status 
  u1         ; access point ID
  "inactive") ; new status
```

3. **Withdraw Earnings** 💸
```clarity
(contract-call? .Decentralized-Mesh-Internet-Access withdraw-earnings)
```

### For Internet Users

1. **Deposit Funds** 💳
```clarity
(contract-call? .Decentralized-Mesh-Internet-Access deposit-funds u5000000) ; 5 STX
```

2. **Start Internet Session** 🌐
```clarity
(contract-call? .Decentralized-Mesh-Internet-Access start-session u1) ; access point ID
```

3. **End Session & Pay** ✅
```clarity
(contract-call? .Decentralized-Mesh-Internet-Access end-session 
  u1      ; session ID
  u50000) ; data consumed in MB
```

### Read-Only Functions

- **Check Access Point** 🔍
```clarity
(contract-call? .Decentralized-Mesh-Internet-Access get-access-point u1)
```

- **View Network Stats** 📊
```clarity
(contract-call? .Decentralized-Mesh-Internet-Access get-network-stats)
```

- **Check User Balance** 💰
```clarity
(contract-call? .Decentralized-Mesh-Internet-Access get-user-balance 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

## 🔧 Development Setup

1. **Install Clarinet** 
```bash
npm install -g @hirosystems/clarinet-cli
```

2. **Clone and Setup**
```bash
git clone <repository-url>
cd Decentralized-Mesh-Internet-Access-Log
clarinet console
```

3. **Deploy Contract**
```bash
clarinet deployments generate --devnet
clarinet deployments apply --devnet
```

## 🧪 Testing

Run the test suite:
```bash
clarinet test
```

## 📝 Contract Structure

### Data Maps
- `access-points` - Registered mesh network nodes
- `usage-sessions` - User internet sessions  
- `contributor-stats` - Provider earnings and reputation
- `user-balances` - User prepaid account balances

### Key Functions
- `register-access-point` - Add new mesh node
- `start-session` / `end-session` - Manage user sessions
- `deposit-funds` / `withdraw-earnings` - Handle payments
- `get-network-stats` - View network metrics

## 💡 Use Cases

- **Community WiFi Networks** 🏘️ - Monetize shared internet access
- **Event Connectivity** 🎪 - Temporary mesh networks for festivals/conferences
- **Rural Internet Access** 🌾 - Decentralized internet in underserved areas
- **Disaster Recovery** 🚨 - Emergency communication networks

## 🛡️ Security Features

- Owner-only access point management
- Session validation and authorization
- Automatic payment verification
- Balance checking before transactions

## 📄 License

MIT License - Build the decentralized internet! 🌐✨
