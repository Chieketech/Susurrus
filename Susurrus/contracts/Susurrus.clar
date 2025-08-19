;; Susurrus - Betting and Pot Management for DealerBot
;; A whispering contract that handles the financial aspects of poker games

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u300))
(define-constant ERR_GAME_NOT_FOUND (err u301))
(define-constant ERR_INVALID_GAME_STATE (err u302))
(define-constant ERR_INSUFFICIENT_BALANCE (err u303))
(define-constant ERR_INVALID_BET_AMOUNT (err u304))
(define-constant ERR_PLAYER_NOT_IN_GAME (err u305))
(define-constant ERR_INVALID_PLAYER_ACTION (err u306))
(define-constant ERR_POT_DISTRIBUTION_FAILED (err u307))
(define-constant ERR_GAME_ALREADY_STARTED (err u308))
(define-constant ERR_MINIMUM_PLAYERS_NOT_MET (err u309))
(define-constant ERR_MAXIMUM_PLAYERS_EXCEEDED (err u310))
(define-constant ERR_INVALID_BLIND_AMOUNT (err u311))
(define-constant ERR_PLAYER_ALREADY_ACTED (err u312))
(define-constant ERR_OUT_OF_TURN (err u313))

;; Game states (must match DealerBot states)
(define-constant GAME_STATE_CREATED u0)
(define-constant GAME_STATE_SHUFFLED u1)
(define-constant GAME_STATE_DEALING_HOLE u2)
(define-constant GAME_STATE_PREFLOP u3)
(define-constant GAME_STATE_DEALING_FLOP u4)
(define-constant GAME_STATE_FLOP u5)
(define-constant GAME_STATE_DEALING_TURN u6)
(define-constant GAME_STATE_TURN u7)
(define-constant GAME_STATE_DEALING_RIVER u8)
(define-constant GAME_STATE_RIVER u9)
(define-constant GAME_STATE_SHOWDOWN u10)
(define-constant GAME_STATE_COMPLETE u11)

;; Betting actions
(define-constant ACTION_FOLD u0)
(define-constant ACTION_CHECK u1)
(define-constant ACTION_CALL u2)
(define-constant ACTION_BET u3)
(define-constant ACTION_RAISE u4)
(define-constant ACTION_ALL_IN u5)

;; Game configuration
(define-constant MIN_PLAYERS u2)
(define-constant MAX_PLAYERS u9)
(define-constant MIN_BUY_IN u1000000) ;; 1 STX in microSTX
(define-constant MAX_BUY_IN u100000000) ;; 100 STX in microSTX
(define-constant MIN_BIG_BLIND u10000) ;; 0.01 STX in microSTX

;; Data structures
(define-map games
  { game-id: uint }
  {
    dealer-contract: principal,
    creator: principal,
    buy-in: uint,
    small-blind: uint,
    big-blind: uint,
    max-players: uint,
    current-players: uint,
    total-pot: uint,
    current-bet: uint,
    current-player: uint,
    dealer-position: uint,
    small-blind-position: uint,
    big-blind-position: uint,
    betting-round: uint,
    is-active: bool,
    created-at: uint,
    started-at: (optional uint),
    ended-at: (optional uint)
  }
)

(define-map player-game-data
  { game-id: uint, player-index: uint }
  {
    address: principal,
    stack: uint,
    current-bet: uint,
    total-invested: uint,
    is-active: bool,
    is-all-in: bool,
    has-acted: bool,
    last-action: uint,
    position: uint
  }
)

(define-map player-balances
  { player: principal }
  { balance: uint }
)

(define-map authorized-dealers
  { dealer: principal }
  { is-authorized: bool }
)

;; Game counter
(define-data-var game-counter uint u0)

;; Contract initialization
(define-public (initialize)
  (begin
    (map-set authorized-dealers { dealer: CONTRACT_OWNER } { is-authorized: true })
    (ok true)
  )
)

