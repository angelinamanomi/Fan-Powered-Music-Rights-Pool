# 🎵 Fan-Powered Music Rights Pool

A decentralized music investment platform where fans can invest in upcoming artists and earn from their future royalties. Built on Stacks blockchain using Clarity smart contracts.

## 🎯 Features

- 🎤 **Artist Registration**: Musicians can register and create investment pools
- 💰 **Fan Investment**: Listeners invest STX to support their favorite artists
- 📊 **Royalty Distribution**: Automated distribution of music royalties to investors
- ⏰ **Time-based Pools**: Investment pools with configurable durations
- 🔄 **Periodic Claims**: Investors claim their share of royalties each period

## 🚀 Quick Start

### Deploy Contract
```bash
clarinet deploy
```

### Register as Artist
```clarity
(contract-call? .Fan-Powered-Music-Rights-Pool register-artist "Artist Name")
```

### Create Investment Pool
```clarity
(contract-call? .Fan-Powered-Music-Rights-Pool create-investment-pool artist-id u10000000 u1008 u25)
```
*Parameters: artist-id, target-amount (µSTX), duration-blocks, royalty-rate (%)*

### Invest in Artist
```clarity
(contract-call? .Fan-Powered-Music-Rights-Pool invest-in-pool pool-id u5000000)
```
*Minimum investment: 1 STX (1,000,000 µSTX)*

### Deposit Royalties (Artist)
```clarity
(contract-call? .Fan-Powered-Music-Rights-Pool deposit-royalties artist-id u2000000)
```

### Claim Royalty Share (Investor)
```clarity
(contract-call? .Fan-Powered-Music-Rights-Pool claim-royalty-share pool-id period)
```

### Withdraw Pool Funds (Artist)
```clarity
(contract-call? .Fan-Powered-Music-Rights-Pool withdraw-pool-funds pool-id)
```

## 📋 Contract Functions

### Public Functions
- `register-artist(name)` - Register as an artist
- `create-investment-pool(artist-id, target, duration, royalty-rate)` - Create funding pool
- `invest-in-pool(pool-id, amount)` - Invest STX in artist pool
- `deposit-royalties(artist-id, amount)` - Artist deposits earned royalties
- `claim-royalty-share(pool-id, period)` - Claim investor's royalty portion
- `withdraw-pool-funds(pool-id)` - Artist withdraws raised funds

### Read-Only Functions
- `get-artist(artist-id)` - Get artist details
- `get-pool(pool-id)` - Get investment pool info
- `get-investment(pool-id, investor)` - Get investment details
- `get-royalty-data(artist-id, period)` - Get royalty information
- `calculate-current-period()` - Get current royalty period
- `get-pool-time-remaining(pool-id)` - Get remaining investment time

## 💡 How It Works

1. **🎨 Artist Registration**: Musicians register with their name and wallet
2. **💎 Pool Creation**: Artists create investment pools with target amounts and royalty shares
3. **🤝 Fan Investment**: Listeners invest STX during the pool's active period
4. **💰 Fund Withdrawal**: Artists withdraw raised funds after pool expires
5. **🎵 Royalty Deposits**: Artists deposit earned royalties from music sales/streams
6. **📈 Claim Distribution**: Investors claim their proportional share of royalties

## ⚙️ Configuration

- **Minimum Investment**: 1 STX (1,000,000 µSTX)
- **Royalty Period**: 144 blocks (~24 hours)
- **Royalty Rate**: Set by artist (0-100%)

## 🔧 Development

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet)
- [Stacks CLI](https://github.com/blockstack/stacks-blockchain-api)

### Testing
```bash
clarinet test
```

### Local Development
```bash
clarinet console
```

## 📄 License

MIT License - See LICENSE file for details

## 🤝 Contributing

1. Fork the repository
2. Create your feature branch
3. Commit your changes
4. Push to the branch
5. Create a Pull Request

---

*Empowering the next generation of musicians through decentralized fan funding* 🎶
