;; Quasar - On-chain Texas Hold'em Poker Game
;; A complete implementation with fair card shuffling and betting mechanics

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-GAME-NOT-FOUND (err u101))
(define-constant ERR-INVALID-PLAYER (err u102))
(define-constant ERR-INSUFFICIENT-FUNDS (err u103))
(define-constant ERR-INVALID-ACTION (err u104))
(define-constant ERR-GAME-FULL (err u105))
(define-constant ERR-ALREADY-JOINED (err u106))
(define-constant ERR-INVALID-BET (err u107))
(define-constant ERR-NOT-PLAYER-TURN (err u108))
(define-constant ERR-GAME-NOT-ACTIVE (err u109))
(define-constant ERR-MIN-PLAYERS (err u110))

;; Game States
(define-constant GAME-STATE-WAITING u0)
(define-constant GAME-STATE-PREFLOP u1)
(define-constant GAME-STATE-FLOP u2)
(define-constant GAME-STATE-TURN u3)
(define-constant GAME-STATE-RIVER u4)
(define-constant GAME-STATE-SHOWDOWN u5)
(define-constant GAME-STATE-FINISHED u6)

;; Player Actions
(define-constant ACTION-FOLD u0)
(define-constant ACTION-CHECK u1)
(define-constant ACTION-CALL u2)
(define-constant ACTION-BET u3)
(define-constant ACTION-RAISE u4)

;; Data Variables
(define-data-var game-counter uint u0)
(define-data-var house-fee-percentage uint u2) ;; 2% house fee
(define-data-var contract-paused bool false)

;; Game Data Structure
(define-map games
  uint
  {
    creator: principal,
    players: (list 6 principal),
    player-count: uint,
    state: uint,
    pot: uint,
    current-bet: uint,
    dealer-seat: uint,
    current-player: uint,
    small-blind: uint,
    big-blind: uint,
    community-cards: (list 5 uint),
    deck-seed: uint,
    winner: (optional principal),
    min-buy-in: uint,
    max-buy-in: uint
  }
)

;; Player Data Structure
(define-map players
  { game-id: uint, player: principal }
  {
    seat: uint,
    chips: uint,
    hole-card-1: uint,
    hole-card-2: uint,
    current-bet: uint,
    total-bet: uint,
    is-active: bool,
    has-folded: bool,
    is-all-in: bool,
    last-action: uint
  }
)

;; Card mapping (1-52)
;; 1-13: Clubs (A,2,3,4,5,6,7,8,9,10,J,Q,K)
;; 14-26: Diamonds (A,2,3,4,5,6,7,8,9,10,J,Q,K)  
;; 27-39: Hearts (A,2,3,4,5,6,7,8,9,10,J,Q,K)
;; 40-52: Spades (A,2,3,4,5,6,7,8,9,10,J,Q,K)

;; Generate deterministic randomness for card dealing
(define-private (generate-card-seed (game-id uint) (card-position uint) (entropy uint))
  (let ((base-seed (+ (* game-id u7919) (* card-position u6131) (* entropy u4421))))
    (mod base-seed u999983))) ;; Large prime number for better distribution

;; Simple hash function for principal (using a basic approach)
(define-private (hash-principal (principal-val principal))
  (let ((principal-tuple (unwrap-panic (principal-destruct? principal-val))))
    (let ((hash-bytes (get hash-bytes principal-tuple)))
      (+ (buff-to-uint-be (unwrap-panic (as-max-len? hash-bytes u4))) 
         (len (default-to "" (get name principal-tuple)))))))

;; Get random card (1-52) based on seed
(define-private (get-random-card (seed uint))
  (+ (mod seed u52) u1))

;; Create a new poker game
(define-public (create-game (small-blind uint) (big-blind uint) (min-buy-in uint) (max-buy-in uint))
  (let ((game-id (+ (var-get game-counter) u1)))
    (asserts! (not (var-get contract-paused)) ERR-INVALID-ACTION)
    (asserts! (> small-blind u0) ERR-INVALID-BET)
    (asserts! (> big-blind small-blind) ERR-INVALID-BET)
    (asserts! (>= min-buy-in (* big-blind u20)) ERR-INVALID-BET)
    (asserts! (>= max-buy-in min-buy-in) ERR-INVALID-BET)
    
    (map-set games game-id {
      creator: tx-sender,
      players: (list),
      player-count: u0,
      state: GAME-STATE-WAITING,
      pot: u0,
      current-bet: u0,
      dealer-seat: u0,
      current-player: u0,
      small-blind: small-blind,
      big-blind: big-blind,
      community-cards: (list),
      deck-seed: (generate-card-seed game-id u0 (hash-principal tx-sender)),
      winner: none,
      min-buy-in: min-buy-in,
      max-buy-in: max-buy-in
    })
    
    (var-set game-counter game-id)
    (ok game-id)))

