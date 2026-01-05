;; AutoSat - Automated Stacking Yield Aggregator
;; A smart contract that optimizes STX stacking yields across multiple pools

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-insufficient-balance (err u101))
(define-constant err-invalid-amount (err u102))
(define-constant err-pool-not-found (err u103))
(define-constant err-deposit-failed (err u104))
(define-constant err-withdrawal-failed (err u105))
(define-constant err-stacking-active (err u106))
(define-constant err-not-unlocked (err u107))

;; Data Variables
(define-data-var total-stx-deposited uint u0)
(define-data-var total-lst-stx-supply uint u0)
(define-data-var protocol-fee-percent uint u200) ;; 2% = 200 basis points
(define-data-var total-btc-rewards uint u0)
(define-data-var paused bool false)

;; Stacking Pool Data
(define-map stacking-pools
  { pool-id: uint }
  {
    pool-address: principal,
    current-apy: uint,
    total-allocated: uint,
    reliability-score: uint,
    active: bool
  }
)

(define-data-var pool-count uint u0)

;; User Data
(define-map user-deposits
  { user: principal }
  {
    stx-amount: uint,
    lst-stx-amount: uint,
    deposit-height: uint,
    last-claim-height: uint
  }
)

;; User stacking status
(define-map user-stacking-state
  { user: principal }
  {
    is-stacking: bool,
    unlock-height: uint,
    allocated-pool: uint
  }
)

;; Reward tracking
(define-map user-rewards
  { user: principal }
  {
    pending-btc: uint,
    claimed-btc: uint
  }
)

;; SIP-010 Fungible Token Trait for lstSTX
(define-fungible-token lst-stx)

;; Read-only functions

(define-read-only (get-total-stx-deposited)
  (ok (var-get total-stx-deposited))
)

(define-read-only (get-lst-stx-supply)
  (ok (var-get total-lst-stx-supply))
)

(define-read-only (get-exchange-rate)
  (let
    (
      (total-stx (var-get total-stx-deposited))
      (total-lst (var-get total-lst-stx-supply))
    )
    (if (is-eq total-lst u0)
      (ok u1000000) ;; 1:1 ratio initially (with 6 decimals)
      (ok (/ (* total-stx u1000000) total-lst))
    )
  )
)

(define-read-only (get-user-balance (user principal))
  (ok (default-to
    { stx-amount: u0, lst-stx-amount: u0, deposit-height: u0, last-claim-height: u0 }
    (map-get? user-deposits { user: user })
  ))
)

(define-read-only (get-user-rewards (user principal))
  (ok (default-to
    { pending-btc: u0, claimed-btc: u0 }
    (map-get? user-rewards { user: user })
  ))
)

(define-read-only (get-pool-info (pool-id uint))
  (ok (map-get? stacking-pools { pool-id: pool-id }))
)

(define-read-only (calculate-lst-stx-amount (stx-amount uint))
  (let
    (
      (rate (unwrap-panic (get-exchange-rate)))
    )
    (ok (/ (* stx-amount u1000000) rate))
  )
)

(define-read-only (calculate-stx-amount (lst-stx-amount uint))
  (let
    (
      (rate (unwrap-panic (get-exchange-rate)))
    )
    (ok (/ (* lst-stx-amount rate) u1000000))
  )
)

(define-read-only (get-protocol-fee)
  (ok (var-get protocol-fee-percent))
)

;; Public functions

;; Deposit STX and receive lstSTX
(define-public (deposit (amount uint))
  (let
    (
      (user tx-sender)
      (lst-amount (unwrap! (calculate-lst-stx-amount amount) err-invalid-amount))
      (current-deposit (default-to
        { stx-amount: u0, lst-stx-amount: u0, deposit-height: u0, last-claim-height: u0 }
        (map-get? user-deposits { user: user })
      ))
    )
    (asserts! (not (var-get paused)) err-deposit-failed)
    (asserts! (> amount u0) err-invalid-amount)
    
    ;; Transfer STX from user to contract
    (try! (stx-transfer? amount user (as-contract tx-sender)))
    
    ;; Mint lstSTX to user
    (try! (ft-mint? lst-stx lst-amount user))
    
    ;; Update state
    (var-set total-stx-deposited (+ (var-get total-stx-deposited) amount))
    (var-set total-lst-stx-supply (+ (var-get total-lst-stx-supply) lst-amount))
    
    ;; Update user deposit
    (map-set user-deposits
      { user: user }
      {
        stx-amount: (+ (get stx-amount current-deposit) amount),
        lst-stx-amount: (+ (get lst-stx-amount current-deposit) lst-amount),
        deposit-height: block-height,
        last-claim-height: block-height
      }
    )
    
    (ok lst-amount)
  )
)

