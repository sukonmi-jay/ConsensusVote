
;; title: ConsensusVote
;; version: 1.0.0
;; summary: Decentralized platform for network validator governance and slashing decisions
;; description: A smart contract that enables validators to participate in governance
;;              decisions and consensus-based slashing decisions for network security

;; traits
;;

;; token definitions
;;

;; constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-PROPOSAL (err u101))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u102))
(define-constant ERR-ALREADY-VOTED (err u103))
(define-constant ERR-VOTING-PERIOD-ENDED (err u104))
(define-constant ERR-INSUFFICIENT-STAKE (err u105))
(define-constant ERR-VALIDATOR-NOT-FOUND (err u106))
(define-constant ERR-PROPOSAL-NOT-EXECUTABLE (err u107))
(define-constant ERR-INVALID-VALIDATOR (err u108))

(define-constant CONTRACT-OWNER tx-sender)
(define-constant MIN-VALIDATOR-STAKE u1000000) ;; 1 STX minimum stake
(define-constant CONSENSUS-THRESHOLD u66) ;; 66% consensus required
(define-constant VOTING-PERIOD u1008) ;; ~7 days in blocks (assuming ~10 min blocks)

;; Proposal types
(define-constant PROPOSAL-TYPE-GOVERNANCE u1)
(define-constant PROPOSAL-TYPE-SLASHING u2)

;; data vars
(define-data-var proposal-nonce uint u0)
(define-data-var total-validator-stake uint u0)

;; data maps

;; Validator registry
(define-map validators
  { validator: principal }
  {
    stake: uint,
    is-active: bool,
    registration-height: uint
  }
)

;; Proposals
(define-map proposals
  { proposal-id: uint }
  {
    proposer: principal,
    proposal-type: uint,
    target: (optional principal), ;; Target validator for slashing proposals
    title: (string-ascii 50),
    description: (string-ascii 500),
    voting-end-height: uint,
    votes-for: uint,
    votes-against: uint,
    total-voting-power: uint,
    executed: bool,
    created-at: uint
  }
)

;; Votes tracking
(define-map votes
  { proposal-id: uint, voter: principal }
  {
    vote: bool, ;; true = for, false = against
    voting-power: uint,
    voted-at: uint
  }
)

;; public functions

;; Register as a validator with stake
(define-public (register-validator (stake uint))
  (let (
    (caller tx-sender)
    (current-height block-height)
  )
    (asserts! (>= stake MIN-VALIDATOR-STAKE) ERR-INSUFFICIENT-STAKE)
    (asserts! (is-none (map-get? validators { validator: caller })) ERR-INVALID-VALIDATOR)

    ;; Store STX as stake (simplified - in production would use proper staking mechanism)
    (try! (stx-transfer? stake caller (as-contract tx-sender)))

    ;; Register validator
    (map-set validators
      { validator: caller }
      {
        stake: stake,
        is-active: true,
        registration-height: current-height
      }
    )

    ;; Update total stake
    (var-set total-validator-stake (+ (var-get total-validator-stake) stake))

    (ok true)
  )
)

;; Create a new proposal
(define-public (create-proposal
    (proposal-type uint)
    (target (optional principal))
    (title (string-ascii 50))
    (description (string-ascii 500))
  )
  (let (
    (caller tx-sender)
    (proposal-id (+ (var-get proposal-nonce) u1))
    (current-height block-height)
    (voting-end (+ current-height VOTING-PERIOD))
  )
    ;; Verify caller is an active validator
    (asserts! (is-some (map-get? validators { validator: caller })) ERR-NOT-AUTHORIZED)
    (asserts! (get is-active (unwrap! (map-get? validators { validator: caller }) ERR-VALIDATOR-NOT-FOUND)) ERR-NOT-AUTHORIZED)

    ;; Validate proposal type
    (asserts! (or (is-eq proposal-type PROPOSAL-TYPE-GOVERNANCE)
                  (is-eq proposal-type PROPOSAL-TYPE-SLASHING)) ERR-INVALID-PROPOSAL)

    ;; For slashing proposals, target must be specified and be a validator
    (if (is-eq proposal-type PROPOSAL-TYPE-SLASHING)
      (begin
        (asserts! (is-some target) ERR-INVALID-PROPOSAL)
        (asserts! (is-some (map-get? validators { validator: (unwrap! target ERR-INVALID-PROPOSAL) })) ERR-INVALID-VALIDATOR)
      )
      true
    )

    ;; Create proposal
    (map-set proposals
      { proposal-id: proposal-id }
      {
        proposer: caller,
        proposal-type: proposal-type,
        target: target,
        title: title,
        description: description,
        voting-end-height: voting-end,
        votes-for: u0,
        votes-against: u0,
        total-voting-power: (var-get total-validator-stake),
        executed: false,
        created-at: current-height
      }
    )

    ;; Increment proposal nonce
    (var-set proposal-nonce proposal-id)

    (ok proposal-id)
  )
)

