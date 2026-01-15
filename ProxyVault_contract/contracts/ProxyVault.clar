;; title: ProxyVault
;; version: 1.0.0
;; summary: Digital proxy voting protocol for corporate governance
;; description: Enables annual meeting participation and corporate resolution voting
;;              through permissioned token delegation and vote escrow mechanics

;; ============================================
;; TRAITS
;; ============================================

;; ============================================
;; TOKEN DEFINITIONS
;; ============================================

;; Governance token for voting power
(define-fungible-token governance-token)

;; ============================================
;; CONSTANTS
;; ============================================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-MEETING-NOT-FOUND (err u101))
(define-constant ERR-RESOLUTION-NOT-FOUND (err u102))
(define-constant ERR-ALREADY-VOTED (err u103))
(define-constant ERR-VOTING-CLOSED (err u104))
(define-constant ERR-INSUFFICIENT-TOKENS (err u105))
(define-constant ERR-INVALID-DELEGATE (err u106))
(define-constant ERR-SELF-DELEGATION (err u107))
(define-constant ERR-TOKENS-ESCROWED (err u108))
(define-constant ERR-NO-ESCROW-FOUND (err u109))
(define-constant ERR-ESCROW-LOCKED (err u110))
(define-constant ERR-MEETING-EXISTS (err u111))
(define-constant ERR-RESOLUTION-EXISTS (err u112))
(define-constant ERR-INVALID-VOTE (err u113))
(define-constant ERR-NOT-PERMISSIONED (err u114))
(define-constant ERR-ALREADY-DELEGATED (err u115))
(define-constant ERR-MEETING-NOT-ACTIVE (err u116))

;; Vote options
(define-constant VOTE-FOR u1)
(define-constant VOTE-AGAINST u2)
(define-constant VOTE-ABSTAIN u3)

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; ============================================
;; DATA VARIABLES
;; ============================================

;; Counter for meetings
(define-data-var meeting-nonce uint u0)

;; Counter for resolutions
(define-data-var resolution-nonce uint u0)

;; Total governance tokens minted
(define-data-var total-supply uint u0)

;; ============================================
;; DATA MAPS
;; ============================================

;; Annual meeting registry
(define-map meetings
    { meeting-id: uint }
    {
        name: (string-ascii 64),
        start-block: uint,
        end-block: uint,
        quorum-threshold: uint,
        is-active: bool,
        creator: principal
    }
)

;; Corporate resolutions linked to meetings
(define-map resolutions
    { resolution-id: uint }
    {
        meeting-id: uint,
        title: (string-ascii 128),
        description: (string-ascii 256),
        votes-for: uint,
        votes-against: uint,
        votes-abstain: uint,
        total-voting-power: uint,
        is-finalized: bool
    }
)

;; Track individual votes on resolutions
(define-map votes
    { resolution-id: uint, voter: principal }
    {
        vote-option: uint,
        voting-power: uint,
        is-proxy-vote: bool,
        delegated-from: (optional principal)
    }
)

;; Token delegation registry (who delegated to whom)
(define-map delegations
    { delegator: principal }
    {
        delegate: principal,
        meeting-id: uint,
        delegated-amount: uint,
        is-active: bool
    }
)

;; Reverse lookup: delegates and their total delegated power per meeting
(define-map delegate-power
    { delegate: principal, meeting-id: uint }
    { total-delegated-power: uint }
)

;; Token escrow for vote locking
(define-map escrows
    { owner: principal, meeting-id: uint }
    {
        amount: uint,
        lock-until-block: uint,
        is-locked: bool
    }
)

;; Permissioned voters (whitelist for corporate meetings)
(define-map permissioned-voters
    { meeting-id: uint, voter: principal }
    { is-permitted: bool }
)

;; Meeting admins who can manage specific meetings
(define-map meeting-admins
    { meeting-id: uint, admin: principal }
    { is-admin: bool }
)

;; ============================================
;; PRIVATE FUNCTIONS
;; ============================================

;; Check if caller is contract owner
(define-private (is-contract-owner)
    (is-eq tx-sender CONTRACT-OWNER)
)

