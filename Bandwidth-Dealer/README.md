# Bandwidth Exchange Protocol

A decentralized peer-to-peer marketplace smart contract enabling direct bandwidth trading between providers and consumers on the Stacks blockchain.

## Overview

The Bandwidth Exchange Protocol creates a trustless marketplace where bandwidth providers can offer their unused network capacity and consumers can purchase bandwidth on-demand. The system implements automated pricing, reputation management, session tracking, and secure payments through smart contract escrow.

## Key Features

- **Direct Peer-to-Peer Trading**: Connect bandwidth providers directly with consumers
- **Automated Session Management**: Track bandwidth allocation and usage in real-time
- **Reputation System**: Built-in ratings and reputation scores for quality assurance
- **Secure Payments**: Escrow-based payment system with automatic settlement
- **Performance Analytics**: Track provider metrics and service quality over time
- **Platform Fee Structure**: Transparent 2.5% platform fee on transactions

## Core Components

### User Roles

**Providers**
- Register with bandwidth capacity, pricing, and location
- Receive payments for bandwidth served
- Build reputation through quality service delivery
- Withdraw earnings at any time

**Consumers**
- Register with initial deposit
- Purchase bandwidth from available providers
- Rate service quality after sessions
- Maintain account balance for purchases

### Session Lifecycle

1. **Registration**: Providers and consumers register on the platform
2. **Session Start**: Consumer initiates session with specific provider
3. **Bandwidth Allocation**: Provider's available bandwidth is reserved
4. **Usage Tracking**: Data consumption is monitored during session
5. **Session End**: Either party can terminate and trigger payment
6. **Rating**: Consumer rates the service quality
7. **Reputation Update**: Provider reputation is adjusted based on rating

## Smart Contract Functions

### Provider Functions

**register-provider**
```clarity
(register-provider bandwidth-capacity mb-price service-location)
```
Register as a bandwidth provider with initial configuration.

**update-provider-settings**
```clarity
(update-provider-settings new-price new-capacity new-availability)
```
Update pricing, capacity, or availability status.

**withdraw-earnings**
```clarity
(withdraw-earnings amount)
```
Withdraw accumulated earnings to wallet.

### Consumer Functions

**register-consumer**
```clarity
(register-consumer deposit)
```
Create consumer account with initial deposit.

**add-funds**
```clarity
(add-funds amount)
```
Add funds to consumer balance.

**start-session**
```clarity
(start-session provider-addr bandwidth-requested)
```
Initiate bandwidth session with specified provider.

**end-session**
```clarity
(end-session session-id data-consumed)
```
Terminate session and process payment.

**rate-session**
```clarity
(rate-session session-id rating)
```
Rate completed session quality (1-100 scale).

### Read-Only Functions

**get-provider**
```clarity
(get-provider addr)
```
Retrieve provider profile and statistics.

**get-consumer**
```clarity
(get-consumer addr)
```
Retrieve consumer account information.

**get-session**
```clarity
(get-session id)
```
Get detailed session information.

**get-marketplace-stats**
```clarity
(get-marketplace-stats)
```
View overall marketplace statistics.

**can-fulfill-request**
```clarity
(can-fulfill-request addr bandwidth-needed)
```
Check if provider can fulfill bandwidth request.

### Administrative Functions

**set-marketplace-status**
```clarity
(set-marketplace-status status)
```
Enable or disable marketplace operations (owner only).

**withdraw-platform-fees**
```clarity
(withdraw-platform-fees amount)
```
Withdraw accumulated platform fees (owner only).

## Economic Model

### Pricing Structure
- Providers set their own price per megabyte
- Consumers pay based on actual data consumed
- Platform fee: 2.5% (250 basis points) of transaction value

### Payment Flow
1. Consumer deposits funds into contract
2. Session cost calculated: data-consumed * price-per-mb
3. Platform fee deducted: 2.5% of total cost
4. Remaining amount transferred to provider
5. Provider can withdraw earnings at any time

## Reputation System

