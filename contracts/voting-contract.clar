;; Voting Contract
;; Manages the voting process for village elections
;; Handles voter registration, vote casting, and result tallying

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-ELECTION-NOT-FOUND (err u404))
(define-constant ERR-VOTER-NOT-REGISTERED (err u403))
(define-constant ERR-ALREADY-VOTED (err u409))
(define-constant ERR-VOTING-NOT-ACTIVE (err u402))
(define-constant ERR-INVALID-CANDIDATE (err u411))
(define-constant ERR-VOTER-ALREADY-REGISTERED (err u410))
(define-constant ERR-REGISTRATION-CLOSED (err u405))
(define-constant ERR-INVALID-ELECTION-STATE (err u412))
(define-constant ERR-VOTING-ENDED (err u406))
(define-constant ERR-INVALID-VOTER (err u413))

;; Voting status constants
(define-constant VOTE-STATUS-PENDING u0)
(define-constant VOTE-STATUS-CAST u1)
(define-constant VOTE-STATUS-COUNTED u2)

;; Data structures
;; Voter registration information
(define-map registered-voters
  { election-id: uint, voter: principal }
  {
    name: (string-ascii 50),
    registered-at: uint,
    eligible: bool,
    has-voted: bool
  }
)

;; Vote records (anonymous voting)
(define-map votes
  { election-id: uint, vote-id: uint }
  {
    candidate-id: uint,
    cast-at: uint,
    status: uint,
    vote-hash: (buff 32)
  }
)

;; Vote tallies by candidate
(define-map vote-tallies
  { election-id: uint, candidate-id: uint }
  { total-votes: uint }
)

;; Election vote statistics
(define-map election-stats
  { election-id: uint }
  {
    total-registered-voters: uint,
    total-votes-cast: uint,
    voting-started-at: uint,
    voting-ended-at: uint,
    results-finalized: bool
  }
)

;; Vote counter for generating unique vote IDs
(define-map vote-counters
  { election-id: uint }
  { next-vote-id: uint }
)

;; Election admin permissions (mirrors election-manager)
(define-map election-admins
  { election-id: uint, admin: principal }
  { authorized: bool }
)

;; Helper functions

;; Get current block height as timestamp
(define-private (get-current-time)
  stacks-block-height
)

;; Check if caller is election admin
(define-private (is-election-admin (election-id uint) (caller principal))
  (or 
    (is-eq caller CONTRACT-OWNER)
    (default-to false 
      (get authorized (map-get? election-admins { election-id: election-id, admin: caller }))
    )
  )
)

;; Generate vote hash for privacy
(define-private (generate-vote-hash (election-id uint) (candidate-id uint) (voter principal) (timestamp uint))
  (hash160 (concat 
    (concat (unwrap-panic (to-consensus-buff? election-id)) (unwrap-panic (to-consensus-buff? candidate-id)))
    (concat (unwrap-panic (to-consensus-buff? voter)) (unwrap-panic (to-consensus-buff? timestamp)))
  ))
)

;; Get next vote ID for election
(define-private (get-next-vote-id (election-id uint))
  (match (map-get? vote-counters { election-id: election-id })
    counter-data (get next-vote-id counter-data)
    u1
  )
)

;; Increment vote counter
(define-private (increment-vote-counter (election-id uint))
  (let ((current-count (get-next-vote-id election-id)))
    (map-set vote-counters
      { election-id: election-id }
      { next-vote-id: (+ current-count u1) }
    )
    current-count
  )
)

;; Public functions

;; Register voter for an election (admin only)
(define-public (register-voter 
    (election-id uint) 
    (voter principal) 
    (name (string-ascii 50))
  )
  (let ((current-time (get-current-time)))
    ;; Check admin permissions
    (asserts! (is-election-admin election-id tx-sender) ERR-UNAUTHORIZED)
    
    ;; Check if voter is not already registered
    (asserts! (is-none (map-get? registered-voters { election-id: election-id, voter: voter }))
              ERR-VOTER-ALREADY-REGISTERED)
    
    ;; Register the voter
    (map-set registered-voters
      { election-id: election-id, voter: voter }
      {
        name: name,
        registered-at: current-time,
        eligible: true,
        has-voted: false
      }
    )
    
    ;; Update election statistics
    (match (map-get? election-stats { election-id: election-id })
      stats-data 
        (map-set election-stats
          { election-id: election-id }
          (merge stats-data { total-registered-voters: (+ (get total-registered-voters stats-data) u1) })
        )
      ;; Initialize if first voter
      (map-set election-stats
        { election-id: election-id }
        {
          total-registered-voters: u1,
          total-votes-cast: u0,
          voting-started-at: u0,
          voting-ended-at: u0,
          results-finalized: false
        }
      )
    )
    
    (ok true)
  )
)