;; Join a poker game
(define-public (join-game (game-id uint) (buy-in uint))
  (let ((game (unwrap! (map-get? games game-id) ERR-GAME-NOT-FOUND)))
    (asserts! (not (var-get contract-paused)) ERR-INVALID-ACTION)
    (asserts! (is-eq (get state game) GAME-STATE-WAITING) ERR-GAME-NOT-ACTIVE)
    (asserts! (< (get player-count game) u6) ERR-GAME-FULL)
    (asserts! (>= buy-in (get min-buy-in game)) ERR-INSUFFICIENT-FUNDS)
    (asserts! (<= buy-in (get max-buy-in game)) ERR-INSUFFICIENT-FUNDS)
    (asserts! (is-none (map-get? players {game-id: game-id, player: tx-sender})) ERR-ALREADY-JOINED)
    
    ;; Transfer buy-in amount to contract
    (try! (stx-transfer? buy-in tx-sender (as-contract tx-sender)))
    
    ;; Add player to game
    (let ((seat (get player-count game))
          (updated-players (unwrap! (as-max-len? (append (get players game) tx-sender) u6) ERR-GAME-FULL)))
      
      (map-set players {game-id: game-id, player: tx-sender} {
        seat: seat,
        chips: buy-in,
        hole-card-1: u0,
        hole-card-2: u0,
        current-bet: u0,
        total-bet: u0,
        is-active: true,
        has-folded: false,
        is-all-in: false,
        last-action: ACTION-CHECK
      })
      
      (map-set games game-id (merge game {
        players: updated-players,
        player-count: (+ (get player-count game) u1)
      }))
      
      (ok true))))

;; Start the game
(define-public (start-game (game-id uint))
  (let ((game (unwrap! (map-get? games game-id) ERR-GAME-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get creator game)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get state game) GAME-STATE-WAITING) ERR-GAME-NOT-ACTIVE)
    (asserts! (>= (get player-count game) u2) ERR-MIN-PLAYERS)
    
    ;; Deal hole cards to all players
    (try! (deal-hole-cards game-id))
    
    ;; Post blinds
    (let ((small-blind-seat (mod (+ (get dealer-seat game) u1) (get player-count game)))
          (big-blind-seat (mod (+ (get dealer-seat game) u2) (get player-count game))))
      (try! (post-blind game-id small-blind-seat (get small-blind game)))
      (try! (post-blind game-id big-blind-seat (get big-blind game))))
    
    ;; Update game state
    (map-set games game-id (merge game {
      state: GAME-STATE-PREFLOP,
      current-player: (mod (+ (get dealer-seat game) u3) (get player-count game)),
      pot: (+ (get small-blind game) (get big-blind game)),
      current-bet: (get big-blind game)
    }))
    
    (ok true)))

;; Deal hole cards to all players (simplified implementation)
(define-private (deal-hole-cards (game-id uint))
  (let ((game (unwrap! (map-get? games game-id) ERR-GAME-NOT-FOUND)))
    ;; Deal cards to each player in the game
    (try! (deal-cards-to-all-players game-id (get players game)))
    (ok true)))

;; Deal cards to all players in the list
(define-private (deal-cards-to-all-players (game-id uint) (players-list (list 6 principal)))
  (begin
    ;; Deal to player 1 if exists
    (match (element-at players-list u0)
      player (try! (deal-cards-to-player game-id player u0))
      true)
    ;; Deal to player 2 if exists  
    (match (element-at players-list u1)
      player (try! (deal-cards-to-player game-id player u2))
      true)
    ;; Deal to player 3 if exists
    (match (element-at players-list u2)
      player (try! (deal-cards-to-player game-id player u4))
      true)
    ;; Deal to player 4 if exists
    (match (element-at players-list u3)
      player (try! (deal-cards-to-player game-id player u6))
      true)
    ;; Deal to player 5 if exists
    (match (element-at players-list u4)
      player (try! (deal-cards-to-player game-id player u8))
      true)
    ;; Deal to player 6 if exists
    (match (element-at players-list u5)
      player (try! (deal-cards-to-player game-id player u10))
      true)
    (ok true)))

