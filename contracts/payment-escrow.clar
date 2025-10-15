;; Payment Escrow Contract
;; Smart contract for secure escrow and milestone-based payments

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u400))
(define-constant ERR-NOT-FOUND (err u401))
(define-constant ERR-UNAUTHORIZED (err u402))
(define-constant ERR-INVALID-AMOUNT (err u403))
(define-constant ERR-INSUFFICIENT-FUNDS (err u404))
(define-constant ERR-ESCROW-EXPIRED (err u405))
(define-constant ERR-MILESTONE-NOT-READY (err u406))
(define-constant ERR-ALREADY-RELEASED (err u407))
(define-constant ERR-DISPUTE-ACTIVE (err u408))
(define-constant ERR-INVALID-STATUS (err u409))
(define-constant ERR-INVALID-MILESTONE (err u410))
(define-constant ERR-VOTING-PERIOD-ACTIVE (err u411))
(define-constant ERR-INSUFFICIENT-VOTES (err u412))
(define-constant ERR-ALREADY-VOTED (err u413))

;; Escrow Status Constants
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-COMPLETED u2)
(define-constant STATUS-DISPUTED u3)
(define-constant STATUS-CANCELLED u4)
(define-constant STATUS-EXPIRED u5)

;; Milestone Status Constants
(define-constant MILESTONE-PENDING u1)
(define-constant MILESTONE-COMPLETED u2)
(define-constant MILESTONE-RELEASED u3)
(define-constant MILESTONE-DISPUTED u4)

;; Dispute Status Constants
(define-constant DISPUTE-PENDING u1)
(define-constant DISPUTE-RESOLVED u2)
(define-constant DISPUTE-CANCELLED u3)

;; Configuration Constants
(define-constant SETUP-FEE-RATE u10)        ;; 0.1% setup fee
(define-constant MANAGEMENT-FEE-RATE u5)    ;; 0.05% monthly management fee
(define-constant DISPUTE-FEE-RATE u100)     ;; 1% dispute resolution fee
(define-constant MIN-ESCROW-AMOUNT u1000)   ;; Minimum escrow amount
(define-constant VOTING-PERIOD u1440)       ;; Voting period in blocks (~10 days)
(define-constant MIN-ARBITRATORS u3)        ;; Minimum arbitrators for disputes

;; Data Variables
(define-data-var next-escrow-id uint u1)
(define-data-var next-milestone-id uint u1)
(define-data-var next-dispute-id uint u1)
(define-data-var total-escrowed-amount uint u0)
(define-data-var platform-fees-collected uint u0)
(define-data-var contract-owner principal CONTRACT-OWNER)

;; Data Maps
(define-map escrow-agreements
    uint
    {
        id: uint,
        payer: principal,
        payee: principal,
        arbitrator: principal,
        total-amount: uint,
        setup-fee: uint,
        management-fee: uint,
        creation-date: uint,
        expiry-date: uint,
        status: uint,
        description: (string-ascii 200),
        total-milestones: uint,
        completed-milestones: uint,
        released-amount: uint
    }
)

(define-map payment-milestones
    uint
    {
        id: uint,
        escrow-id: uint,
        milestone-number: uint,
        amount: uint,
        description: (string-ascii 150),
        due-date: uint,
        completion-date: (optional uint),
        release-date: (optional uint),
        status: uint,
        evidence-hash: (optional (string-ascii 64))
    }
)

(define-map disputes
    uint
    {
        id: uint,
        escrow-id: uint,
        milestone-id: (optional uint),
        initiator: principal,
        defendant: principal,
        dispute-amount: uint,
        reason: (string-ascii 200),
        evidence-hash: (string-ascii 64),
        creation-date: uint,
        resolution-date: (optional uint),
        status: uint,
        votes-for-initiator: uint,
        votes-for-defendant: uint,
        total-arbitrators: uint
    }
)

(define-map arbitrator-votes
    {dispute-id: uint, arbitrator: principal}
    {vote: bool, voting-date: uint}
)

(define-map escrow-balances uint uint)
(define-map arbitrators principal bool)
(define-map admins principal bool)

;; Initialize contract owner as admin and arbitrator
(map-set admins CONTRACT-OWNER true)
(map-set arbitrators CONTRACT-OWNER true)

;; Private Functions
(define-private (is-admin (user principal))
    (default-to false (map-get? admins user))
)

(define-private (is-arbitrator (user principal))
    (default-to false (map-get? arbitrators user))
)

