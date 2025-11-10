# 🎫 P2P Event Ticket Swapping

A decentralized peer-to-peer ticket marketplace built on Stacks blockchain with built-in anti-scalping protection! 🚫🤖

## 🌟 Features

- **🎪 Event Creation**: Organizers can create events with customizable ticket limits and pricing
- **🎟️ Ticket Purchasing**: Buy tickets directly from event creators at base price
- **🔄 P2P Resale**: Safely resell tickets to other users through smart contracts
- **🛡️ Anti-Scalping**: Built-in transfer limits and maximum resale price protection
- **⏰ Time-Based Control**: Events have start/end blocks for time-limited sales
- **💰 Secure Payments**: All transactions handled through STX transfers

## 🚀 Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for testing

### Installation
```bash
git clone https://github.com/ramatujoel028/P2P-Event-Ticket-Swapping.git
cd P2P-Event-Ticket-Swapping
clarinet check
```

## 📋 Usage Guide

### 🎭 For Event Organizers

#### Create an Event
```clarity
(contract-call? .P2P-Event-Ticket-Swapping create-event
  "Concert 2025"        ;; Event name (max 50 chars)
  u100                  ;; Total tickets available
  u50                   ;; Base price in microSTX
  u75                   ;; Max resale price in microSTX
  u1000                 ;; Start block height
  u2000                 ;; End block height
)
```

#### Set Transfer Limits (Optional)
```clarity
(contract-call? .P2P-Event-Ticket-Swapping set-transfer-limit
  u1                    ;; Event ID
  u2                    ;; Max transfers per user
)
```

#### End Event Early
```clarity
(contract-call? .P2P-Event-Ticket-Swapping end-event u1)
```

### 🎫 For Ticket Buyers

#### Buy Original Ticket
```clarity
(contract-call? .P2P-Event-Ticket-Swapping buy-ticket u1)
```

#### List Ticket for Resale
```clarity
(contract-call? .P2P-Event-Ticket-Swapping list-ticket-for-sale
  u1                    ;; Ticket ID
  u60                   ;; Resale price (must be ≤ max resale price)
)
```

#### Buy Resale Ticket
```clarity
(contract-call? .P2P-Event-Ticket-Swapping buy-resale-ticket u1)
```

## 🔍 Query Functions

### Get Event Information
```clarity
(contract-call? .P2P-Event-Ticket-Swapping get-event u1)
```

### Get Ticket Details
```clarity
(contract-call? .P2P-Event-Ticket-Swapping get-ticket u1)
```

### Check User Transfer Count
```clarity
(contract-call? .P2P-Event-Ticket-Swapping get-user-transfer-count 'ST1HTBVD3JG9C05J7HBJTHGR0GGW7KXW28M5JS8QE u1)
```

### Check if Event is Active
```clarity
(contract-call? .P2P-Event-Ticket-Swapping is-event-active u1)
```

## 🛡️ Anti-Scalping Features

- **🚫 Transfer Limits**: Users can only buy a limited number of resale tickets per event (default: 3)
- **💸 Price Caps**: Resale prices cannot exceed the maximum set by event creators  
- **⏱️ Time Restrictions**: Tickets can only be sold during active event periods
- **👤 Owner Restrictions**: Ticket owners cannot buy their own tickets

## 🏗️ Contract Architecture

### Data Structures

- **Events**: Store event metadata, pricing, and timing information
- **Tickets**: Track individual ticket ownership and transfer history
- **User Transfers**: Monitor per-user transfer counts for anti-scalping
- **Transfer Limits**: Configurable limits per event

### Key Functions

- `create-event`: Initialize new ticketed events
- `buy-ticket`: Purchase tickets at base price
- `list-ticket-for-sale`: Put tickets up for resale
- `buy-resale-ticket`: Purchase from other users
- `set-transfer-limit`: Configure anti-scalping limits

## 🧪 Testing

```bash
clarinet test
```

## 📄 Error Codes

- `u100`: Not authorized
- `u101`: Invalid event
- `u102`: Invalid ticket
- `u103`: Not ticket owner
- `u104`: Event not active
- `u105`: Price too high
- `u106`: Transfer limit exceeded
- `u107`: Insufficient payment
- `u108`: Event ended
- `u109`: Invalid price

## 🤝 Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

## 📜 License

This project is open source and available under the MIT License.

---

*Built with ❤️ on Stacks blockchain* 🚀