;; Check if meeting exists and is active
(define-private (is-meeting-active (meeting-id uint))
    (match (map-get? meetings { meeting-id: meeting-id })
        meeting (and
            (get is-active meeting)
            (>= stacks-block-height (get start-block meeting))
            (<= stacks-block-height (get end-block meeting))
        )
        false
    )
)

;; Check if voting is open for a meeting
(define-private (is-voting-open (meeting-id uint))
    (match (map-get? meetings { meeting-id: meeting-id })
        meeting (and
            (get is-active meeting)
            (>= stacks-block-height (get start-block meeting))
            (<= stacks-block-height (get end-block meeting))
        )
        false
    )
)

;; Check if principal is permitted to vote in meeting
(define-private (is-permitted-voter (meeting-id uint) (voter principal))
    (default-to false
        (get is-permitted
            (map-get? permissioned-voters { meeting-id: meeting-id, voter: voter })
        )
    )
)

;; Get voting power for a principal in a specific meeting
(define-private (get-voting-power (voter principal) (meeting-id uint))
    (let (
        (token-balance (ft-get-balance governance-token voter))
        (delegated-power (default-to { total-delegated-power: u0 }
            (map-get? delegate-power { delegate: voter, meeting-id: meeting-id })
        ))
    )
        (+ token-balance (get total-delegated-power delegated-power))
    )
)

;; ============================================
;; PUBLIC FUNCTIONS
;; ============================================

;; Mint governance tokens (only contract owner)
(define-public (mint-governance-tokens (amount uint) (recipient principal))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (var-set total-supply (+ (var-get total-supply) amount))
        (ft-mint? governance-token amount recipient)
    )
)

;; Create a new annual meeting
(define-public (create-meeting
    (name (string-ascii 64))
    (start-block uint)
    (end-block uint)
    (quorum-threshold uint)
)
    (let (
        (meeting-id (+ (var-get meeting-nonce) u1))
    )
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (asserts! (> end-block start-block) ERR-INVALID-VOTE)

        (map-set meetings
            { meeting-id: meeting-id }
            {
                name: name,
                start-block: start-block,
                end-block: end-block,
                quorum-threshold: quorum-threshold,
                is-active: true,
                creator: tx-sender
            }
        )

        (var-set meeting-nonce meeting-id)
        (ok meeting-id)
    )
)

;; Add a resolution to a meeting
(define-public (create-resolution
    (meeting-id uint)
    (title (string-ascii 128))
    (description (string-ascii 256))
)
    (let (
        (resolution-id (+ (var-get resolution-nonce) u1))
    )
        (asserts! (is-some (map-get? meetings { meeting-id: meeting-id })) ERR-MEETING-NOT-FOUND)
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)

        (map-set resolutions
            { resolution-id: resolution-id }
            {
                meeting-id: meeting-id,
                title: title,
                description: description,
                votes-for: u0,
                votes-against: u0,
                votes-abstain: u0,
                total-voting-power: u0,
                is-finalized: false
            }
        )

        (var-set resolution-nonce resolution-id)
        (ok resolution-id)
    )
)

;; Add a permissioned voter to a meeting
(define-public (add-permissioned-voter (meeting-id uint) (voter principal))
    (begin
        (asserts! (is-some (map-get? meetings { meeting-id: meeting-id })) ERR-MEETING-NOT-FOUND)
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)

        (map-set permissioned-voters
            { meeting-id: meeting-id, voter: voter }
            { is-permitted: true }
        )
        (ok true)
    )
)

;; Remove a permissioned voter from a meeting
(define-public (remove-permissioned-voter (meeting-id uint) (voter principal))
    (begin
        (asserts! (is-some (map-get? meetings { meeting-id: meeting-id })) ERR-MEETING-NOT-FOUND)
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)

        (map-set permissioned-voters
            { meeting-id: meeting-id, voter: voter }
            { is-permitted: false }
        )
        (ok true)
    )
)

