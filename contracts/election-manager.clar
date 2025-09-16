;; Election Manager Contract
;; Handles the core election lifecycle for village elections
;; Manages election creation, candidate registration, and election state

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-ELECTION-NOT-FOUND (err u404))
(define-constant ERR-ELECTION-ALREADY-EXISTS (err u409))
(define-constant ERR-INVALID-PERIOD (err u400))
(define-constant ERR-REGISTRATION-CLOSED (err u403))
(define-constant ERR-ELECTION-NOT-ACTIVE (err u402))
(define-constant ERR-CANDIDATE-EXISTS (err u410))
(define-constant ERR-INVALID-CANDIDATE (err u411))
(define-constant ERR-VOTING-ENDED (err u405))
(define-constant ERR-VOTING-NOT-ENDED (err u406))

;; Election status constants
(define-constant STATUS-REGISTRATION u1)
(define-constant STATUS-VOTING u2)
(define-constant STATUS-ENDED u3)

;; Data structures
;; Election information
(define-map elections 
  { election-id: uint }
  {
    title: (string-ascii 100),
    description: (string-ascii 500),
    admin: principal,
    registration-start: uint,
    registration-end: uint,
    voting-start: uint,
    voting-end: uint,
    status: uint,
    total-candidates: uint,
    created-at: uint
  }
)

;; Candidate information
(define-map candidates
  { election-id: uint, candidate-id: uint }
  {
    name: (string-ascii 50),
    description: (string-ascii 200),
    wallet: principal,
    votes: uint,
    registered-at: uint
  }
)

;; Admin permissions for elections
(define-map election-admins
  { election-id: uint, admin: principal }
  { authorized: bool }
)

;; Election counter
(define-data-var next-election-id uint u1)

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

;; Validate election time periods
(define-private (validate-election-periods 
    (reg-start uint) (reg-end uint) 
    (vote-start uint) (vote-end uint))
  (and 
    (> reg-end reg-start)
    (>= vote-start reg-end)
    (> vote-end vote-start)
    (> reg-start (get-current-time))
  )
)

;; Get election status based on current time
(define-private (get-election-status 
    (reg-start uint) (reg-end uint) 
    (vote-start uint) (vote-end uint))
  (let ((current-time (get-current-time)))
    (if (and (>= current-time reg-start) (< current-time reg-end))
      STATUS-REGISTRATION
      (if (and (>= current-time vote-start) (< current-time vote-end))
        STATUS-VOTING
        STATUS-ENDED
      )
    )
  )
)

;; Public functions

;; Create a new election
(define-public (create-election
    (title (string-ascii 100))
    (description (string-ascii 500))
    (registration-start uint)
    (registration-end uint)
    (voting-start uint)
    (voting-end uint)
  )
  (let 
    (
      (election-id (var-get next-election-id))
      (current-time (get-current-time))
    )
    ;; Validate input parameters
    (asserts! (validate-election-periods registration-start registration-end voting-start voting-end)
              ERR-INVALID-PERIOD)
    
    ;; Check if election with same ID exists (shouldn't happen with auto-increment)
    (asserts! (is-none (map-get? elections { election-id: election-id }))
              ERR-ELECTION-ALREADY-EXISTS)
    
    ;; Store election data
    (map-set elections
      { election-id: election-id }
      {
        title: title,
        description: description,
        admin: tx-sender,
        registration-start: registration-start,
        registration-end: registration-end,
        voting-start: voting-start,
        voting-end: voting-end,
        status: (get-election-status registration-start registration-end voting-start voting-end),
        total-candidates: u0,
        created-at: current-time
      }
    )
    
    ;; Set admin permissions
    (map-set election-admins
      { election-id: election-id, admin: tx-sender }
      { authorized: true }
    )
    
    ;; Increment election counter
    (var-set next-election-id (+ election-id u1))
    
    (ok election-id)
  )
)

;; Register a candidate for an election
(define-public (register-candidate
    (election-id uint)
    (name (string-ascii 50))
    (description (string-ascii 200))
  )
  (let 
    (
      (election-data (unwrap! (map-get? elections { election-id: election-id }) 
                              ERR-ELECTION-NOT-FOUND))
      (current-time (get-current-time))
      (candidate-id (+ (get total-candidates election-data) u1))
    )
    ;; Check if registration period is active
    (asserts! (and 
                (>= current-time (get registration-start election-data))
                (< current-time (get registration-end election-data))
              )
              ERR-REGISTRATION-CLOSED)
    
    ;; Check if candidate slot is available
    (asserts! (is-none (map-get? candidates { election-id: election-id, candidate-id: candidate-id }))
              ERR-CANDIDATE-EXISTS)
    
    ;; Register the candidate
    (map-set candidates
      { election-id: election-id, candidate-id: candidate-id }
      {
        name: name,
        description: description,
        wallet: tx-sender,
        votes: u0,
        registered-at: current-time
      }
    )
    
    ;; Update election candidate count
    (map-set elections
      { election-id: election-id }
      (merge election-data { total-candidates: candidate-id })
    )
    
    (ok candidate-id)
  )
)

;; Add admin to election (only current admin or contract owner)
(define-public (add-election-admin (election-id uint) (new-admin principal))
  (begin
    ;; Check if caller is authorized
    (asserts! (is-election-admin election-id tx-sender) ERR-UNAUTHORIZED)
    
    ;; Check if election exists
    (asserts! (is-some (map-get? elections { election-id: election-id }))
              ERR-ELECTION-NOT-FOUND)
    
    ;; Add new admin
    (map-set election-admins
      { election-id: election-id, admin: new-admin }
      { authorized: true }
    )
    
    (ok true)
  )
)

;; Update election status manually (admin only)
(define-public (update-election-status (election-id uint) (new-status uint))
  (let 
    (
      (election-data (unwrap! (map-get? elections { election-id: election-id }) 
                              ERR-ELECTION-NOT-FOUND))
    )
    ;; Check admin permissions
    (asserts! (is-election-admin election-id tx-sender) ERR-UNAUTHORIZED)
    
    ;; Validate status
    (asserts! (or (is-eq new-status STATUS-REGISTRATION)
                  (is-eq new-status STATUS-VOTING)
                  (is-eq new-status STATUS-ENDED))
              ERR-INVALID-PERIOD)
    
    ;; Update election status
    (map-set elections
      { election-id: election-id }
      (merge election-data { status: new-status })
    )
    
    (ok true)
  )
)

;; Read-only functions

;; Get election information
(define-read-only (get-election (election-id uint))
  (map-get? elections { election-id: election-id })
)

;; Get candidate information
(define-read-only (get-candidate (election-id uint) (candidate-id uint))
  (map-get? candidates { election-id: election-id, candidate-id: candidate-id })
)

;; Get next election ID
(define-read-only (get-next-election-id)
  (var-get next-election-id)
)

;; Check if address is election admin
(define-read-only (is-admin (election-id uint) (address principal))
  (is-election-admin election-id address)
)

;; Get current election status
(define-read-only (get-current-election-status (election-id uint))
  (match (map-get? elections { election-id: election-id })
    election-data (some (get-election-status 
                          (get registration-start election-data)
                          (get registration-end election-data)
                          (get voting-start election-data)
                          (get voting-end election-data)))
    none
  )
)

;; Get all candidates for an election (returns candidate count)
(define-read-only (get-candidate-count (election-id uint))
  (match (map-get? elections { election-id: election-id })
    election-data (some (get total-candidates election-data))
    none
  )
)

