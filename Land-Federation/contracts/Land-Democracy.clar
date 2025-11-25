;; Decentralized Community Land Trust Smart Contract
;; A blockchain-based collective land ownership and governance platform
;; Enables tokenized share ownership, democratic proposal voting, and transparent land allocation
;; Members acquire shares to gain voting power and apply for land usage rights

;; Access control error codes
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-MINIMUM-SHARES-NOT-MET (err u109))

;; Operation validation error codes
(define-constant ERR-INSUFFICIENT-BALANCE (err u101))
(define-constant ERR-INVALID-AMOUNT (err u107))
(define-constant ERR-INVALID-TIME-PERIOD (err u111))
(define-constant ERR-INVALID-PARAMETERS (err u112))
(define-constant ERR-OPERATION-FAILED (err u108))

;; Resource lookup error codes
(define-constant ERR-PARCEL-NOT-FOUND (err u102))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u104))

;; State conflict error codes
(define-constant ERR-PARCEL-ALREADY-REGISTERED (err u103))
(define-constant ERR-PARCEL-IN-USE (err u110))
(define-constant ERR-VOTING-PERIOD-ENDED (err u105))
(define-constant ERR-DUPLICATE-VOTE (err u106))

;; Core system configuration
(define-constant admin-principal tx-sender)
(define-constant min-shares-for-governance u100)
(define-constant proposal-voting-duration u144)
(define-constant max-share-supply u1000000)

;; Global state variables
(define-data-var total-shares-issued uint u0)
(define-data-var next-parcel-id uint u1)
(define-data-var next-proposal-id uint u1)
(define-data-var governance-enabled bool true)

;; Land parcel registry with comprehensive property details
(define-map parcels
    uint
    {
        location: (string-ascii 100),
        area-sqm: uint,
        use-type: (string-ascii 50),
        is-occupied: bool,
        occupant: (optional principal),
        lease-end-height: (optional uint)
    }
)

;; Member share ownership and governance power tracking
(define-map share-balances principal uint)
(define-map voting-power principal uint)

;; Governance proposal registry
(define-map proposals
    uint
    {
        title: (string-ascii 100),
        description: (string-ascii 500),
        proposer: principal,
        votes-for: uint,
        votes-against: uint,
        created-at-height: uint,
        deadline-height: uint,
        executed: bool
    }
)

;; Vote tracking to prevent duplicate voting
(define-map vote-records {proposal-id: uint, voter: principal} bool)

;; Land usage requests and approval status
(define-map usage-requests
    {parcel-id: uint, requester: principal}
    {
        requested-at-height: uint,
        duration-blocks: uint,
        purpose: (string-ascii 200),
        approved: bool
    }
)

;; Validates that text input has content within acceptable length
(define-private (is-valid-text (text (string-ascii 500)))
    (and (> (len text) u0) (<= (len text) u500))
)

;; Validates location string meets format requirements
(define-private (is-valid-location (location (string-ascii 100)))
    (and (> (len location) u0) (<= (len location) u100))
)

;; Validates land use category string
(define-private (is-valid-use-type (use-type (string-ascii 50)))
    (and (> (len use-type) u0) (<= (len use-type) u50))
)

;; Validates purpose description meets requirements
(define-private (is-valid-purpose (purpose (string-ascii 200)))
    (and (> (len purpose) u0) (<= (len purpose) u200))
)

;; Validates proposal title format
(define-private (is-valid-title (title (string-ascii 100)))
    (and (> (len title) u0) (<= (len title) u100))
)

;; Validates proposal description format
(define-private (is-valid-description (desc (string-ascii 500)))
    (and (> (len desc) u0) (<= (len desc) u500))
)