;; Escrow tokens for a specific meeting (locks tokens for voting)
(define-public (escrow-tokens (meeting-id uint) (amount uint))
    (let (
        (meeting (unwrap! (map-get? meetings { meeting-id: meeting-id }) ERR-MEETING-NOT-FOUND))
        (current-balance (ft-get-balance governance-token tx-sender))
    )
        (asserts! (>= current-balance amount) ERR-INSUFFICIENT-TOKENS)
        (asserts! (get is-active meeting) ERR-MEETING-NOT-ACTIVE)

        ;; Transfer tokens to contract for escrow
        (try! (ft-transfer? governance-token amount tx-sender (as-contract tx-sender)))

        (map-set escrows
            { owner: tx-sender, meeting-id: meeting-id }
            {
                amount: amount,
                lock-until-block: (get end-block meeting),
                is-locked: true
            }
        )
        (ok true)
    )
)

;; Release escrowed tokens after meeting ends
(define-public (release-escrow (meeting-id uint))
    (let (
        (escrow (unwrap! (map-get? escrows { owner: tx-sender, meeting-id: meeting-id }) ERR-NO-ESCROW-FOUND))
    )
        (asserts! (>= stacks-block-height (get lock-until-block escrow)) ERR-ESCROW-LOCKED)

        ;; Transfer tokens back from contract
        (try! (as-contract (ft-transfer? governance-token (get amount escrow) tx-sender tx-sender)))

        (map-set escrows
            { owner: tx-sender, meeting-id: meeting-id }
            {
                amount: u0,
                lock-until-block: u0,
                is-locked: false
            }
        )
        (ok (get amount escrow))
    )
)

;; Delegate voting power to another address for a specific meeting
(define-public (delegate-votes (delegate principal) (meeting-id uint) (amount uint))
    (let (
        (current-balance (ft-get-balance governance-token tx-sender))
        (existing-delegation (map-get? delegations { delegator: tx-sender }))
        (current-delegate-power (default-to { total-delegated-power: u0 }
            (map-get? delegate-power { delegate: delegate, meeting-id: meeting-id })
        ))
    )
        (asserts! (is-some (map-get? meetings { meeting-id: meeting-id })) ERR-MEETING-NOT-FOUND)
        (asserts! (not (is-eq tx-sender delegate)) ERR-SELF-DELEGATION)
        (asserts! (>= current-balance amount) ERR-INSUFFICIENT-TOKENS)
        (asserts! (is-permitted-voter meeting-id delegate) ERR-INVALID-DELEGATE)

        ;; Check not already delegated for this meeting
        (asserts!
            (or
                (is-none existing-delegation)
                (not (get is-active (unwrap-panic existing-delegation)))
            )
            ERR-ALREADY-DELEGATED
        )

        ;; Record delegation
        (map-set delegations
            { delegator: tx-sender }
            {
                delegate: delegate,
                meeting-id: meeting-id,
                delegated-amount: amount,
                is-active: true
            }
        )

        ;; Update delegate's total power for this meeting
        (map-set delegate-power
            { delegate: delegate, meeting-id: meeting-id }
            { total-delegated-power: (+ (get total-delegated-power current-delegate-power) amount) }
        )

        (ok true)
    )
)

;; Revoke delegation before voting occurs
(define-public (revoke-delegation)
    (let (
        (delegation (unwrap! (map-get? delegations { delegator: tx-sender }) ERR-INVALID-DELEGATE))
        (delegate (get delegate delegation))
        (meeting-id (get meeting-id delegation))
        (amount (get delegated-amount delegation))
        (current-delegate-power (default-to { total-delegated-power: u0 }
            (map-get? delegate-power { delegate: delegate, meeting-id: meeting-id })
        ))
    )
        (asserts! (get is-active delegation) ERR-INVALID-DELEGATE)

        ;; Deactivate delegation
        (map-set delegations
            { delegator: tx-sender }
            {
                delegate: delegate,
                meeting-id: meeting-id,
                delegated-amount: u0,
                is-active: false
            }
        )

        ;; Reduce delegate's power
        (map-set delegate-power
            { delegate: delegate, meeting-id: meeting-id }
            { total-delegated-power: (- (get total-delegated-power current-delegate-power) amount) }
        )

        (ok true)
    )
)

