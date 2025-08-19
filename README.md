# Susurrus

**Smart Contract for Poker Betting and Financial Operations**

Susurrus is a Clarity smart contract that manages all betting, pot distribution, and financial operations for poker games on the Stacks blockchain. Named after the soft whispering sound of cards, it handles the financial mechanics that make poker games possible.

## Overview

Susurrus provides a complete betting infrastructure for poker games, featuring secure STX transactions, automated pot management, and comprehensive player financial controls. The contract ensures fair play through turn validation, balance verification, and transparent pot distribution.

## Core Features

**Complete Betting System**
- All poker actions: fold, check, call, bet, raise, all-in
- Turn-based action validation
- Automatic bet sizing and stack management
- Side pot support for complex scenarios

**Financial Management**
- Secure STX deposits and withdrawals
- Real-time balance tracking
- Automated blind posting
- Precise pot calculation and distribution

**Game Administration**
- Multi-table support with independent games
- Configurable buy-ins and blind structures
- Player registration and seat management
- Game lifecycle from creation to completion

**Security Controls**
- Authorization-based dealer permissions
- Turn enforcement preventing out-of-order actions
- Balance validation for all transactions
- Atomic operations ensuring data consistency

## Contract Functions

### Player Financial Operations

**Balance Management**
```clarity
(deposit amount)                    ; Add STX to playing balance
(withdraw amount)                   ; Remove STX from balance
(get-player-balance player)         ; Check player's current balance
```

**Game Participation**
```clarity
(join-game game-id)                 ; Join game with buy-in payment
```

### Player Actions

**Betting Actions**
```clarity
(player-fold game-id)               ; Fold current hand
(player-check game-id)              ; Check (no additional bet)
(player-call game-id)               ; Match current bet
(player-bet game-id amount)         ; Place opening bet
(player-raise game-id amount)       ; Increase current bet
(player-all-in game-id)             ; Bet entire remaining stack
```

### Game Management

**Game Setup**
```clarity
(create-game dealer-contract buy-in small-blind big-blind max-players)
(start-game game-id)                ; Begin game and post blinds
```

**Game Control**
```clarity
(advance-player game-id next-player-index)     ; Move to next player
(new-betting-round game-id starting-player)    ; Start new betting round
(reset-player-betting game-id player-index)    ; Reset player bet state
(complete-game game-id winner-index winnings)  ; End game and pay winner
```

### Information Retrieval

**Game Information**
```clarity
(get-game-info game-id)             ; Complete game state
(get-pot-size game-id)              ; Current pot amount
(get-current-bet game-id)           ; Current bet to match
(get-current-player game-id)        ; Player whose turn it is
(get-betting-round game-id)         ; Current betting round number
```

**Player Information**
```clarity
(get-player-data game-id player-index)    ; Player's complete game data
(get-player-stack game-id player-index)   ; Player's remaining chips
(is-player-active game-id player-index)   ; Whether player is still in hand
(is-player-all-in game-id player-index)   ; Whether player is all-in
```

## Usage Examples

### Setting Up a Game

```clarity
;; Create a 6-player game with 1 STX buy-in and 0.005/0.01 STX blinds
(contract-call? .susurrus create-game 
  .dealerbot-contract 
  u1000000    ; 1 STX buy-in
  u5000       ; 0.005 STX small blind
  u10000      ; 0.01 STX big blind
  u6)         ; 6 maximum players
```

### Player Participation

```clarity
;; Player deposits funds and joins game
(contract-call? .susurrus deposit u1000000)  ; Deposit 1 STX
(contract-call? .susurrus join-game u1)       ; Join game #1
```

### Betting Actions

```clarity
;; Example betting sequence
(contract-call? .susurrus player-call u1)         ; Call current bet
(contract-call? .susurrus player-raise u1 u20000) ; Raise to 0.02 STX
(contract-call? .susurrus player-fold u1)         ; Fold hand
(contract-call? .susurrus player-all-in u1)       ; Bet everything
```

### Game Management