;; Vote on a proposal
(define-public (vote (proposal-id uint) (vote-for bool))
  (let (
    (caller tx-sender)
    (validator-data (unwrap! (map-get? validators { validator: caller }) ERR-NOT-AUTHORIZED))
    (proposal-data (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR-PROPOSAL-NOT-FOUND))
    (voting-power (get stake validator-data))
  )
    ;; Verify caller is an active validator
    (asserts! (get is-active validator-data) ERR-NOT-AUTHORIZED)

    ;; Check voting period is still active
    (asserts! (<= block-height (get voting-end-height proposal-data)) ERR-VOTING-PERIOD-ENDED)

    ;; Check if already voted
    (asserts! (is-none (map-get? votes { proposal-id: proposal-id, voter: caller })) ERR-ALREADY-VOTED)

    ;; Record vote
    (map-set votes
      { proposal-id: proposal-id, voter: caller }
      {
        vote: vote-for,
        voting-power: voting-power,
        voted-at: block-height
      }
    )

    ;; Update proposal vote counts
    (if vote-for
      (map-set proposals
        { proposal-id: proposal-id }
        (merge proposal-data { votes-for: (+ (get votes-for proposal-data) voting-power) })
      )
      (map-set proposals
        { proposal-id: proposal-id }
        (merge proposal-data { votes-against: (+ (get votes-against proposal-data) voting-power) })
      )
    )

    (ok true)
  )
)

;; Execute a proposal after voting period ends
(define-public (execute-proposal (proposal-id uint))
  (let (
    (proposal-data (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR-PROPOSAL-NOT-FOUND))
    (votes-for (get votes-for proposal-data))
    (total-voting-power (get total-voting-power proposal-data))
    (consensus-votes-needed (/ (* total-voting-power CONSENSUS-THRESHOLD) u100))
  )
    ;; Check voting period has ended
    (asserts! (> block-height (get voting-end-height proposal-data)) ERR-VOTING-PERIOD-ENDED)

    ;; Check proposal hasn't been executed
    (asserts! (not (get executed proposal-data)) ERR-PROPOSAL-NOT-EXECUTABLE)

    ;; Check consensus threshold is met
    (asserts! (>= votes-for consensus-votes-needed) ERR-PROPOSAL-NOT-EXECUTABLE)

    ;; Mark as executed
    (map-set proposals
      { proposal-id: proposal-id }
      (merge proposal-data { executed: true })
    )

    ;; Execute proposal based on type
    (if (is-eq (get proposal-type proposal-data) PROPOSAL-TYPE-SLASHING)
      (execute-slashing (unwrap! (get target proposal-data) ERR-INVALID-PROPOSAL))
      (ok true) ;; Governance proposals are informational by default
    )
  )
)

;; read only functions

;; Get validator information
(define-read-only (get-validator (validator principal))
  (map-get? validators { validator: validator })
)

;; Get proposal information
(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals { proposal-id: proposal-id })
)

;; Get vote information
(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? votes { proposal-id: proposal-id, voter: voter })
)

;; Check if proposal has reached consensus
(define-read-only (has-consensus (proposal-id uint))
  (match (map-get? proposals { proposal-id: proposal-id })
    proposal-data
    (let (
      (votes-for (get votes-for proposal-data))
      (total-voting-power (get total-voting-power proposal-data))
      (consensus-votes-needed (/ (* total-voting-power CONSENSUS-THRESHOLD) u100))
    )
      (>= votes-for consensus-votes-needed)
    )
    false
  )
)

;; Get total number of proposals
(define-read-only (get-proposal-count)
  (var-get proposal-nonce)
)

;; Get total validator stake
(define-read-only (get-total-validator-stake)
  (var-get total-validator-stake)
)

;; private functions

;; Execute slashing on a validator
(define-private (execute-slashing (target principal))
  (match (map-get? validators { validator: target })
    validator-data
    (let (
      (stake (get stake validator-data))
    )
      ;; Deactivate validator
      (map-set validators
        { validator: target }
        (merge validator-data { is-active: false })
      )

      ;; Reduce total stake
      (var-set total-validator-stake (- (var-get total-validator-stake) stake))

      ;; In a real implementation, you would slash/redistribute the stake
      ;; For now, we just mark as inactive
      (ok true)
    )
    ERR-VALIDATOR-NOT-FOUND
  )
)