(define-private (calculate-setup-fee (amount uint))
    (/ (* amount SETUP-FEE-RATE) u10000)
)

(define-private (calculate-management-fee (amount uint))
    (/ (* amount MANAGEMENT-FEE-RATE) u10000)
)

(define-private (calculate-dispute-fee (amount uint))
    (/ (* amount DISPUTE-FEE-RATE) u10000)
)

(define-private (is-escrow-expired (expiry-date uint))
    (> stacks-block-height expiry-date)
)

;; Read-only functions
(define-read-only (get-escrow-agreement (escrow-id uint))
    (ok (map-get? escrow-agreements escrow-id))
)

(define-read-only (get-milestone (milestone-id uint))
    (ok (map-get? payment-milestones milestone-id))
)

(define-read-only (get-dispute (dispute-id uint))
    (ok (map-get? disputes dispute-id))
)

(define-read-only (get-escrow-balance (escrow-id uint))
    (ok (default-to u0 (map-get? escrow-balances escrow-id)))
)

(define-read-only (get-total-escrowed)
    (ok (var-get total-escrowed-amount))
)

(define-read-only (get-platform-fees)
    (ok (var-get platform-fees-collected))
)

(define-read-only (get-next-escrow-id)
    (ok (var-get next-escrow-id))
)

(define-read-only (is-admin-check (user principal))
    (ok (is-admin user))
)

(define-read-only (is-arbitrator-check (user principal))
    (ok (is-arbitrator user))
)

(define-read-only (get-arbitrator-vote (dispute-id uint) (arbitrator principal))
    (ok (map-get? arbitrator-votes {dispute-id: dispute-id, arbitrator: arbitrator}))
)

;; Admin management functions
(define-public (add-admin (new-admin principal))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-OWNER-ONLY)
        (map-set admins new-admin true)
        (ok true)
    )
)

(define-public (add-arbitrator (new-arbitrator principal))
    (begin
        (asserts! (is-admin tx-sender) ERR-UNAUTHORIZED)
        (map-set arbitrators new-arbitrator true)
        (print {action: "arbitrator-added", arbitrator: new-arbitrator})
        (ok true)
    )
)

(define-public (remove-arbitrator (arbitrator principal))
    (begin
        (asserts! (is-admin tx-sender) ERR-UNAUTHORIZED)
        (asserts! (not (is-eq arbitrator (var-get contract-owner))) ERR-OWNER-ONLY)
        (map-delete arbitrators arbitrator)
        (print {action: "arbitrator-removed", arbitrator: arbitrator})
        (ok true)
    )
)

;; Create a new escrow agreement
(define-public (create-escrow
    (payee principal)
    (arbitrator principal)
    (total-amount uint)
    (expiry-date uint)
    (description (string-ascii 200))
)
    (let (
        (escrow-id (var-get next-escrow-id))
        (payer tx-sender)
        (setup-fee (calculate-setup-fee total-amount))
        (management-fee (calculate-management-fee total-amount))
        (total-fees (+ setup-fee management-fee))
    )
        (asserts! (>= total-amount MIN-ESCROW-AMOUNT) ERR-INVALID-AMOUNT)
        (asserts! (> expiry-date stacks-block-height) ERR-INVALID-AMOUNT)
        (asserts! (is-arbitrator arbitrator) ERR-UNAUTHORIZED)
        
        ;; Create escrow agreement
        (map-set escrow-agreements escrow-id {
            id: escrow-id,
            payer: payer,
            payee: payee,
            arbitrator: arbitrator,
            total-amount: total-amount,
            setup-fee: setup-fee,
            management-fee: management-fee,
            creation-date: stacks-block-height,
            expiry-date: expiry-date,
            status: STATUS-ACTIVE,
            description: description,
            total-milestones: u0,
            completed-milestones: u0,
            released-amount: u0
        })
        
        ;; Set escrow balance
        (map-set escrow-balances escrow-id (+ total-amount total-fees))
        
        ;; Update global counters
        (var-set total-escrowed-amount (+ (var-get total-escrowed-amount) total-amount))
        (var-set platform-fees-collected (+ (var-get platform-fees-collected) total-fees))
        (var-set next-escrow-id (+ escrow-id u1))
        
        (print {
            action: "escrow-created",
            escrow-id: escrow-id,
            payer: payer,
            payee: payee,
            amount: total-amount
        })
        
        (ok escrow-id)
    )
)

