;; Renter Damage Insurance Smart Contract
;; A tokenized property damage insurance system for renters with oracle-based claim verification

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-policy-expired (err u103))
(define-constant err-policy-inactive (err u104))
(define-constant err-insufficient-coverage (err u105))
(define-constant err-claim-already-exists (err u106))
(define-constant err-claim-not-found (err u107))
(define-constant err-claim-already-processed (err u108))
(define-constant err-invalid-amount (err u109))
(define-constant err-invalid-duration (err u110))
(define-constant err-oracle-exists (err u111))
(define-constant err-not-oracle (err u112))
(define-constant err-already-verified (err u113))
(define-constant err-insufficient-funds (err u114))
(define-constant err-claim-not-approved (err u115))
(define-constant err-payout-already-made (err u116))

;; Premium rate: 5% of coverage amount per 100 blocks (~2 weeks)
(define-constant premium-rate u5)
(define-constant premium-base u100)
(define-constant min-coverage u1000000) ;; 1 STX minimum
(define-constant max-coverage u100000000) ;; 100 STX maximum
(define-constant min-duration u100) ;; ~2 weeks
(define-constant max-duration u52560) ;; ~1 year
(define-constant oracle-threshold u2) ;; Minimum oracle approvals needed

;; Data Variables
(define-data-var policy-counter uint u0)
(define-data-var claim-counter uint u0)
(define-data-var total-policies uint u0)
(define-data-var total-claims uint u0)
(define-data-var total-payouts uint u0)
(define-data-var insurance-pool uint u0)

;; Data Maps

;; Policy storage
(define-map policies
  { policy-id: uint }
  {
    owner: principal,
    coverage-amount: uint,
    premium-paid: uint,
    start-block: uint,
    end-block: uint,
    active: bool,
    claim-count: uint
  }
)

;; Claim storage
(define-map claims
  { claim-id: uint }
  {
    policy-id: uint,
    claimant: principal,
    damage-amount: uint,
    evidence-hash: (string-ascii 64),
    filed-at: uint,
    status: (string-ascii 20),
    oracle-approvals: uint,
    payout-made: bool
  }
)

;; Policy ownership tracking
(define-map user-policies
  { owner: principal, policy-id: uint }
  { exists: bool }
)

;; Claim tracking per policy
(define-map policy-claims
  { policy-id: uint, claim-id: uint }
  { exists: bool }
)

;; Oracle registry
(define-map oracles
  { oracle: principal }
  { authorized: bool, claims-verified: uint }
)

;; Oracle votes on claims
(define-map oracle-votes
  { claim-id: uint, oracle: principal }
  { approved: bool, voted: bool }
)

;; Private Functions

(define-private (calculate-premium-amount (coverage uint) (duration uint))
  (let
    (
      (base-premium (/ (* coverage premium-rate) premium-base))
      (duration-multiplier (/ duration min-duration))
    )
    (* base-premium duration-multiplier)
  )
)

(define-private (check-policy-validity (policy-id uint) (current-height uint))
  (match (map-get? policies { policy-id: policy-id })
    policy
    (and
      (get active policy)
      (>= current-height (get start-block policy))
      (<= current-height (get end-block policy))
    )
    false
  )
)

(define-private (increment-policy-counter)
  (let
    (
      (current (var-get policy-counter))
    )
    (var-set policy-counter (+ current u1))
    current
  )
)

(define-private (increment-claim-counter)
  (let
    (
      (current (var-get claim-counter))
    )
    (var-set claim-counter (+ current u1))
    current
  )
)

;; Read-Only Functions

(define-read-only (get-policy (policy-id uint))
  (ok (map-get? policies { policy-id: policy-id }))
)

(define-read-only (get-claim (claim-id uint))
  (ok (map-get? claims { claim-id: claim-id }))
)

(define-read-only (get-oracle (oracle principal))
  (ok (map-get? oracles { oracle: oracle }))
)

(define-read-only (is-oracle-authorized (oracle principal))
  (match (map-get? oracles { oracle: oracle })
    oracle-data (ok (get authorized oracle-data))
    (ok false)
  )
)