### Initial Reputation
- New providers start with reputation score of 75
- New consumers start with reputation score of 75

### Reputation Requirements
- Minimum reputation required: 50
- Maximum reputation score: 100

### Reputation Updates
- Consumers rate sessions on 1-100 scale after completion
- Provider reputation updated using weighted average: (current * 90% + new-rating * 10%)
- Reputation affects ability to participate in marketplace

## Validation Rules

### Provider Registration
- Bandwidth capacity must be greater than zero
- Price per MB must be greater than zero
- Location must be 1-50 printable ASCII characters
- Cannot register if already exists

### Session Requirements
- Provider must have sufficient available bandwidth
- Provider must be marked as available
- Provider reputation must meet minimum threshold (50)
- Consumer reputation must meet minimum threshold (50)
- Consumer can only have one active session at a time
- Consumer must have sufficient balance for potential charges

### Session Rating
- Rating must be between 1 and 100
- Session must be completed (not active)
- Only the consumer can rate their session
- Each session can only be rated once

## Error Codes

- `ERR-NOT-AUTHORIZED (100)`: Unauthorized operation
- `ERR-INVALID-AMOUNT (101)`: Invalid amount specified
- `ERR-INSUFFICIENT-FUNDS (102)`: Insufficient balance
- `ERR-PROVIDER-NOT-FOUND (103)`: Provider does not exist
- `ERR-CONSUMER-NOT-FOUND (104)`: Consumer does not exist
- `ERR-SESSION-NOT-FOUND (105)`: Session does not exist
- `ERR-SESSION-ALREADY-ACTIVE (106)`: User has active session
- `ERR-SESSION-NOT-ACTIVE (107)`: Session is not active
- `ERR-INVALID-RATING (108)`: Invalid rating value
- `ERR-PROVIDER-EXISTS (109)`: Provider already registered
- `ERR-INVALID-BANDWIDTH (110)`: Invalid bandwidth amount
- `ERR-PAYMENT-FAILED (111)`: Payment processing failed
- `ERR-REPUTATION-TOO-LOW (112)`: Reputation below minimum
- `ERR-INVALID-LOCATION (113)`: Invalid location string
- `ERR-INVALID-SESSION-ID (114)`: Invalid session identifier

## Security Considerations

### Access Control
- Provider functions restricted to registered providers
- Consumer functions restricted to registered consumers
- Administrative functions restricted to contract owner
- Session termination allowed by either provider or consumer

### Fund Safety
- All consumer funds held in contract escrow
- Provider earnings accumulated in contract until withdrawal
- Platform fees tracked separately
- Only owner can withdraw platform fees

### State Management
- Active sessions tracked to prevent concurrent sessions
- Bandwidth availability updated atomically
- Session state prevents double-payment
- Reputation bounds enforced

## Performance Metrics

The contract tracks provider performance across time periods:
- Total data delivered
- Average quality ratings
- Number of sessions completed
- Uptime statistics

Metrics aggregated by 1000-block periods for historical analysis.

## Deployment Configuration

### Constants
- Platform fee rate: 2.5% (250/10000)
- Initial reputation: 75
- Minimum reputation: 50
- Maximum reputation: 100
- Maximum session ID: 1,000,000,000
- Location length: 1-50 characters

### Initial State
- Marketplace active: true
- Provider count: 0
- Consumer count: 0
- Completed sessions: 0
- Platform revenue: 0

## Usage Examples

### Becoming a Provider
1. Call `register-provider` with capacity, price, and location
2. Set availability with `update-provider-settings`
3. Wait for consumer session requests

### Purchasing Bandwidth
1. Call `register-consumer` with initial deposit
2. Browse available providers
3. Call `start-session` with chosen provider
4. Use bandwidth during session
5. Call `end-session` with actual data consumed
6. Rate the session with `rate-session`

### Managing Provider Operations
1. Monitor active sessions
2. Track earnings with `get-provider`
3. Adjust pricing based on demand
4. Withdraw earnings periodically
5. Update capacity as infrastructure changes