```clarity
;; Dealer controls game progression
(contract-call? .susurrus start-game u1)              ; Start with blinds
(contract-call? .susurrus advance-player u1 u2)       ; Move to player 2
(contract-call? .susurrus new-betting-round u1 u0)    ; New round, start at dealer
(contract-call? .susurrus complete-game u1 u3 u45000) ; Player 3 wins 0.045 STX
```

## Game Configuration

**Player Limits**
- Minimum players per game: 2
- Maximum players per game: 9
- Seats assigned in join order

**Buy-in Limits**
- Minimum buy-in: 1,000,000 microSTX (1 STX)
- Maximum buy-in: 100,000,000 microSTX (100 STX)
- All players must meet buy-in requirement

**Blind Structure**
- Configurable small and big blind amounts
- Small blind must equal half of big blind
- Minimum big blind: 10,000 microSTX (0.01 STX)
- Blinds posted automatically at game start

**Financial Units**
- All amounts in microSTX (1 STX = 1,000,000 microSTX)
- Supports precision to 6 decimal places
- Automatic overflow protection

## Betting Mechanics

**Action Validation**
- Players can only act during their turn
- Bet amounts validated against player stacks
- Minimum bet sizes enforced
- Turn order strictly maintained

**Bet Processing**
- Automatic calculation of actual bet amounts
- All-in detection when stack insufficient
- Current bet tracking per player
- Total investment tracking for pot distribution

**Pot Management**
- Real-time pot size calculation
- Side pot support for all-in scenarios
- Accurate accounting of all contributions
- Automatic distribution to winners

## Security Model

**Authorization System**
```clarity
(authorize-dealer dealer)           ; Grant dealer permissions
(revoke-dealer dealer)              ; Remove dealer permissions  
(is-dealer-authorized dealer)       ; Check dealer status
```

**Transaction Security**
- All STX transfers validated before execution
- Balance checks prevent over-spending
- Atomic operations ensure consistency
- Turn validation prevents cheating

**Access Controls**
- Only contract owner can authorize dealers
- Only authorized dealers can manage games
- Players control their own actions
- Read-only functions publicly accessible

## Integration with DealerBot

Susurrus is designed to work seamlessly with the DealerBot contract:

**Shared Game States**
- Both contracts use identical state constants
- Game IDs synchronized between systems
- Player indices consistent across contracts

**Coordinated Operations**
- DealerBot handles card dealing and game flow
- Susurrus manages betting and financial operations
- Cross-contract authorization enables cooperation
- State transitions coordinated between contracts

**Integration Setup**
```clarity
;; Authorize contracts to work together
(contract-call? .susurrus authorize-dealer .dealerbot)
(contract-call? .dealerbot authorize-caller .susurrus)
```

## Data Structures

**Game Data**
- Dealer contract reference
- Buy-in and blind amounts
- Player count and position tracking
- Pot size and current bet
- Betting round and turn management
- Game timing and status

**Player Data**
- Player address and position
- Current stack and bet amounts
- Total investment and activity status
- All-in status and last action
- Turn completion tracking

## Advanced Features

**All-In Handling**
- Automatic all-in detection
- Side pot calculation support
- Partial bet processing
- Stack preservation for future hands

**Multi-Game Support**
- Independent game instances
- Separate pot and player tracking
- Concurrent game management
- Scalable architecture

**Financial Transparency**
- All transactions recorded on-chain
- Real-time balance verification
- Pot calculation audit trail
- Transparent winner payouts

## Contract Architecture

**Modular Design**
- Separate functions for each player action
- Independent game management operations
- Clean separation of financial and gaming logic
- Extensible for additional game types

**State Management**
- Comprehensive game state tracking
- Player state synchronization
- Turn and round progression
- Consistent data updates

**Error Handling**
- Specific error codes for different scenarios
- Graceful failure modes
- Input validation throughout
- Secure default behaviors

## Technical Specifications

**Blockchain**: Stacks
**Language**: Clarity
**Token**: STX (native Stacks token)
**Architecture**: Single-contract with multi-game support