;; Ensures principal address is valid and not a burn address
(define-private (is-valid-principal (address principal))
    (not (is-eq address 'SP000000000000000000002Q6VF78))
)

;; Enables members to purchase ownership shares in the land trust
;; Shares represent fractional ownership and confer voting rights
;; share-count: number of shares to acquire
;; Returns: quantity of shares successfully acquired
(define-public (purchase-shares (share-count uint))
    (let (
        (current-balance (default-to u0 (map-get? share-balances tx-sender)))
        (new-total (+ (var-get total-shares-issued) share-count))
    )
        ;; Validate purchase parameters
        (asserts! (> share-count u0) ERR-INVALID-AMOUNT)
        (asserts! (<= new-total max-share-supply) ERR-INSUFFICIENT-BALANCE)
        
        ;; Update member's share balance
        (map-set share-balances tx-sender (+ current-balance share-count))
        
        ;; Update total shares in circulation
        (var-set total-shares-issued new-total)
        
        ;; Grant equivalent voting power
        (map-set voting-power tx-sender (+ current-balance share-count))
        
        (ok share-count)
    )
)

;; Facilitates share transfers between trust members
;; recipient: address receiving the shares
;; share-count: number of shares to transfer
;; Returns: success confirmation
(define-public (transfer-shares (recipient principal) (share-count uint))
    (let (
        (sender-balance (default-to u0 (map-get? share-balances tx-sender)))
        (recipient-balance (default-to u0 (map-get? share-balances recipient)))
    )
        ;; Validate transfer parameters
        (asserts! (is-valid-principal recipient) ERR-INVALID-PARAMETERS)
        (asserts! (> share-count u0) ERR-INVALID-AMOUNT)
        (asserts! (not (is-eq tx-sender recipient)) ERR-INVALID-PARAMETERS)
        
        ;; Ensure sender has sufficient shares
        (asserts! (>= sender-balance share-count) ERR-INSUFFICIENT-BALANCE)
        
        ;; Deduct from sender
        (map-set share-balances tx-sender (- sender-balance share-count))
        (map-set voting-power tx-sender (- sender-balance share-count))
        
        ;; Add to recipient
        (map-set share-balances recipient (+ recipient-balance share-count))
        (map-set voting-power recipient (+ recipient-balance share-count))
        
        (ok true)
    )
)

;; Registers a new land parcel into the trust's registry
;; Admin-only function to maintain data integrity
;; location-desc: geographic location description
;; size: parcel area in square meters
;; category: designated use category
;; Returns: unique parcel identifier
(define-public (add-land-parcel (location-desc (string-ascii 100)) (size uint) (category (string-ascii 50)))
    (let (
        (parcel-id (var-get next-parcel-id))
    )
        ;; Restrict to admin only
        (asserts! (is-eq tx-sender admin-principal) ERR-UNAUTHORIZED-ACCESS)
        
        ;; Validate parcel data
        (asserts! (is-valid-location location-desc) ERR-INVALID-PARAMETERS)
        (asserts! (is-valid-use-type category) ERR-INVALID-PARAMETERS)
        (asserts! (> size u0) ERR-INVALID-AMOUNT)
        
        ;; Register parcel
        (map-set parcels parcel-id {
            location: location-desc,
            area-sqm: size,
            use-type: category,
            is-occupied: false,
            occupant: none,
            lease-end-height: none
        })
        
        ;; Increment parcel counter
        (var-set next-parcel-id (+ parcel-id u1))
        
        (ok parcel-id)
    )
)

;; Submits a request to use a specific land parcel
;; Requires minimum share ownership to ensure member commitment
;; parcel-id: identifier of the requested parcel
;; duration: requested usage period in blocks
;; intended-use: description of planned usage
;; Returns: submission confirmation
(define-public (request-land-usage (parcel-id uint) (duration uint) (intended-use (string-ascii 200)))
    (let (
        (requester-shares (default-to u0 (map-get? share-balances tx-sender)))
        (parcel-info (unwrap! (map-get? parcels parcel-id) ERR-PARCEL-NOT-FOUND))
    )
        ;; Validate request parameters
        (asserts! (> parcel-id u0) ERR-INVALID-PARAMETERS)
        (asserts! (is-valid-purpose intended-use) ERR-INVALID-PARAMETERS)
        (asserts! (> duration u0) ERR-INVALID-TIME-PERIOD)
        
        ;; Verify requester meets share requirements
        (asserts! (>= requester-shares min-shares-for-governance) ERR-MINIMUM-SHARES-NOT-MET)
        
        ;; Ensure parcel is available
        (asserts! (not (get is-occupied parcel-info)) ERR-PARCEL-IN-USE)
        
        ;; Record usage request
        (map-set usage-requests {parcel-id: parcel-id, requester: tx-sender} {
            requested-at-height: block-height,
            duration-blocks: duration,
            purpose: intended-use,
            approved: false
        })
        
        (ok true)
    )
)

;; Approves a pending land usage request
;; Admin reviews and grants usage rights
;; parcel-id: identifier of the parcel
;; requester: address of the requesting member
;; Returns: approval confirmation
(define-public (approve-land-request (parcel-id uint) (requester principal))
    (let (
        (request-info (unwrap! (map-get? usage-requests {parcel-id: parcel-id, requester: requester}) ERR-PROPOSAL-NOT-FOUND))
        (parcel-info (unwrap! (map-get? parcels parcel-id) ERR-PARCEL-NOT-FOUND))
        (lease-end (+ block-height (get duration-blocks request-info)))
    )
        ;; Restrict to admin
        (asserts! (is-eq tx-sender admin-principal) ERR-UNAUTHORIZED-ACCESS)
        
        ;; Validate parameters
        (asserts! (is-valid-principal requester) ERR-INVALID-PARAMETERS)
        (asserts! (> parcel-id u0) ERR-INVALID-PARAMETERS)
        
        ;; Verify parcel availability
        (asserts! (not (get is-occupied parcel-info)) ERR-PARCEL-IN-USE)
        
        ;; Assign parcel to requester
        (map-set parcels parcel-id (merge parcel-info {
            is-occupied: true,
            occupant: (some requester),
            lease-end-height: (some lease-end)
        }))
        
        ;; Update request status
        (map-set usage-requests {parcel-id: parcel-id, requester: requester}
            (merge request-info {approved: true}))
        
        (ok true)
    )
)

;; Releases a parcel back to the available pool
;; Can be called by current occupant or admin
;; parcel-id: identifier of the parcel to release
;; Returns: release confirmation
(define-public (release-parcel (parcel-id uint))
    (let (
        (parcel-info (unwrap! (map-get? parcels parcel-id) ERR-PARCEL-NOT-FOUND))
        (occupant-address (unwrap! (get occupant parcel-info) ERR-UNAUTHORIZED-ACCESS))
        (end-height (unwrap! (get lease-end-height parcel-info) ERR-UNAUTHORIZED-ACCESS))
    )
        ;; Validate parcel identifier
        (asserts! (> parcel-id u0) ERR-INVALID-PARAMETERS)
        
        ;; Verify authorization
        (asserts! (or (is-eq tx-sender occupant-address) (is-eq tx-sender admin-principal)) ERR-UNAUTHORIZED-ACCESS)
        
        ;; Clear occupancy data
        (map-set parcels parcel-id (merge parcel-info {
            is-occupied: false,
            occupant: none,
            lease-end-height: none
        }))
        
        (ok true)
    )
)

;; Creates a new governance proposal for community voting
;; Requires minimum shares to prevent spam
;; proposal-title: brief title for the proposal
;; proposal-desc: detailed description
;; Returns: unique proposal identifier
(define-public (create-proposal (proposal-title (string-ascii 100)) (proposal-desc (string-ascii 500)))
    (let (
        (proposal-id (var-get next-proposal-id))
        (proposer-shares (default-to u0 (map-get? share-balances tx-sender)))
    )
        ;; Verify governance is active
        (asserts! (var-get governance-enabled) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (>= proposer-shares min-shares-for-governance) ERR-MINIMUM-SHARES-NOT-MET)
        
        ;; Validate proposal content
        (asserts! (is-valid-title proposal-title) ERR-INVALID-PARAMETERS)
        (asserts! (is-valid-description proposal-desc) ERR-INVALID-PARAMETERS)
        
        ;; Create proposal record
        (map-set proposals proposal-id {
            title: proposal-title,
            description: proposal-desc,
            proposer: tx-sender,
            votes-for: u0,
            votes-against: u0,
            created-at-height: block-height,
            deadline-height: (+ block-height proposal-voting-duration),
            executed: false
        })
        
        ;; Increment proposal counter
        (var-set next-proposal-id (+ proposal-id u1))
        
        (ok proposal-id)
    )
)

;; Records a member's vote on an active proposal
;; Voting power is weighted by share ownership
;; proposal-id: identifier of the proposal
;; vote-for: true to support, false to oppose
;; Returns: vote recording confirmation
(define-public (vote-on-proposal (proposal-id uint) (vote-for bool))
    (let (
        (proposal-info (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
        (voter-power (default-to u0 (map-get? voting-power tx-sender)))
        (vote-key {proposal-id: proposal-id, voter: tx-sender})
    )
        ;; Validate proposal identifier
        (asserts! (> proposal-id u0) ERR-INVALID-PARAMETERS)
        
        ;; Prevent duplicate voting
        (asserts! (is-none (map-get? vote-records vote-key)) ERR-DUPLICATE-VOTE)
        (asserts! (>= voter-power min-shares-for-governance) ERR-MINIMUM-SHARES-NOT-MET)
        
        ;; Verify voting period is active
        (asserts! (< block-height (get deadline-height proposal-info)) ERR-VOTING-PERIOD-ENDED)
        
        ;; Record vote
        (map-set vote-records vote-key true)
        
        ;; Apply weighted vote
        (if vote-for
            (map-set proposals proposal-id (merge proposal-info {
                votes-for: (+ (get votes-for proposal-info) voter-power)
            }))
            (map-set proposals proposal-id (merge proposal-info {
                votes-against: (+ (get votes-against proposal-info) voter-power)
            }))
        )
        
        (ok true)
    )
)

;; Retrieves share balance for a specific member
;; member: address to query
;; Returns: number of shares owned
(define-read-only (get-share-balance (member principal))
    (default-to u0 (map-get? share-balances member))
)

;; Retrieves voting power for a specific member
;; member: address to query
;; Returns: weighted voting power
(define-read-only (get-voting-power (member principal))
    (default-to u0 (map-get? voting-power member))
)

;; Retrieves complete information for a land parcel
;; parcel-id: identifier of the parcel
;; Returns: parcel details including occupancy status
(define-read-only (get-parcel-info (parcel-id uint))
    (map-get? parcels parcel-id)
)

;; Retrieves complete information for a proposal
;; proposal-id: identifier of the proposal
;; Returns: proposal details including vote counts
(define-read-only (get-proposal-info (proposal-id uint))
    (map-get? proposals proposal-id)
)

;; Checks if a member has voted on a proposal
;; proposal-id: identifier of the proposal
;; member: address to check
;; Returns: true if voted, false otherwise
(define-read-only (has-voted (proposal-id uint) (member principal))
    (is-some (map-get? vote-records {proposal-id: proposal-id, voter: member}))
)

;; Retrieves usage request details
;; parcel-id: identifier of the parcel
;; requester: address of the requester
;; Returns: request information and approval status
(define-read-only (get-usage-request (parcel-id uint) (requester principal))
    (map-get? usage-requests {parcel-id: parcel-id, requester: requester})
)

;; Retrieves total shares currently issued
;; Returns: count of all shares in circulation
(define-read-only (get-total-shares)
    (var-get total-shares-issued)
)

;; Calculates remaining shares available for purchase
;; Returns: number of shares still available
(define-read-only (get-available-shares)
    (- max-share-supply (var-get total-shares-issued))
)

;; Checks if a parcel is available for usage requests
;; parcel-id: identifier of the parcel
;; Returns: true if available, false if occupied
(define-read-only (is-parcel-available (parcel-id uint))
    (match (map-get? parcels parcel-id)
        parcel-info (not (get is-occupied parcel-info))
        false
    )
)

;; Toggles governance system on or off
;; Admin can enable or disable proposal creation and voting
;; Returns: new governance status
(define-public (toggle-governance)
    (begin
        (asserts! (is-eq tx-sender admin-principal) ERR-UNAUTHORIZED-ACCESS)
        (var-set governance-enabled (not (var-get governance-enabled)))
        (ok (var-get governance-enabled))
    )
)