;; Cast a vote on a resolution
(define-public (cast-vote (resolution-id uint) (vote-option uint))
    (let (
        (resolution (unwrap! (map-get? resolutions { resolution-id: resolution-id }) ERR-RESOLUTION-NOT-FOUND))
        (meeting-id (get meeting-id resolution))
        (voting-power (get-voting-power tx-sender meeting-id))
    )
        ;; Validate vote
        (asserts! (is-voting-open meeting-id) ERR-VOTING-CLOSED)
        (asserts! (is-permitted-voter meeting-id tx-sender) ERR-NOT-PERMISSIONED)
        (asserts! (is-none (map-get? votes { resolution-id: resolution-id, voter: tx-sender })) ERR-ALREADY-VOTED)
        (asserts! (> voting-power u0) ERR-INSUFFICIENT-TOKENS)
        (asserts! (or (is-eq vote-option VOTE-FOR) (is-eq vote-option VOTE-AGAINST) (is-eq vote-option VOTE-ABSTAIN)) ERR-INVALID-VOTE)
        (asserts! (not (get is-finalized resolution)) ERR-VOTING-CLOSED)

        ;; Record vote
        (map-set votes
            { resolution-id: resolution-id, voter: tx-sender }
            {
                vote-option: vote-option,
                voting-power: voting-power,
                is-proxy-vote: false,
                delegated-from: none
            }
        )

        ;; Update resolution vote counts
        (map-set resolutions
            { resolution-id: resolution-id }
            (merge resolution {
                votes-for: (if (is-eq vote-option VOTE-FOR)
                    (+ (get votes-for resolution) voting-power)
                    (get votes-for resolution)),
                votes-against: (if (is-eq vote-option VOTE-AGAINST)
                    (+ (get votes-against resolution) voting-power)
                    (get votes-against resolution)),
                votes-abstain: (if (is-eq vote-option VOTE-ABSTAIN)
                    (+ (get votes-abstain resolution) voting-power)
                    (get votes-abstain resolution)),
                total-voting-power: (+ (get total-voting-power resolution) voting-power)
            })
        )

        (ok true)
    )
)

;; Cast a proxy vote on behalf of delegators
(define-public (cast-proxy-vote (resolution-id uint) (vote-option uint) (on-behalf-of principal))
    (let (
        (resolution (unwrap! (map-get? resolutions { resolution-id: resolution-id }) ERR-RESOLUTION-NOT-FOUND))
        (meeting-id (get meeting-id resolution))
        (delegation (unwrap! (map-get? delegations { delegator: on-behalf-of }) ERR-INVALID-DELEGATE))
        (delegated-amount (get delegated-amount delegation))
    )
        ;; Validate proxy vote
        (asserts! (is-voting-open meeting-id) ERR-VOTING-CLOSED)
        (asserts! (is-eq (get delegate delegation) tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (get is-active delegation) ERR-INVALID-DELEGATE)
        (asserts! (is-eq (get meeting-id delegation) meeting-id) ERR-INVALID-DELEGATE)
        (asserts! (is-none (map-get? votes { resolution-id: resolution-id, voter: on-behalf-of })) ERR-ALREADY-VOTED)
        (asserts! (or (is-eq vote-option VOTE-FOR) (is-eq vote-option VOTE-AGAINST) (is-eq vote-option VOTE-ABSTAIN)) ERR-INVALID-VOTE)
        (asserts! (not (get is-finalized resolution)) ERR-VOTING-CLOSED)

        ;; Record proxy vote
        (map-set votes
            { resolution-id: resolution-id, voter: on-behalf-of }
            {
                vote-option: vote-option,
                voting-power: delegated-amount,
                is-proxy-vote: true,
                delegated-from: (some on-behalf-of)
            }
        )

        ;; Update resolution vote counts
        (map-set resolutions
            { resolution-id: resolution-id }
            (merge resolution {
                votes-for: (if (is-eq vote-option VOTE-FOR)
                    (+ (get votes-for resolution) delegated-amount)
                    (get votes-for resolution)),
                votes-against: (if (is-eq vote-option VOTE-AGAINST)
                    (+ (get votes-against resolution) delegated-amount)
                    (get votes-against resolution)),
                votes-abstain: (if (is-eq vote-option VOTE-ABSTAIN)
                    (+ (get votes-abstain resolution) delegated-amount)
                    (get votes-abstain resolution)),
                total-voting-power: (+ (get total-voting-power resolution) delegated-amount)
            })
        )

        (ok true)
    )
)

;; Finalize a resolution after voting ends
(define-public (finalize-resolution (resolution-id uint))
    (let (
        (resolution (unwrap! (map-get? resolutions { resolution-id: resolution-id }) ERR-RESOLUTION-NOT-FOUND))
        (meeting-id (get meeting-id resolution))
        (meeting (unwrap! (map-get? meetings { meeting-id: meeting-id }) ERR-MEETING-NOT-FOUND))
    )
        (asserts! (> stacks-block-height (get end-block meeting)) ERR-VOTING-CLOSED)
        (asserts! (not (get is-finalized resolution)) ERR-ALREADY-VOTED)

        (map-set resolutions
            { resolution-id: resolution-id }
            (merge resolution { is-finalized: true })
        )

        (ok true)
    )
)

;; Close a meeting (only owner)
(define-public (close-meeting (meeting-id uint))
    (let (
        (meeting (unwrap! (map-get? meetings { meeting-id: meeting-id }) ERR-MEETING-NOT-FOUND))
    )
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)

        (map-set meetings
            { meeting-id: meeting-id }
            (merge meeting { is-active: false })
        )
        (ok true)
    )
)