(define-read-only (get-policy-info (policy-id uint))
  (match (map-get? policies { policy-id: policy-id })
    policy
    (ok { 
      active: (get active policy),
      start-block: (get start-block policy),
      end-block: (get end-block policy),
      coverage-amount: (get coverage-amount policy),
      owner: (get owner policy)
    })
    err-not-found
  )
)

(define-read-only (calculate-premium (coverage uint) (duration uint))
  (begin
    (asserts! (and (>= coverage min-coverage) (<= coverage max-coverage)) err-invalid-amount)
    (asserts! (and (>= duration min-duration) (<= duration max-duration)) err-invalid-duration)
    (ok (calculate-premium-amount coverage duration))
  )
)

(define-read-only (get-total-policies)
  (ok (var-get total-policies))
)

(define-read-only (get-total-claims)
  (ok (var-get total-claims))
)

(define-read-only (get-total-payouts)
  (ok (var-get total-payouts))
)

(define-read-only (get-insurance-pool)
  (ok (var-get insurance-pool))
)

(define-read-only (has-user-policy (owner principal) (policy-id uint))
  (ok (default-to false (get exists (map-get? user-policies { owner: owner, policy-id: policy-id }))))
)

(define-read-only (get-oracle-vote (claim-id uint) (oracle principal))
  (ok (map-get? oracle-votes { claim-id: claim-id, oracle: oracle }))
)

;; Public Functions

;; Purchase a new insurance policy
(define-public (purchase-policy (coverage-amount uint) (duration uint))
  (let
    (
      (policy-id (increment-policy-counter))
      (premium (try! (calculate-premium coverage-amount duration)))
      (start-block burn-block-height)
      (end-block (+ burn-block-height duration))
    )
    ;; Transfer premium to contract
    (try! (stx-transfer? premium tx-sender (as-contract tx-sender)))
    
    ;; Create policy
    (map-set policies
      { policy-id: policy-id }
      {
        owner: tx-sender,
        coverage-amount: coverage-amount,
        premium-paid: premium,
        start-block: start-block,
        end-block: end-block,
        active: true,
        claim-count: u0
      }
    )
    
    ;; Track user policy
    (map-set user-policies
      { owner: tx-sender, policy-id: policy-id }
      { exists: true }
    )
    
    ;; Update counters
    (var-set total-policies (+ (var-get total-policies) u1))
    (var-set insurance-pool (+ (var-get insurance-pool) premium))
    
    (ok policy-id)
  )
)

;; File a damage claim
(define-public (file-claim (policy-id uint) (damage-amount uint) (evidence-hash (string-ascii 64)))
  (let
    (
      (policy (unwrap! (map-get? policies { policy-id: policy-id }) err-not-found))
      (claim-id (increment-claim-counter))
    )
    ;; Validate policy ownership
    (asserts! (is-eq tx-sender (get owner policy)) err-unauthorized)
    
    ;; Validate policy is active
    (asserts! (check-policy-validity policy-id burn-block-height) err-policy-expired)
    
    ;; Validate damage amount
    (asserts! (> damage-amount u0) err-invalid-amount)
    (asserts! (<= damage-amount (get coverage-amount policy)) err-insufficient-coverage)
    
    ;; Create claim
    (map-set claims
      { claim-id: claim-id }
      {
        policy-id: policy-id,
        claimant: tx-sender,
        damage-amount: damage-amount,
        evidence-hash: evidence-hash,
        filed-at: burn-block-height,
        status: "pending",
        oracle-approvals: u0,
        payout-made: false
      }
    )
    
    ;; Track claim for policy
    (map-set policy-claims
      { policy-id: policy-id, claim-id: claim-id }
      { exists: true }
    )
    
    ;; Update policy claim count
    (map-set policies
      { policy-id: policy-id }
      (merge policy { claim-count: (+ (get claim-count policy) u1) })
    )
    
    ;; Update total claims
    (var-set total-claims (+ (var-get total-claims) u1))
    
    (ok claim-id)
  )
)