;; Create milestone after escrow is created
(define-public (create-milestone
    (escrow-id uint)
    (milestone-number uint)
    (amount uint)
    (description (string-ascii 150))
    (due-date uint)
)
    (let (
        (milestone-id (var-get next-milestone-id))
    )
        (asserts! (is-some (map-get? escrow-agreements escrow-id)) ERR-NOT-FOUND)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (> due-date stacks-block-height) ERR-INVALID-AMOUNT)
        
        (map-set payment-milestones milestone-id {
            id: milestone-id,
            escrow-id: escrow-id,
            milestone-number: milestone-number,
            amount: amount,
            description: description,
            due-date: due-date,
            completion-date: none,
            release-date: none,
            status: MILESTONE-PENDING,
            evidence-hash: none
        })
        
        (var-set next-milestone-id (+ milestone-id u1))
        
        (print {
            action: "milestone-created",
            milestone-id: milestone-id,
            escrow-id: escrow-id,
            amount: amount
        })
        
        (ok milestone-id)
    )
)

;; Mark milestone as completed (payee only)
(define-public (complete-milestone (milestone-id uint) (evidence-hash (string-ascii 64)))
    (match (map-get? payment-milestones milestone-id)
        milestone (let (
            (escrow-id (get escrow-id milestone))
        )
            (match (map-get? escrow-agreements escrow-id)
                escrow (begin
                    (asserts! (is-eq tx-sender (get payee escrow)) ERR-UNAUTHORIZED)
                    (asserts! (is-eq (get status milestone) MILESTONE-PENDING) ERR-INVALID-STATUS)
                    (asserts! (is-eq (get status escrow) STATUS-ACTIVE) ERR-INVALID-STATUS)
                    
                    ;; Update milestone
                    (map-set payment-milestones milestone-id (merge milestone {
                        status: MILESTONE-COMPLETED,
                        completion-date: (some stacks-block-height),
                        evidence-hash: (some evidence-hash)
                    }))
                    
                    (print {
                        action: "milestone-completed",
                        milestone-id: milestone-id,
                        escrow-id: escrow-id,
                        payee: tx-sender
                    })
                    
                    (ok true)
                )
                ERR-NOT-FOUND
            )
        )
        ERR-NOT-FOUND
    )
)

;; Release milestone payment (payer or arbitrator)
(define-public (release-milestone-payment (milestone-id uint))
    (match (map-get? payment-milestones milestone-id)
        milestone (let (
            (escrow-id (get escrow-id milestone))
            (milestone-amount (get amount milestone))
        )
            (match (map-get? escrow-agreements escrow-id)
                escrow (begin
                    (asserts! (or (is-eq tx-sender (get payer escrow)) 
                                 (is-eq tx-sender (get arbitrator escrow))) ERR-UNAUTHORIZED)
                    (asserts! (is-eq (get status milestone) MILESTONE-COMPLETED) ERR-MILESTONE-NOT-READY)
                    (asserts! (is-eq (get status escrow) STATUS-ACTIVE) ERR-INVALID-STATUS)
                    
                    ;; Update milestone status
                    (map-set payment-milestones milestone-id (merge milestone {
                        status: MILESTONE-RELEASED,
                        release-date: (some stacks-block-height)
                    }))
                    
                    ;; Update escrow agreement
                    (let (
                        (new-completed-milestones (+ (get completed-milestones escrow) u1))
                        (new-released-amount (+ (get released-amount escrow) milestone-amount))
                    )
                        (map-set escrow-agreements escrow-id (merge escrow {
                            completed-milestones: new-completed-milestones,
                            released-amount: new-released-amount,
                            status: (if (is-eq new-completed-milestones (get total-milestones escrow)) 
                                       STATUS-COMPLETED STATUS-ACTIVE)
                        }))
                    )
                    
                    ;; Update escrow balance
                    (let (
                        (current-balance (default-to u0 (map-get? escrow-balances escrow-id)))
                    )
                        (map-set escrow-balances escrow-id (- current-balance milestone-amount))
                    )
                    
                    (print {
                        action: "milestone-payment-released",
                        milestone-id: milestone-id,
                        escrow-id: escrow-id,
                        amount: milestone-amount,
                        payee: (get payee escrow)
                    })
                    
                    (ok true)
                )
                ERR-NOT-FOUND
            )
        )
        ERR-NOT-FOUND
    )
)