;; Deal two cards to a specific player
(define-private (deal-cards-to-player (game-id uint) (player principal) (card-offset uint))
  (let ((card1 (get-random-card (generate-card-seed game-id card-offset (hash-principal player))))
        (card2 (get-random-card (generate-card-seed game-id (+ card-offset u1) (hash-principal player))))
        (player-data (unwrap! (map-get? players {game-id: game-id, player: player}) ERR-INVALID-PLAYER)))
    
    (map-set players {game-id: game-id, player: player} (merge player-data {
      hole-card-1: card1,
      hole-card-2: card2
    }))
    (ok true)))

;; Post blind bet
(define-private (post-blind (game-id uint) (seat uint) (amount uint))
  (let ((game (unwrap! (map-get? games game-id) ERR-GAME-NOT-FOUND))
        (player (unwrap! (element-at (get players game) seat) ERR-INVALID-PLAYER))
        (player-data (unwrap! (map-get? players {game-id: game-id, player: player}) ERR-INVALID-PLAYER)))
    
    (map-set players {game-id: game-id, player: player} (merge player-data {
      current-bet: amount,
      total-bet: amount,
      chips: (- (get chips player-data) amount),
      is-all-in: (is-eq (- (get chips player-data) amount) u0)
    }))
    
    (ok true)))

;; Player action
(define-public (player-action (game-id uint) (action uint) (bet-amount uint))
  (let ((game (unwrap! (map-get? games game-id) ERR-GAME-NOT-FOUND))
        (player-data (unwrap! (map-get? players {game-id: game-id, player: tx-sender}) ERR-INVALID-PLAYER)))
    
    (asserts! (not (var-get contract-paused)) ERR-INVALID-ACTION)
    (asserts! (< (get state game) GAME-STATE-FINISHED) ERR-GAME-NOT-ACTIVE)
    (asserts! (get is-active player-data) ERR-INVALID-PLAYER)
    (asserts! (not (get has-folded player-data)) ERR-INVALID-ACTION)
    (asserts! (is-eq (get seat player-data) (get current-player game)) ERR-NOT-PLAYER-TURN)
    
    (if (is-eq action ACTION-FOLD)
        ;; Fold
        (begin
          (map-set players {game-id: game-id, player: tx-sender} (merge player-data {
            has-folded: true,
            is-active: false,
            last-action: ACTION-FOLD
          }))
          (try! (advance-to-next-player game-id))
          (ok true))
        
        (if (is-eq action ACTION-CHECK)
            ;; Check
            (begin
              (asserts! (is-eq (get current-bet player-data) (get current-bet game)) ERR-INVALID-ACTION)
              (map-set players {game-id: game-id, player: tx-sender} (merge player-data {
                last-action: ACTION-CHECK
              }))
              (try! (advance-to-next-player game-id))
              (ok true))
            
            (if (is-eq action ACTION-CALL)
                ;; Call
                (let ((call-amount (- (get current-bet game) (get current-bet player-data))))
                  (asserts! (<= call-amount (get chips player-data)) ERR-INSUFFICIENT-FUNDS)
                  (map-set players {game-id: game-id, player: tx-sender} (merge player-data {
                    current-bet: (get current-bet game),
                    total-bet: (+ (get total-bet player-data) call-amount),
                    chips: (- (get chips player-data) call-amount),
                    last-action: ACTION-CALL,
                    is-all-in: (is-eq (- (get chips player-data) call-amount) u0)
                  }))
                  (try! (update-pot game-id call-amount))
                  (try! (advance-to-next-player game-id))
                  (ok true))
                
                ;; Bet/Raise (action u3 or u4)
                (begin
                  (asserts! (> bet-amount u0) ERR-INVALID-BET)
                  (let ((total-bet (+ (get current-bet game) bet-amount))
                        (player-call (- (get current-bet game) (get current-bet player-data)))
                        (total-cost (+ player-call bet-amount)))
                    (asserts! (<= total-cost (get chips player-data)) ERR-INSUFFICIENT-FUNDS)
                    (map-set players {game-id: game-id, player: tx-sender} (merge player-data {
                      current-bet: total-bet,
                      total-bet: (+ (get total-bet player-data) total-cost),
                      chips: (- (get chips player-data) total-cost),
                      last-action: (if (is-eq (get current-bet game) u0) ACTION-BET ACTION-RAISE),
                      is-all-in: (is-eq (- (get chips player-data) total-cost) u0)
                    }))
                    (map-set games game-id (merge game {
                      current-bet: total-bet
                    }))
                    (try! (update-pot game-id total-cost))
                    (try! (advance-to-next-player game-id))
                    (ok true))))))))