;; Withdraw STX by burning lstSTX
(define-public (withdraw (lst-amount uint))
  (let
    (
      (user tx-sender)
      (stx-amount (unwrap! (calculate-stx-amount lst-amount) err-invalid-amount))
      (user-state (default-to
        { is-stacking: false, unlock-height: u0, allocated-pool: u0 }
        (map-get? user-stacking-state { user: user })
      ))
      (current-deposit (unwrap! (map-get? user-deposits { user: user }) err-insufficient-balance))
    )
    (asserts! (not (var-get paused)) err-withdrawal-failed)
    (asserts! (>= (get lst-stx-amount current-deposit) lst-amount) err-insufficient-balance)
    
    ;; Check if user's funds are locked in stacking
    (asserts! (or
      (not (get is-stacking user-state))
      (>= block-height (get unlock-height user-state))
    ) err-stacking-active)
    
    ;; Burn lstSTX from user
    (try! (ft-burn? lst-stx lst-amount user))
    
    ;; Transfer STX to user
    (try! (as-contract (stx-transfer? stx-amount tx-sender user)))
    
    ;; Update state
    (var-set total-stx-deposited (- (var-get total-stx-deposited) stx-amount))
    (var-set total-lst-stx-supply (- (var-get total-lst-stx-supply) lst-amount))
    
    ;; Update user deposit
    (map-set user-deposits
      { user: user }
      {
        stx-amount: (- (get stx-amount current-deposit) stx-amount),
        lst-stx-amount: (- (get lst-stx-amount current-deposit) lst-amount),
        deposit-height: (get deposit-height current-deposit),
        last-claim-height: block-height
      }
    )
    
    (ok stx-amount)
  )
)

;; Claim BTC rewards
(define-public (claim-rewards)
  (let
    (
      (user tx-sender)
      (rewards (default-to
        { pending-btc: u0, claimed-btc: u0 }
        (map-get? user-rewards { user: user })
      ))
      (pending (get pending-btc rewards))
    )
    (asserts! (> pending u0) err-insufficient-balance)
    
    ;; Update rewards
    (map-set user-rewards
      { user: user }
      {
        pending-btc: u0,
        claimed-btc: (+ (get claimed-btc rewards) pending)
      }
    )
    
    ;; Note: Actual BTC transfer would happen through sBTC or similar mechanism
    ;; This is a placeholder for the reward distribution logic
    
    (ok pending)
  )
)

;; Admin functions

;; Add a new stacking pool
(define-public (add-stacking-pool (pool-address principal) (initial-apy uint))
  (let
    (
      (new-pool-id (+ (var-get pool-count) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set stacking-pools
      { pool-id: new-pool-id }
      {
        pool-address: pool-address,
        current-apy: initial-apy,
        total-allocated: u0,
        reliability-score: u100,
        active: true
      }
    )
    
    (var-set pool-count new-pool-id)
    (ok new-pool-id)
  )
)

;; Update pool APY (called by oracle or keeper)
(define-public (update-pool-apy (pool-id uint) (new-apy uint))
  (let
    (
      (pool (unwrap! (map-get? stacking-pools { pool-id: pool-id }) err-pool-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set stacking-pools
      { pool-id: pool-id }
      (merge pool { current-apy: new-apy })
    )
    
    (ok true)
  )
)

;; Allocate funds to a pool (automated rebalancing)
(define-public (allocate-to-pool (pool-id uint) (amount uint))
  (let
    (
      (pool (unwrap! (map-get? stacking-pools { pool-id: pool-id }) err-pool-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (get active pool) err-pool-not-found)
    
    (map-set stacking-pools
      { pool-id: pool-id }
      (merge pool { total-allocated: (+ (get total-allocated pool) amount) })
    )
    
    ;; Note: Actual stacking delegation would happen here
    
    (ok true)
  )
)

;; Distribute BTC rewards to users
(define-public (distribute-rewards (user principal) (btc-amount uint))
  (let
    (
      (current-rewards (default-to
        { pending-btc: u0, claimed-btc: u0 }
        (map-get? user-rewards { user: user })
      ))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set user-rewards
      { user: user }
      {
        pending-btc: (+ (get pending-btc current-rewards) btc-amount),
        claimed-btc: (get claimed-btc current-rewards)
      }
    )
    
    (var-set total-btc-rewards (+ (var-get total-btc-rewards) btc-amount))
    (ok true)
  )
)

;; Update protocol fee
(define-public (set-protocol-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u1000) err-invalid-amount) ;; Max 10%
    (var-set protocol-fee-percent new-fee)
    (ok true)
  )
)

;; Emergency pause
(define-public (toggle-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set paused (not (var-get paused)))
    (ok (var-get paused))
  )
)

;; Initialize contract
(begin
  (var-set pool-count u0)
  (var-set total-stx-deposited u0)
  (var-set total-lst-stx-supply u0)
)