;; Authorization functions
(define-public (authorize-dealer (dealer principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (map-set authorized-dealers { dealer: dealer } { is-authorized: true })
    (ok true)
  )
)

(define-public (revoke-dealer (dealer principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (map-set authorized-dealers { dealer: dealer } { is-authorized: false })
    (ok true)
  )
)

(define-private (is-authorized-dealer (dealer principal))
  (default-to false (get is-authorized (map-get? authorized-dealers { dealer: dealer })))
)

;; Player balance management
(define-public (deposit (amount uint))
  (let (
    (current-balance (default-to u0 (get balance (map-get? player-balances { player: tx-sender }))))
  )
    (asserts! (> amount u0) ERR_INVALID_BET_AMOUNT)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (map-set player-balances 
      { player: tx-sender } 
      { balance: (+ current-balance amount) }
    )
    (ok amount)
  )
)

(define-public (withdraw (amount uint))
  (let (
    (current-balance (default-to u0 (get balance (map-get? player-balances { player: tx-sender }))))
  )
    (asserts! (>= current-balance amount) ERR_INSUFFICIENT_BALANCE)
    (asserts! (> amount u0) ERR_INVALID_BET_AMOUNT)
    (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
    (map-set player-balances 
      { player: tx-sender } 
      { balance: (- current-balance amount) }
    )
    (ok amount)
  )
)

;; Game creation and management
(define-public (create-game (dealer-contract principal) (buy-in uint) (small-blind uint) (big-blind uint) (max-players uint))
  (let (
    (game-id (+ (var-get game-counter) u1))
  )
    (asserts! (is-authorized-dealer tx-sender) ERR_NOT_AUTHORIZED)
    (asserts! (>= buy-in MIN_BUY_IN) ERR_INVALID_BET_AMOUNT)
    (asserts! (<= buy-in MAX_BUY_IN) ERR_INVALID_BET_AMOUNT)
    (asserts! (>= big-blind MIN_BIG_BLIND) ERR_INVALID_BLIND_AMOUNT)
    (asserts! (is-eq (* small-blind u2) big-blind) ERR_INVALID_BLIND_AMOUNT)
    (asserts! (>= max-players MIN_PLAYERS) ERR_MINIMUM_PLAYERS_NOT_MET)
    (asserts! (<= max-players MAX_PLAYERS) ERR_MAXIMUM_PLAYERS_EXCEEDED)
    
    (map-set games
      { game-id: game-id }
      {
        dealer-contract: dealer-contract,
        creator: tx-sender,
        buy-in: buy-in,
        small-blind: small-blind,
        big-blind: big-blind,
        max-players: max-players,
        current-players: u0,
        total-pot: u0,
        current-bet: u0,
        current-player: u0,
        dealer-position: u0,
        small-blind-position: u1,
        big-blind-position: u2,
        betting-round: u0,
        is-active: false,
        created-at: stacks-block-height,
        started-at: none,
        ended-at: none
      }
    )
    
    (var-set game-counter game-id)
    (ok game-id)
  )
)

;; Player registration
(define-public (join-game (game-id uint))
  (let (
    (game (unwrap! (map-get? games { game-id: game-id }) ERR_GAME_NOT_FOUND))
    (player-balance (default-to u0 (get balance (map-get? player-balances { player: tx-sender }))))
    (current-players (get current-players game))
  )
    (asserts! (not (get is-active game)) ERR_GAME_ALREADY_STARTED)
    (asserts! (< current-players (get max-players game)) ERR_MAXIMUM_PLAYERS_EXCEEDED)
    (asserts! (>= player-balance (get buy-in game)) ERR_INSUFFICIENT_BALANCE)
    
    ;; Deduct buy-in from player balance
    (map-set player-balances 
      { player: tx-sender } 
      { balance: (- player-balance (get buy-in game)) }
    )
    
    ;; Add player to game
    (map-set player-game-data
      { game-id: game-id, player-index: current-players }
      {
        address: tx-sender,
        stack: (get buy-in game),
        current-bet: u0,
        total-invested: u0,
        is-active: true,
        is-all-in: false,
        has-acted: false,
        last-action: ACTION_CHECK,
        position: current-players
      }
    )
    
    ;; Update game player count
    (map-set games
      { game-id: game-id }
      (merge game { 
        current-players: (+ current-players u1)
      })
    )
    
    (ok current-players)
  )
)

;; Start game (post blinds and begin)
(define-public (start-game (game-id uint))
  (let (
    (game (unwrap! (map-get? games { game-id: game-id }) ERR_GAME_NOT_FOUND))
    (sb-pos (get small-blind-position game))
    (bb-pos (get big-blind-position game))
    (sb-amount (get small-blind game))
    (bb-amount (get big-blind game))
  )
    (asserts! (is-authorized-dealer tx-sender) ERR_NOT_AUTHORIZED)
    (asserts! (not (get is-active game)) ERR_GAME_ALREADY_STARTED)
    (asserts! (>= (get current-players game) MIN_PLAYERS) ERR_MINIMUM_PLAYERS_NOT_MET)
    
    ;; Post small blind
    (try! (post-blind game-id sb-pos sb-amount))
    
    ;; Post big blind  
    (try! (post-blind game-id bb-pos bb-amount))
    
    ;; Activate game
    (map-set games
      { game-id: game-id }
      (merge game { 
        is-active: true,
        started-at: (some stacks-block-height),
        current-bet: bb-amount,
        current-player: (mod (+ bb-pos u1) (get current-players game))
      })
    )
    
    (ok true)
  )
)

;; Helper function to get minimum of two uints
(define-private (get-min (a uint) (b uint))
  (if (<= a b) a b)
)

;; Post blind (private helper)
(define-private (post-blind (game-id uint) (player-index uint) (amount uint))
  (let (
    (player-data (unwrap! (map-get? player-game-data { game-id: game-id, player-index: player-index }) ERR_PLAYER_NOT_IN_GAME))
    (game (unwrap! (map-get? games { game-id: game-id }) ERR_GAME_NOT_FOUND))
    (actual-bet (get-min amount (get stack player-data)))
    (is-all-in (is-eq actual-bet (get stack player-data)))
  )
    ;; Update player data
    (map-set player-game-data
      { game-id: game-id, player-index: player-index }
      (merge player-data {
        stack: (- (get stack player-data) actual-bet),
        current-bet: actual-bet,
        total-invested: (+ (get total-invested player-data) actual-bet),
        is-all-in: is-all-in,
        has-acted: true
      })
    )
    
    ;; Update pot
    (map-set games
      { game-id: game-id }
      (merge game {
        total-pot: (+ (get total-pot game) actual-bet)
      })
    )
    
    (ok actual-bet)
  )
)

;; Player fold action
(define-public (player-fold (game-id uint))
  (let (
    (game (unwrap! (map-get? games { game-id: game-id }) ERR_GAME_NOT_FOUND))
    (player-index (try! (get-player-index-for-address game-id tx-sender)))
    (player-data (unwrap! (map-get? player-game-data { game-id: game-id, player-index: player-index }) ERR_PLAYER_NOT_IN_GAME))
  )
    (asserts! (get is-active game) ERR_INVALID_GAME_STATE)
    (asserts! (get is-active player-data) ERR_PLAYER_NOT_IN_GAME)
    (asserts! (is-eq (get current-player game) player-index) ERR_OUT_OF_TURN)
    
    ;; Mark player as folded
    (map-set player-game-data
      { game-id: game-id, player-index: player-index }
      (merge player-data {
        is-active: false,
        has-acted: true,
        last-action: ACTION_FOLD
      })
    )
    
    (ok true)
  )
)

;; Player check action
(define-public (player-check (game-id uint))
  (let (
    (game (unwrap! (map-get? games { game-id: game-id }) ERR_GAME_NOT_FOUND))
    (player-index (try! (get-player-index-for-address game-id tx-sender)))
    (player-data (unwrap! (map-get? player-game-data { game-id: game-id, player-index: player-index }) ERR_PLAYER_NOT_IN_GAME))
  )
    (asserts! (get is-active game) ERR_INVALID_GAME_STATE)
    (asserts! (get is-active player-data) ERR_PLAYER_NOT_IN_GAME)
    (asserts! (is-eq (get current-player game) player-index) ERR_OUT_OF_TURN)
    (asserts! (is-eq (get current-bet player-data) (get current-bet game)) ERR_INVALID_PLAYER_ACTION)
    
    ;; Mark player as checked
    (map-set player-game-data
      { game-id: game-id, player-index: player-index }
      (merge player-data {
        has-acted: true,
        last-action: ACTION_CHECK
      })
    )
    
    (ok true)
  )
)

;; Player call action
(define-public (player-call (game-id uint))
  (let (
    (game (unwrap! (map-get? games { game-id: game-id }) ERR_GAME_NOT_FOUND))
    (player-index (try! (get-player-index-for-address game-id tx-sender)))
    (player-data (unwrap! (map-get? player-game-data { game-id: game-id, player-index: player-index }) ERR_PLAYER_NOT_IN_GAME))
    (call-amount (- (get current-bet game) (get current-bet player-data)))
    (actual-bet (get-min call-amount (get stack player-data)))
    (is-all-in (is-eq actual-bet (get stack player-data)))
  )
    (asserts! (get is-active game) ERR_INVALID_GAME_STATE)
    (asserts! (get is-active player-data) ERR_PLAYER_NOT_IN_GAME)
    (asserts! (is-eq (get current-player game) player-index) ERR_OUT_OF_TURN)
    (asserts! (> call-amount u0) ERR_INVALID_PLAYER_ACTION)
    
    ;; Update player data
    (map-set player-game-data
      { game-id: game-id, player-index: player-index }
      (merge player-data {
        stack: (- (get stack player-data) actual-bet),
        current-bet: (+ (get current-bet player-data) actual-bet),
        total-invested: (+ (get total-invested player-data) actual-bet),
        is-all-in: is-all-in,
        has-acted: true,
        last-action: ACTION_CALL
      })
    )
    
    ;; Update pot
    (map-set games
      { game-id: game-id }
      (merge game {
        total-pot: (+ (get total-pot game) actual-bet)
      })
    )
    
    (ok actual-bet)
  )
)

;; Player bet action
(define-public (player-bet (game-id uint) (amount uint))
  (let (
    (game (unwrap! (map-get? games { game-id: game-id }) ERR_GAME_NOT_FOUND))
    (player-index (try! (get-player-index-for-address game-id tx-sender)))
    (player-data (unwrap! (map-get? player-game-data { game-id: game-id, player-index: player-index }) ERR_PLAYER_NOT_IN_GAME))
    (actual-bet (get-min amount (get stack player-data)))
    (is-all-in (is-eq actual-bet (get stack player-data)))
  )
    (asserts! (get is-active game) ERR_INVALID_GAME_STATE)
    (asserts! (get is-active player-data) ERR_PLAYER_NOT_IN_GAME)
    (asserts! (is-eq (get current-player game) player-index) ERR_OUT_OF_TURN)
    (asserts! (is-eq (get current-bet game) u0) ERR_INVALID_PLAYER_ACTION)
    (asserts! (>= amount (get big-blind game)) ERR_INVALID_BET_AMOUNT)
    (asserts! (> actual-bet u0) ERR_INVALID_BET_AMOUNT)
    
    ;; Update player data
    (map-set player-game-data
      { game-id: game-id, player-index: player-index }
      (merge player-data {
        stack: (- (get stack player-data) actual-bet),
        current-bet: (+ (get current-bet player-data) actual-bet),
        total-invested: (+ (get total-invested player-data) actual-bet),
        is-all-in: is-all-in,
        has-acted: true,
        last-action: ACTION_BET
      })
    )
    
    ;; Update game state
    (map-set games
      { game-id: game-id }
      (merge game {
        total-pot: (+ (get total-pot game) actual-bet),
        current-bet: amount
      })
    )
    
    (ok actual-bet)
  )
)

;; Player raise action
(define-public (player-raise (game-id uint) (amount uint))
  (let (
    (game (unwrap! (map-get? games { game-id: game-id }) ERR_GAME_NOT_FOUND))
    (player-index (try! (get-player-index-for-address game-id tx-sender)))
    (player-data (unwrap! (map-get? player-game-data { game-id: game-id, player-index: player-index }) ERR_PLAYER_NOT_IN_GAME))
    (min-raise (+ (get current-bet game) (get big-blind game)))
    (actual-bet (get-min amount (get stack player-data)))
    (is-all-in (is-eq actual-bet (get stack player-data)))
  )
    (asserts! (get is-active game) ERR_INVALID_GAME_STATE)
    (asserts! (get is-active player-data) ERR_PLAYER_NOT_IN_GAME)
    (asserts! (is-eq (get current-player game) player-index) ERR_OUT_OF_TURN)
    (asserts! (> (get current-bet game) u0) ERR_INVALID_PLAYER_ACTION)
    (asserts! (>= amount min-raise) ERR_INVALID_BET_AMOUNT)
    (asserts! (> actual-bet u0) ERR_INVALID_BET_AMOUNT)
    
    ;; Update player data
    (map-set player-game-data
      { game-id: game-id, player-index: player-index }
      (merge player-data {
        stack: (- (get stack player-data) actual-bet),
        current-bet: (+ (get current-bet player-data) actual-bet),
        total-invested: (+ (get total-invested player-data) actual-bet),
        is-all-in: is-all-in,
        has-acted: true,
        last-action: ACTION_RAISE
      })
    )
    
    ;; Update game state
    (map-set games
      { game-id: game-id }
      (merge game {
        total-pot: (+ (get total-pot game) actual-bet),
        current-bet: amount
      })
    )
    
    (ok actual-bet)
  )
)

;; Player all-in action
(define-public (player-all-in (game-id uint))
  (let (
    (game (unwrap! (map-get? games { game-id: game-id }) ERR_GAME_NOT_FOUND))
    (player-index (try! (get-player-index-for-address game-id tx-sender)))
    (player-data (unwrap! (map-get? player-game-data { game-id: game-id, player-index: player-index }) ERR_PLAYER_NOT_IN_GAME))
    (all-in-amount (get stack player-data))
  )
    (asserts! (get is-active game) ERR_INVALID_GAME_STATE)
    (asserts! (get is-active player-data) ERR_PLAYER_NOT_IN_GAME)
    (asserts! (is-eq (get current-player game) player-index) ERR_OUT_OF_TURN)
    (asserts! (> all-in-amount u0) ERR_INVALID_PLAYER_ACTION)
    
    ;; Update player data
    (map-set player-game-data
      { game-id: game-id, player-index: player-index }
      (merge player-data {
        stack: u0,
        current-bet: (+ (get current-bet player-data) all-in-amount),
        total-invested: (+ (get total-invested player-data) all-in-amount),
        is-all-in: true,
        has-acted: true,
        last-action: ACTION_ALL_IN
      })
    )
    
    ;; Update pot
    (map-set games
      { game-id: game-id }
      (merge game {
        total-pot: (+ (get total-pot game) all-in-amount)
      })
    )
    
    (ok all-in-amount)
  )
)

;; Advance to next player (dealer only)
(define-public (advance-player (game-id uint) (next-player-index uint))
  (let (
    (game (unwrap! (map-get? games { game-id: game-id }) ERR_GAME_NOT_FOUND))
  )
    (asserts! (is-authorized-dealer tx-sender) ERR_NOT_AUTHORIZED)
    (asserts! (get is-active game) ERR_INVALID_GAME_STATE)
    (asserts! (< next-player-index (get current-players game)) ERR_PLAYER_NOT_IN_GAME)
    
    (map-set games
      { game-id: game-id }
      (merge game { current-player: next-player-index })
    )
    
    (ok true)
  )
)

;; Reset betting round (dealer only)
(define-public (new-betting-round (game-id uint) (starting-player uint))
  (let (
    (game (unwrap! (map-get? games { game-id: game-id }) ERR_GAME_NOT_FOUND))
  )
    (asserts! (is-authorized-dealer tx-sender) ERR_NOT_AUTHORIZED)
    (asserts! (get is-active game) ERR_INVALID_GAME_STATE)
    
    ;; Reset betting round state
    (map-set games
      { game-id: game-id }
      (merge game {
        betting-round: (+ (get betting-round game) u1),
        current-bet: u0,
        current-player: starting-player
      })
    )
    
    (ok true)
  )
)

;; Reset player betting state (dealer only)
(define-public (reset-player-betting (game-id uint) (player-index uint))
  (let (
    (player-data (unwrap! (map-get? player-game-data { game-id: game-id, player-index: player-index }) ERR_PLAYER_NOT_IN_GAME))
  )
    (asserts! (is-authorized-dealer tx-sender) ERR_NOT_AUTHORIZED)
    
    (map-set player-game-data
      { game-id: game-id, player-index: player-index }
      (merge player-data {
        current-bet: u0,
        has-acted: false
      })
    )
    
    (ok true)
  )
)

;; Complete game and distribute pot
(define-public (complete-game (game-id uint) (winner-index uint) (winnings uint))
  (let (
    (game (unwrap! (map-get? games { game-id: game-id }) ERR_GAME_NOT_FOUND))
    (winner-data (unwrap! (map-get? player-game-data { game-id: game-id, player-index: winner-index }) ERR_PLAYER_NOT_IN_GAME))
    (winner-address (get address winner-data))
    (current-balance (default-to u0 (get balance (map-get? player-balances { player: winner-address }))))
  )
    (asserts! (is-authorized-dealer tx-sender) ERR_NOT_AUTHORIZED)
    (asserts! (get is-active game) ERR_INVALID_GAME_STATE)
    (asserts! (<= winnings (get total-pot game)) ERR_POT_DISTRIBUTION_FAILED)
    
    ;; Add winnings to player balance
    (map-set player-balances
      { player: winner-address }
      { balance: (+ current-balance winnings) }
    )
    
    ;; Mark game as complete
    (map-set games
      { game-id: game-id }
      (merge game {
        is-active: false,
        ended-at: (some stacks-block-height),
        total-pot: (- (get total-pot game) winnings)
      })
    )
    
    (ok true)
  )
)

;; Utility function to find player index
(define-private (get-player-index-for-address (game-id uint) (player principal))
  (if (match (map-get? player-game-data { game-id: game-id, player-index: u0 })
        player-data (is-eq (get address player-data) player)
        false)
    (ok u0)
    (if (match (map-get? player-game-data { game-id: game-id, player-index: u1 })
          player-data (is-eq (get address player-data) player)
          false)
      (ok u1)
      (if (match (map-get? player-game-data { game-id: game-id, player-index: u2 })
            player-data (is-eq (get address player-data) player)
            false)
        (ok u2)
        (if (match (map-get? player-game-data { game-id: game-id, player-index: u3 })
              player-data (is-eq (get address player-data) player)
              false)
          (ok u3)
          (if (match (map-get? player-game-data { game-id: game-id, player-index: u4 })
                player-data (is-eq (get address player-data) player)
                false)
            (ok u4)
            (if (match (map-get? player-game-data { game-id: game-id, player-index: u5 })
                  player-data (is-eq (get address player-data) player)
                  false)
              (ok u5)
              (if (match (map-get? player-game-data { game-id: game-id, player-index: u6 })
                    player-data (is-eq (get address player-data) player)
                    false)
                (ok u6)
                (if (match (map-get? player-game-data { game-id: game-id, player-index: u7 })
                      player-data (is-eq (get address player-data) player)
                      false)
                  (ok u7)
                  (if (match (map-get? player-game-data { game-id: game-id, player-index: u8 })
                        player-data (is-eq (get address player-data) player)
                        false)
                    (ok u8)
                    ERR_PLAYER_NOT_IN_GAME
                  )
                )
              )
            )
          )
        )
      )
    )
  )
)

;; Read-only functions
(define-read-only (get-game-info (game-id uint))
  (map-get? games { game-id: game-id })
)

(define-read-only (get-player-data (game-id uint) (player-index uint))
  (map-get? player-game-data { game-id: game-id, player-index: player-index })
)

(define-read-only (get-player-balance (player principal))
  (default-to u0 (get balance (map-get? player-balances { player: player })))
)

(define-read-only (get-game-counter)
  (var-get game-counter)
)

(define-read-only (is-dealer-authorized (dealer principal))
  (is-authorized-dealer dealer)
)

(define-read-only (get-pot-size (game-id uint))
  (match (map-get? games { game-id: game-id })
    game-data (ok (get total-pot game-data))
    ERR_GAME_NOT_FOUND
  )
)

(define-read-only (get-current-bet (game-id uint))
  (match (map-get? games { game-id: game-id })
    game-data (ok (get current-bet game-data))
    ERR_GAME_NOT_FOUND
  )
)

(define-read-only (get-current-player (game-id uint))
  (match (map-get? games { game-id: game-id })
    game-data (ok (get current-player game-data))
    ERR_GAME_NOT_FOUND
  )
)

(define-read-only (get-player-stack (game-id uint) (player-index uint))
  (match (map-get? player-game-data { game-id: game-id, player-index: player-index })
    player-data (ok (get stack player-data))
    ERR_PLAYER_NOT_IN_GAME
  )
)

(define-read-only (is-player-active (game-id uint) (player-index uint))
  (match (map-get? player-game-data { game-id: game-id, player-index: player-index })
    player-data (ok (get is-active player-data))
    ERR_PLAYER_NOT_IN_GAME
  )
)

(define-read-only (is-player-all-in (game-id uint) (player-index uint))
  (match (map-get? player-game-data { game-id: game-id, player-index: player-index })
    player-data (ok (get is-all-in player-data))
    ERR_PLAYER_NOT_IN_GAME
  )
)

(define-read-only (get-betting-round (game-id uint))
  (match (map-get? games { game-id: game-id })
    game-data (ok (get betting-round game-data))
    ERR_GAME_NOT_FOUND
  )
)