;; Initiate a dispute
(define-public (initiate-dispute
    (escrow-id uint)
    (milestone-id (optional uint))
    (dispute-amount uint)
    (reason (string-ascii 200))
    (evidence-hash (string-ascii 64))
)
    (match (map-get? escrow-agreements escrow-id)
        escrow (let (
            (dispute-id (var-get next-dispute-id))
            (initiator tx-sender)
            (defendant (if (is-eq initiator (get payer escrow)) (get payee escrow) (get payer escrow)))
        )
            (asserts! (or (is-eq initiator (get payer escrow)) 
                         (is-eq initiator (get payee escrow))) ERR-UNAUTHORIZED)
            (asserts! (is-eq (get status escrow) STATUS-ACTIVE) ERR-INVALID-STATUS)
            (asserts! (> dispute-amount u0) ERR-INVALID-AMOUNT)
            
            ;; Create dispute
            (map-set disputes dispute-id {
                id: dispute-id,
                escrow-id: escrow-id,
                milestone-id: milestone-id,
                initiator: initiator,
                defendant: defendant,
                dispute-amount: dispute-amount,
                reason: reason,
                evidence-hash: evidence-hash,
                creation-date: stacks-block-height,
                resolution-date: none,
                status: DISPUTE-PENDING,
                votes-for-initiator: u0,
                votes-for-defendant: u0,
                total-arbitrators: u0
            })
            
            ;; Update escrow status
            (map-set escrow-agreements escrow-id (merge escrow {
                status: STATUS-DISPUTED
            }))
            
            ;; Increment dispute ID
            (var-set next-dispute-id (+ dispute-id u1))
            
            (print {
                action: "dispute-initiated",
                dispute-id: dispute-id,
                escrow-id: escrow-id,
                initiator: initiator,
                amount: dispute-amount
            })
            
            (ok dispute-id)
        )
        ERR-NOT-FOUND
    )
)

;; Vote on dispute (arbitrators only)
(define-public (vote-on-dispute (dispute-id uint) (vote-for-initiator bool))
    (match (map-get? disputes dispute-id)
        dispute (let (
            (arbitrator tx-sender)
            (existing-vote (map-get? arbitrator-votes {dispute-id: dispute-id, arbitrator: arbitrator}))
        )
            (asserts! (is-arbitrator arbitrator) ERR-UNAUTHORIZED)
            (asserts! (is-none existing-vote) ERR-ALREADY-VOTED)
            (asserts! (is-eq (get status dispute) DISPUTE-PENDING) ERR-INVALID-STATUS)
            
            ;; Record vote
            (map-set arbitrator-votes {dispute-id: dispute-id, arbitrator: arbitrator} {
                vote: vote-for-initiator,
                voting-date: stacks-block-height
            })
            
            ;; Update dispute vote counts
            (let (
                (new-votes-for-initiator (if vote-for-initiator 
                                            (+ (get votes-for-initiator dispute) u1)
                                            (get votes-for-initiator dispute)))
                (new-votes-for-defendant (if vote-for-initiator 
                                            (get votes-for-defendant dispute)
                                            (+ (get votes-for-defendant dispute) u1)))
                (new-total-arbitrators (+ (get total-arbitrators dispute) u1))
            )
                (map-set disputes dispute-id (merge dispute {
                    votes-for-initiator: new-votes-for-initiator,
                    votes-for-defendant: new-votes-for-defendant,
                    total-arbitrators: new-total-arbitrators
                }))
                
                ;; Check if enough votes to resolve
                (if (>= new-total-arbitrators MIN-ARBITRATORS)
                    (resolve-dispute-helper dispute-id new-votes-for-initiator new-votes-for-defendant)
                    (ok true)
                )
            )
        )
        ERR-NOT-FOUND
    )
)

;; Helper function to resolve dispute
(define-private (resolve-dispute-helper (dispute-id uint) (votes-for uint) (votes-against uint))
    (match (map-get? disputes dispute-id)
        dispute (let (
            (escrow-id (get escrow-id dispute))
            (initiator-wins (> votes-for votes-against))
        )
            ;; Update dispute status
            (map-set disputes dispute-id (merge dispute {
                status: DISPUTE-RESOLVED,
                resolution-date: (some stacks-block-height)
            }))
            
            ;; Update escrow status back to active
            (match (map-get? escrow-agreements escrow-id)
                escrow (map-set escrow-agreements escrow-id (merge escrow {
                    status: STATUS-ACTIVE
                }))
                false
            )
            
            (print {
                action: "dispute-resolved",
                dispute-id: dispute-id,
                escrow-id: escrow-id,
                winner: (if initiator-wins (get initiator dispute) (get defendant dispute))
            })
            
            (ok true)
        )
        ERR-NOT-FOUND
    )
)

;; title: payment-escrow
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