;; Oracle verifies a claim
(define-public (verify-claim (claim-id uint) (approved bool))
  (let
    (
      (claim (unwrap! (map-get? claims { claim-id: claim-id }) err-claim-not-found))
      (oracle-data (unwrap! (map-get? oracles { oracle: tx-sender }) err-not-oracle))
      (existing-vote (map-get? oracle-votes { claim-id: claim-id, oracle: tx-sender }))
    )
    ;; Check oracle is authorized
    (asserts! (get authorized oracle-data) err-unauthorized)
    
    ;; Check oracle hasn't voted yet
    (asserts! (is-none existing-vote) err-already-verified)
    
    ;; Check claim is pending
    (asserts! (is-eq (get status claim) "pending") err-claim-already-processed)
    
    ;; Record vote
    (map-set oracle-votes
      { claim-id: claim-id, oracle: tx-sender }
      { approved: approved, voted: true }
    )
    
    ;; Update oracle stats
    (map-set oracles
      { oracle: tx-sender }
      (merge oracle-data { claims-verified: (+ (get claims-verified oracle-data) u1) })
    )
    
    ;; If approved, increment approval count
    (if approved
      (let
        (
          (new-approvals (+ (get oracle-approvals claim) u1))
        )
        (map-set claims
          { claim-id: claim-id }
          (merge claim { oracle-approvals: new-approvals })
        )
        
        ;; If threshold met, approve claim
        (if (>= new-approvals oracle-threshold)
          (map-set claims
            { claim-id: claim-id }
            (merge claim { status: "approved", oracle-approvals: new-approvals })
          )
          true
        )
      )
      ;; If rejected by oracle
      (map-set claims
        { claim-id: claim-id }
        (merge claim { status: "rejected" })
      )
    )
    
    (ok true)
  )
)

;; Process payout for approved claim
(define-public (process-payout (claim-id uint))
  (let
    (
      (claim (unwrap! (map-get? claims { claim-id: claim-id }) err-claim-not-found))
      (policy (unwrap! (map-get? policies { policy-id: (get policy-id claim) }) err-not-found))
      (payout-amount (get damage-amount claim))
    )
    ;; Validate claim is approved
    (asserts! (is-eq (get status claim) "approved") err-claim-not-approved)
    
    ;; Validate payout not already made
    (asserts! (not (get payout-made claim)) err-payout-already-made)
    
    ;; Validate claimant
    (asserts! (is-eq tx-sender (get claimant claim)) err-unauthorized)
    
    ;; Transfer payout
    (try! (as-contract (stx-transfer? payout-amount tx-sender (get claimant claim))))
    
    ;; Update claim status
    (map-set claims
      { claim-id: claim-id }
      (merge claim { payout-made: true, status: "paid" })
    )
    
    ;; Update pool and stats
    (var-set insurance-pool (- (var-get insurance-pool) payout-amount))
    (var-set total-payouts (+ (var-get total-payouts) payout-amount))
    
    (ok payout-amount)
  )
)

;; Admin: Add authorized oracle
(define-public (add-oracle (oracle principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (map-get? oracles { oracle: oracle })) err-oracle-exists)
    
    (map-set oracles
      { oracle: oracle }
      { authorized: true, claims-verified: u0 }
    )
    
    (ok true)
  )
)

;; Admin: Remove oracle authorization
(define-public (remove-oracle (oracle principal))
  (let
    (
      (oracle-data (unwrap! (map-get? oracles { oracle: oracle }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set oracles
      { oracle: oracle }
      (merge oracle-data { authorized: false })
    )
    
    (ok true)
  )
)

;; Admin: Deactivate policy (emergency)
(define-public (deactivate-policy (policy-id uint))
  (let
    (
      (policy (unwrap! (map-get? policies { policy-id: policy-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set policies
      { policy-id: policy-id }
      (merge policy { active: false })
    )
    
    (ok true)
  )
)

;; Admin: Fund insurance pool
(define-public (fund-pool (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> amount u0) err-invalid-amount)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set insurance-pool (+ (var-get insurance-pool) amount))
    
    (ok true)
  )
)

;; Admin: Withdraw excess funds from pool
(define-public (withdraw-excess (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (<= amount (var-get insurance-pool)) err-insufficient-funds)
    
    (try! (as-contract (stx-transfer? amount tx-sender contract-owner)))
    (var-set insurance-pool (- (var-get insurance-pool) amount))
    
    (ok true)
  )
)

;; title: renter-insurance
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