;; Cast vote for a candidate
(define-public (cast-vote (election-id uint) (candidate-id uint))
  (let 
    (
      (current-time (get-current-time))
      (voter-data (unwrap! (map-get? registered-voters { election-id: election-id, voter: tx-sender })
                           ERR-VOTER-NOT-REGISTERED))
      (vote-id (increment-vote-counter election-id))
      (vote-hash (generate-vote-hash election-id candidate-id tx-sender current-time))
    )
    ;; Check if voter is eligible
    (asserts! (get eligible voter-data) ERR-INVALID-VOTER)
    
    ;; Check if voter hasn't already voted
    (asserts! (not (get has-voted voter-data)) ERR-ALREADY-VOTED)
    
    ;; Validate candidate exists (simplified check)
    (asserts! (> candidate-id u0) ERR-INVALID-CANDIDATE)
    
    ;; Record the vote anonymously
    (map-set votes
      { election-id: election-id, vote-id: vote-id }
      {
        candidate-id: candidate-id,
        cast-at: current-time,
        status: VOTE-STATUS-CAST,
        vote-hash: vote-hash
      }
    )
    
    ;; Mark voter as having voted
    (map-set registered-voters
      { election-id: election-id, voter: tx-sender }
      (merge voter-data { has-voted: true })
    )
    
    ;; Update vote tally
    (match (map-get? vote-tallies { election-id: election-id, candidate-id: candidate-id })
      tally-data 
        (map-set vote-tallies
          { election-id: election-id, candidate-id: candidate-id }
          { total-votes: (+ (get total-votes tally-data) u1) }
        )
      ;; Initialize tally if first vote for candidate
      (map-set vote-tallies
        { election-id: election-id, candidate-id: candidate-id }
        { total-votes: u1 }
      )
    )
    
    ;; Update election statistics
    (match (map-get? election-stats { election-id: election-id })
      stats-data 
        (begin
          (map-set election-stats
            { election-id: election-id }
            (merge stats-data { 
              total-votes-cast: (+ (get total-votes-cast stats-data) u1),
              voting-started-at: (if (is-eq (get voting-started-at stats-data) u0) 
                                     current-time 
                                     (get voting-started-at stats-data))
            })
          )
          true
        )
      true
    )
    
    (ok vote-id)
  )
)

;; Batch register multiple voters (admin only)
(define-public (batch-register-voters 
    (election-id uint) 
    (voters (list 20 { voter: principal, name: (string-ascii 50) }))
  )
  (let ((current-time (get-current-time)))
    ;; Check admin permissions
    (asserts! (is-election-admin election-id tx-sender) ERR-UNAUTHORIZED)
    
    ;; Register all voters in the list
    (fold register-single-voter voters (ok true))
  )
)

;; Helper function for batch registration
(define-private (register-single-voter 
    (voter-info { voter: principal, name: (string-ascii 50) }) 
    (previous-result (response bool uint))
  )
  (match previous-result
    success (register-voter u1 (get voter voter-info) (get name voter-info))
    error (err error)
  )
)

;; Finalize election results (admin only)
(define-public (finalize-results (election-id uint))
  (let 
    (
      (current-time (get-current-time))
      (stats-data (unwrap! (map-get? election-stats { election-id: election-id })
                           ERR-ELECTION-NOT-FOUND))
    )
    ;; Check admin permissions
    (asserts! (is-election-admin election-id tx-sender) ERR-UNAUTHORIZED)
    
    ;; Check if results are not already finalized
    (asserts! (not (get results-finalized stats-data)) ERR-INVALID-ELECTION-STATE)
    
    ;; Mark results as finalized
    (map-set election-stats
      { election-id: election-id }
      (merge stats-data { 
        results-finalized: true,
        voting-ended-at: current-time
      })
    )
    
    (ok true)
  )
)

;; Add election admin (only contract owner initially)
(define-public (add-election-admin (election-id uint) (new-admin principal))
  (begin
    ;; Check if caller is authorized
    (asserts! (is-election-admin election-id tx-sender) ERR-UNAUTHORIZED)
    
    ;; Add new admin
    (map-set election-admins
      { election-id: election-id, admin: new-admin }
      { authorized: true }
    )
    
    (ok true)
  )
)

;; Read-only functions

;; Check if voter is registered
(define-read-only (is-voter-registered (election-id uint) (voter principal))
  (is-some (map-get? registered-voters { election-id: election-id, voter: voter }))
)

;; Check if voter has voted
(define-read-only (has-voter-voted (election-id uint) (voter principal))
  (match (map-get? registered-voters { election-id: election-id, voter: voter })
    voter-data (get has-voted voter-data)
    false
  )
)

;; Get vote tally for a candidate
(define-read-only (get-candidate-votes (election-id uint) (candidate-id uint))
  (match (map-get? vote-tallies { election-id: election-id, candidate-id: candidate-id })
    tally-data (some (get total-votes tally-data))
    (some u0)
  )
)

;; Get election voting statistics
(define-read-only (get-election-stats (election-id uint))
  (map-get? election-stats { election-id: election-id })
)

;; Get voter information (without revealing vote)
(define-read-only (get-voter-info (election-id uint) (voter principal))
  (map-get? registered-voters { election-id: election-id, voter: voter })
)

;; Check if results are finalized
(define-read-only (are-results-finalized (election-id uint))
  (match (map-get? election-stats { election-id: election-id })
    stats-data (get results-finalized stats-data)
    false
  )
)

;; Get total votes cast
(define-read-only (get-total-votes (election-id uint))
  (match (map-get? election-stats { election-id: election-id })
    stats-data (some (get total-votes-cast stats-data))
    (some u0)
  )
)

;; Check admin status
(define-read-only (is-admin (election-id uint) (address principal))
  (is-election-admin election-id address)
)

;; Get vote turnout percentage (scaled by 100)
(define-read-only (get-turnout-percentage (election-id uint))
  (match (map-get? election-stats { election-id: election-id })
    stats-data 
      (let 
        (
          (registered (get total-registered-voters stats-data))
          (votes-cast (get total-votes-cast stats-data))
        )
        (if (> registered u0)
          (some (/ (* votes-cast u100) registered))
          (some u0)
        )
      )
    none
  )
)
