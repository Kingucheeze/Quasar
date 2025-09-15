# Quasar - On-chain Texas Hold'em Poker

A complete implementation of Texas Hold'em poker built as a smart contract on the Stacks blockchain using Clarity. Quasar enables fully decentralized poker games with fair card shuffling, comprehensive betting mechanics, and secure fund management.

## Overview

Quasar brings the excitement of Texas Hold'em poker to the blockchain, offering players a trustless gaming experience where game logic is enforced by smart contracts. Each game supports 2-6 players and includes all standard poker features including blinds, betting rounds, community cards, and automatic pot distribution.

## Key Features

### Core Gameplay
- **Complete Texas Hold'em Implementation**: Full game logic with all betting rounds (Preflop, Flop, Turn, River)
- **Multi-Player Support**: Games support 2-6 players simultaneously
- **Standard Poker Actions**: Fold, Check, Call, Bet, and Raise functionality
- **Automatic Game Progression**: Seamless transitions between game states
- **Community Cards**: Proper dealing of flop, turn, and river cards

### Fair Gaming
- **Deterministic Randomness**: Card shuffling using cryptographic principles
- **Unpredictable Card Distribution**: Combines game data, player information, and blockchain state
- **Transparent Game Logic**: All actions and outcomes verifiable on-chain
- **Anti-Cheating Protection**: No possibility of card manipulation or insider knowledge

### Financial Features
- **Secure Fund Management**: All STX transfers handled by smart contract
- **Customizable Buy-ins**: Game creators set minimum and maximum buy-in amounts
- **Flexible Blind Structure**: Configurable small and big blind amounts
- **House Fee Collection**: Configurable percentage fee (0-10%) for game hosting
- **Automatic Payouts**: Winners receive funds directly to their wallets

### Security & Administration
- **Access Control**: Only authorized players can perform game actions
- **Turn-Based Validation**: Strict enforcement of player turn order
- **Emergency Pause**: Contract owner can pause operations if needed
- **Comprehensive Error Handling**: Robust validation and error reporting

## Game Flow

### 1. Game Creation
Players create new games by specifying:
- Small blind amount (STX)
- Big blind amount (STX)
- Minimum buy-in (STX)
- Maximum buy-in (STX)

### 2. Joining Games
- Players join games with STX buy-ins within the specified range
- Funds are transferred to the contract upon joining
- Games require minimum 2 players to start

### 3. Game Progression
1. **Pre-game**: Deal hole cards and post blinds automatically
2. **Preflop**: First betting round after hole cards
3. **Flop**: Three community cards dealt, second betting round
4. **Turn**: Fourth community card dealt, third betting round  
5. **River**: Fifth community card dealt, final betting round
6. **Showdown**: Winner determination and pot distribution

### 4. Betting Mechanics
- **Turn-based Actions**: Players act in sequence based on dealer position
- **Bet Validation**: All bets checked against available chips
- **All-in Protection**: Players can't bet more than their chip stack
- **Pot Tracking**: Automatic pot calculation and side pot handling

## Smart Contract Functions

### Public Functions

#### Game Management
```clarity
(create-game small-blind big-blind min-buy-in max-buy-in)
(join-game game-id buy-in-amount)
(start-game game-id)
```

#### Player Actions
```clarity
(player-action game-id action bet-amount)
```
Actions:
- `u0` - Fold
- `u1` - Check  
- `u2` - Call
- `u3` - Bet/Raise

#### Administration
```clarity
(set-house-fee new-fee-percentage)
(toggle-contract-pause)
```

### Read-Only Functions
```clarity
(get-game game-id)
(get-player game-id player-principal)
(get-games-count)
(get-house-fee)
```

## Card System

### Card Representation
Cards are represented as integers 1-52:
- **1-13**: Clubs (Ace through King)
- **14-26**: Diamonds (Ace through King)
- **27-39**: Hearts (Ace through King)
- **40-52**: Spades (Ace through King)

### Randomness Generation
The contract uses a sophisticated randomness system combining:
- Game ID for uniqueness
- Card position for sequence variation
- Player principal hash for unpredictability
- Mathematical distribution for fairness

## Usage Examples

### Creating and Joining a Game
```clarity
;; Create a game with 10 STX small blind, 20 STX big blind
;; Minimum buy-in: 200 STX, Maximum buy-in: 1000 STX
(contract-call? .quasar create-game u10 u20 u200 u1000)

;; Join game #1 with 500 STX buy-in
(contract-call? .quasar join-game u1 u500)

;; Start the game (called by game creator)
(contract-call? .quasar start-game u1)
```

### Making Poker Actions
```clarity
;; Fold your hand
(contract-call? .quasar player-action u1 u0 u0)

;; Check (no additional bet)
(contract-call? .quasar player-action u1 u1 u0)

;; Call the current bet
(contract-call? .quasar player-action u1 u2 u0)

;; Bet 50 STX
(contract-call? .quasar player-action u1 u3 u50)

;; Raise by 100 STX
(contract-call? .quasar player-action u1 u4 u100)
```

### Checking Game Status
```clarity
;; Get complete game information
(contract-call? .quasar get-game u1)

;; Check your player status
(contract-call? .quasar get-player u1 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)

;; View total number of games created
(contract-call? .quasar get-games-count)
```

## Economic Model

### House Fee Structure
- Default house fee: 2% of each pot
- Adjustable by contract owner (0-10% maximum)
- Collected automatically during pot distribution
- Separate from player buy-ins and winnings

### Pot Distribution
1. Winner receives total pot minus house fee
2. House fee transferred to contract owner
3. All transfers executed atomically
4. Failed transfers revert entire transaction

## Security Features

### Fund Protection
- All STX held securely in contract
- No possibility of fund loss or theft
- Atomic transactions ensure consistency
- Emergency pause capability for crisis situations

### Game Integrity
- Deterministic but unpredictable card shuffling
- No possibility of card manipulation
- Turn enforcement prevents out-of-order actions
- Comprehensive input validation on all functions

### Access Controls
- Game creators control game start
- Only active players can make actions
- Contract owner has administrative privileges
- Clear separation of player and admin functions

## Technical Architecture

### Data Structures
- **Games Map**: Stores complete game state information
- **Players Map**: Individual player data per game
- **Efficient Storage**: Optimized for gas costs and query performance

### State Management
- Clear game state progression
- Atomic state transitions
- Consistent data across all game phases
- Automatic cleanup of finished games

### Error Handling
- Comprehensive error codes for all failure cases
- Graceful handling of edge conditions
- Clear error messages for debugging
- Fail-safe defaults for unexpected situations

## Deployment

The contract is designed for deployment on the Stacks mainnet or testnet. Deploy using standard Stacks deployment tools with the contract file `Quasar.clar`.