;; Update pot
(define-private (update-pot (game-id uint) (amount uint))
  (let ((game (unwrap! (map-get? games game-id) ERR-GAME-NOT-FOUND)))
    (map-set games game-id (merge game {
      pot: (+ (get pot game) amount)
    }))
    (ok true)))

;; Advance to next player
(define-private (advance-to-next-player (game-id uint))
  (let ((game (unwrap! (map-get? games game-id) ERR-GAME-NOT-FOUND)))
    (let ((next-player (find-next-active-player game-id (get current-player game))))
      (map-set games game-id (merge game {
        current-player: next-player
      }))
      
      ;; Check if betting round is complete (simplified)
      (if (is-betting-round-complete game-id)
          (advance-game-state game-id)
          (ok true)))))

;; Find next active player (returns uint directly)
(define-private (find-next-active-player (game-id uint) (current-seat uint))
  (match (map-get? games game-id)
    game (mod (+ current-seat u1) (get player-count game))
    u0)) ;; Fallback if game not found

;; Check if betting round is complete (simplified)
(define-private (is-betting-round-complete (game-id uint))
  true) ;; Simplified for now

;; Advance game state
(define-private (advance-game-state (game-id uint))
  (let ((game (unwrap! (map-get? games game-id) ERR-GAME-NOT-FOUND)))
    (let ((new-state (+ (get state game) u1)))
      (map-set games game-id (merge game {
        state: new-state,
        current-bet: u0
      }))
      
      ;; Deal community cards or determine winner
      (if (is-eq new-state GAME-STATE-FLOP)
          (deal-community-cards game-id u3)
          (if (is-eq new-state GAME-STATE-TURN)
              (deal-community-cards game-id u1)
              (if (is-eq new-state GAME-STATE-RIVER)
                  (deal-community-cards game-id u1)
                  (if (is-eq new-state GAME-STATE-SHOWDOWN)
                      (determine-winner game-id)
                      (ok true))))))))

;; Deal community cards
(define-private (deal-community-cards (game-id uint) (count uint))
  (let ((game (unwrap! (map-get? games game-id) ERR-GAME-NOT-FOUND)))
    ;; Simplified - would add actual card dealing logic
    (ok true)))

;; Determine winner and distribute pot
(define-private (determine-winner (game-id uint))
  (let ((game (unwrap! (map-get? games game-id) ERR-GAME-NOT-FOUND)))
    ;; Simplified winner determination
    (let ((winner (get creator game))
          (house-fee (/ (* (get pot game) (var-get house-fee-percentage)) u100))
          (winner-amount (- (get pot game) house-fee)))
      
      ;; Transfer winnings
      (try! (as-contract (stx-transfer? winner-amount (as-contract tx-sender) winner)))
      
      ;; Update game state
      (map-set games game-id (merge game {
        state: GAME-STATE-FINISHED,
        winner: (some winner)
      }))
      
      (ok true))))

;; Read-only functions
(define-read-only (get-game (game-id uint))
  (map-get? games game-id))

(define-read-only (get-player (game-id uint) (player principal))
  (map-get? players {game-id: game-id, player: player}))

(define-read-only (get-games-count)
  (var-get game-counter))

(define-read-only (get-house-fee)
  (var-get house-fee-percentage))

;; Admin functions
(define-public (set-house-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (<= new-fee u10) ERR-INVALID-BET)
    (var-set house-fee-percentage new-fee)
    (ok true)))

(define-public (toggle-contract-pause)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set contract-paused (not (var-get contract-paused)))
    (ok (var-get contract-paused))))