;; ============================================
;; READ-ONLY FUNCTIONS
;; ============================================

;; Get meeting details
(define-read-only (get-meeting (meeting-id uint))
    (map-get? meetings { meeting-id: meeting-id })
)

;; Get resolution details
(define-read-only (get-resolution (resolution-id uint))
    (map-get? resolutions { resolution-id: resolution-id })
)

;; Get vote details for a voter on a resolution
(define-read-only (get-vote (resolution-id uint) (voter principal))
    (map-get? votes { resolution-id: resolution-id, voter: voter })
)

;; Get delegation details for a delegator
(define-read-only (get-delegation (delegator principal))
    (map-get? delegations { delegator: delegator })
)

;; Get delegate's total power for a meeting
(define-read-only (get-delegate-power (delegate principal) (meeting-id uint))
    (default-to { total-delegated-power: u0 }
        (map-get? delegate-power { delegate: delegate, meeting-id: meeting-id })
    )
)

;; Get escrow details
(define-read-only (get-escrow (owner principal) (meeting-id uint))
    (map-get? escrows { owner: owner, meeting-id: meeting-id })
)

;; Check if voter is permitted for meeting
(define-read-only (check-permission (meeting-id uint) (voter principal))
    (is-permitted-voter meeting-id voter)
)

;; Get token balance for a principal
(define-read-only (get-token-balance (account principal))
    (ft-get-balance governance-token account)
)

;; Get total voting power for a principal in a meeting
(define-read-only (get-total-voting-power (voter principal) (meeting-id uint))
    (get-voting-power voter meeting-id)
)

;; Get total supply of governance tokens
(define-read-only (get-total-supply)
    (var-get total-supply)
)

;; Get current meeting nonce
(define-read-only (get-meeting-count)
    (var-get meeting-nonce)
)

;; Get current resolution nonce
(define-read-only (get-resolution-count)
    (var-get resolution-nonce)
)

;; Check if resolution passed (votes-for > votes-against and meets quorum)
(define-read-only (did-resolution-pass (resolution-id uint))
    (let (
        (resolution (unwrap! (map-get? resolutions { resolution-id: resolution-id }) (err u404)))
        (meeting (unwrap! (map-get? meetings { meeting-id: (get meeting-id resolution) }) (err u404)))
    )
        (ok (and
            (get is-finalized resolution)
            (> (get votes-for resolution) (get votes-against resolution))
            (>= (get total-voting-power resolution) (get quorum-threshold meeting))
        ))
    )
)

;; Get resolution results summary
(define-read-only (get-resolution-results (resolution-id uint))
    (match (map-get? resolutions { resolution-id: resolution-id })
        resolution (ok {
            votes-for: (get votes-for resolution),
            votes-against: (get votes-against resolution),
            votes-abstain: (get votes-abstain resolution),
            total-voting-power: (get total-voting-power resolution),
            is-finalized: (get is-finalized resolution)
        })
        (err u404)
    )
)
