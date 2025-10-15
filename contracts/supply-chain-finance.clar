;; Supply Chain Finance Contract
;; Smart contract for invoice factoring and supply chain financing

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u300))
(define-constant ERR-NOT-FOUND (err u301))
(define-constant ERR-UNAUTHORIZED (err u302))
(define-constant ERR-INVALID-AMOUNT (err u303))
(define-constant ERR-INSUFFICIENT-FUNDS (err u304))
(define-constant ERR-INVOICE-NOT-VERIFIED (err u305))
(define-constant ERR-ALREADY-FINANCED (err u306))
(define-constant ERR-FINANCING-EXPIRED (err u307))
(define-constant ERR-INVALID-INTEREST-RATE (err u308))
(define-constant ERR-PAYMENT-OVERDUE (err u309))
(define-constant ERR-ALREADY-PAID (err u310))
(define-constant ERR-INVALID-STATUS (err u311))
(define-constant ERR-CREDIT-LIMIT-EXCEEDED (err u312))

;; Invoice Status Constants
(define-constant STATUS-PENDING u1)
(define-constant STATUS-VERIFIED u2)
(define-constant STATUS-FINANCED u3)
(define-constant STATUS-PAID u4)
(define-constant STATUS-OVERDUE u5)
(define-constant STATUS-DISPUTED u6)

;; Risk Rating Constants
(define-constant RISK-LOW u1)      ;; 5-8% annual rate
(define-constant RISK-MEDIUM u2)   ;; 8-12% annual rate
(define-constant RISK-HIGH u3)     ;; 12-18% annual rate

;; Financial Constants
(define-constant MAX-ADVANCE-RATE u90)     ;; 90% max advance
(define-constant MIN-FINANCING-PERIOD u7)  ;; 7 days minimum
(define-constant MAX-FINANCING-PERIOD u90) ;; 90 days maximum
(define-constant PROCESSING-FEE-RATE u2)   ;; 2% processing fee
(define-constant LATE-PAYMENT-PENALTY u5)  ;; 5% penalty rate

;; Data Variables
(define-data-var next-invoice-id uint u1)
(define-data-var next-financing-id uint u1)
(define-data-var total-financed-amount uint u0)
(define-data-var platform-treasury uint u0)
(define-data-var contract-owner principal CONTRACT-OWNER)

;; Data Maps
(define-map invoices
    uint
    {
        id: uint,
        supplier: principal,
        buyer: principal,
        amount: uint,
        due-date: uint,
        invoice-date: uint,
        description: (string-ascii 200),
        document-hash: (string-ascii 64),
        status: uint,
        verification-date: (optional uint),
        payment-date: (optional uint)
    }
)

(define-map financing-requests
    uint
    {
        id: uint,
        invoice-id: uint,
        supplier: principal,
        financier: principal,
        requested-amount: uint,
        interest-rate: uint,
        financing-period: uint,
        advance-rate: uint,
        processing-fee: uint,
        total-repayment: uint,
        request-date: uint,
        funding-date: (optional uint),
        repayment-date: (optional uint),
        status: uint
    }
)

(define-map supplier-profiles
    principal
    {
        total-invoices: uint,
        total-financed: uint,
        payment-history-score: uint,
        risk-rating: uint,
        credit-limit: uint,
        registration-date: uint,
        last-activity: uint
    }
)

(define-map buyer-profiles
    principal
    {
        total-purchases: uint,
        payment-history-score: uint,
        average-payment-days: uint,
        risk-rating: uint,
        registration-date: uint,
        last-activity: uint
    }
)

(define-map financier-balances principal uint)
(define-map admins principal bool)

;; Initialize contract owner as admin
(map-set admins CONTRACT-OWNER true)

;; Private Functions
(define-private (is-admin (user principal))
    (default-to false (map-get? admins user))
)

(define-private (calculate-interest (amount uint) (rate uint) (period uint))
    (/ (* (* amount rate) period) (* u365 u100))
)

(define-private (calculate-processing-fee (amount uint))
    (/ (* amount PROCESSING-FEE-RATE) u100)
)

(define-private (get-risk-interest-rate (risk-rating uint))
    (if (is-eq risk-rating RISK-LOW)
        u650  ;; 6.5%
        (if (is-eq risk-rating RISK-MEDIUM)
            u1000 ;; 10%
            u1500 ;; 15%
        )
    )
)

(define-private (is-payment-overdue (due-date uint))
    (> stacks-block-height due-date)
)

;; Read-only functions
(define-read-only (get-invoice (invoice-id uint))
    (ok (map-get? invoices invoice-id))
)

(define-read-only (get-financing-request (financing-id uint))
    (ok (map-get? financing-requests financing-id))
)

(define-read-only (get-supplier-profile (supplier principal))
    (ok (map-get? supplier-profiles supplier))
)

(define-read-only (get-buyer-profile (buyer principal))
    (ok (map-get? buyer-profiles buyer))
)

(define-read-only (get-financier-balance (financier principal))
    (ok (default-to u0 (map-get? financier-balances financier)))
)

(define-read-only (get-platform-treasury)
    (ok (var-get platform-treasury))
)

(define-read-only (get-total-financed)
    (ok (var-get total-financed-amount))
)

(define-read-only (get-next-invoice-id)
    (ok (var-get next-invoice-id))
)

(define-read-only (is-admin-check (user principal))
    (ok (is-admin user))
)

;; Admin management functions
(define-public (add-admin (new-admin principal))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-OWNER-ONLY)
        (map-set admins new-admin true)
        (ok true)
    )
)

(define-public (remove-admin (admin principal))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-OWNER-ONLY)
        (asserts! (not (is-eq admin (var-get contract-owner))) ERR-OWNER-ONLY)
        (map-delete admins admin)
        (ok true)
    )
)

;; Register a new invoice for potential financing
(define-public (register-invoice
    (buyer principal)
    (amount uint)
    (due-date uint)
    (description (string-ascii 200))
    (document-hash (string-ascii 64))
)
    (let (
        (invoice-id (var-get next-invoice-id))
        (supplier tx-sender)
        (current-date stacks-block-height)
    )
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (> due-date current-date) ERR-INVALID-AMOUNT)
        
        ;; Create invoice record
        (map-set invoices invoice-id {
            id: invoice-id,
            supplier: supplier,
            buyer: buyer,
            amount: amount,
            due-date: due-date,
            invoice-date: current-date,
            description: description,
            document-hash: document-hash,
            status: STATUS-PENDING,
            verification-date: none,
            payment-date: none
        })
        
        ;; Update supplier profile
        (let (
            (current-profile (default-to {
                total-invoices: u0,
                total-financed: u0,
                payment-history-score: u75,
                risk-rating: RISK-MEDIUM,
                credit-limit: u100000,
                registration-date: current-date,
                last-activity: current-date
            } (map-get? supplier-profiles supplier)))
        )
            (map-set supplier-profiles supplier (merge current-profile {
                total-invoices: (+ (get total-invoices current-profile) u1),
                last-activity: current-date
            }))
        )
        
        ;; Increment invoice ID
        (var-set next-invoice-id (+ invoice-id u1))
        
        (print {
            action: "invoice-registered",
            invoice-id: invoice-id,
            supplier: supplier,
            buyer: buyer,
            amount: amount
        })
        
        (ok invoice-id)
    )
)

;; Verify invoice (admin or buyer only)
(define-public (verify-invoice (invoice-id uint))
    (match (map-get? invoices invoice-id)
        invoice (begin
            (asserts! (or (is-admin tx-sender) (is-eq tx-sender (get buyer invoice))) ERR-UNAUTHORIZED)
            (asserts! (is-eq (get status invoice) STATUS-PENDING) ERR-INVALID-STATUS)
            
            (map-set invoices invoice-id (merge invoice {
                status: STATUS-VERIFIED,
                verification-date: (some stacks-block-height)
            }))
            
            (print {
                action: "invoice-verified",
                invoice-id: invoice-id,
                verifier: tx-sender
            })
            
            (ok true)
        )
        ERR-NOT-FOUND
    )
)

;; Request financing for a verified invoice
(define-public (request-financing
    (invoice-id uint)
    (requested-amount uint)
    (financing-period uint)
)
    (match (map-get? invoices invoice-id)
        invoice (let (
            (financing-id (var-get next-financing-id))
            (supplier (get supplier invoice))
            (invoice-amount (get amount invoice))
            (supplier-profile (unwrap-panic (map-get? supplier-profiles supplier)))
        )
            (asserts! (is-eq tx-sender supplier) ERR-UNAUTHORIZED)
            (asserts! (is-eq (get status invoice) STATUS-VERIFIED) ERR-INVOICE-NOT-VERIFIED)
            (asserts! (>= financing-period MIN-FINANCING-PERIOD) ERR-INVALID-AMOUNT)
            (asserts! (<= financing-period MAX-FINANCING-PERIOD) ERR-INVALID-AMOUNT)
            (asserts! (<= requested-amount (/ (* invoice-amount MAX-ADVANCE-RATE) u100)) ERR-INVALID-AMOUNT)
            
            (let (
                (risk-rating (get risk-rating supplier-profile))
                (interest-rate (get-risk-interest-rate risk-rating))
                (advance-rate (/ (* requested-amount u100) invoice-amount))
                (processing-fee (calculate-processing-fee requested-amount))
                (interest-amount (calculate-interest requested-amount interest-rate financing-period))
                (total-repayment (+ requested-amount interest-amount processing-fee))
            )
                ;; Create financing request
                (map-set financing-requests financing-id {
                    id: financing-id,
                    invoice-id: invoice-id,
                    supplier: supplier,
                    financier: CONTRACT-OWNER,
                    requested-amount: requested-amount,
                    interest-rate: interest-rate,
                    financing-period: financing-period,
                    advance-rate: advance-rate,
                    processing-fee: processing-fee,
                    total-repayment: total-repayment,
                    request-date: stacks-block-height,
                    funding-date: none,
                    repayment-date: none,
                    status: STATUS-PENDING
                })
                
                ;; Increment financing ID
                (var-set next-financing-id (+ financing-id u1))
                
                (print {
                    action: "financing-requested",
                    financing-id: financing-id,
                    invoice-id: invoice-id,
                    requested-amount: requested-amount,
                    total-repayment: total-repayment
                })
                
                (ok financing-id)
            )
        )
        ERR-NOT-FOUND
    )
)

;; Approve and fund a financing request (admin only)
(define-public (approve-financing (financing-id uint))
    (match (map-get? financing-requests financing-id)
        financing-request (let (
            (supplier (get supplier financing-request))
            (requested-amount (get requested-amount financing-request))
            (invoice-id (get invoice-id financing-request))
        )
            (asserts! (is-admin tx-sender) ERR-UNAUTHORIZED)
            (asserts! (is-eq (get status financing-request) STATUS-PENDING) ERR-INVALID-STATUS)
            (asserts! (>= (var-get platform-treasury) requested-amount) ERR-INSUFFICIENT-FUNDS)
            
            ;; Update financing request status
            (map-set financing-requests financing-id (merge financing-request {
                status: STATUS-FINANCED,
                funding-date: (some stacks-block-height)
            }))
            
            ;; Update invoice status
            (match (map-get? invoices invoice-id)
                invoice (map-set invoices invoice-id (merge invoice {
                    status: STATUS-FINANCED
                }))
                false
            )
            
            ;; Update treasury and financed amount
            (var-set platform-treasury (- (var-get platform-treasury) requested-amount))
            (var-set total-financed-amount (+ (var-get total-financed-amount) requested-amount))
            
            ;; Update supplier profile
            (match (map-get? supplier-profiles supplier)
                profile (map-set supplier-profiles supplier (merge profile {
                    total-financed: (+ (get total-financed profile) requested-amount),
                    last-activity: stacks-block-height
                }))
                false
            )
            
            (print {
                action: "financing-approved",
                financing-id: financing-id,
                supplier: supplier,
                amount: requested-amount
            })
            
            (ok true)
        )
        ERR-NOT-FOUND
    )
)

;; Make payment for financed invoice
(define-public (make-payment (financing-id uint) (amount uint))
    (match (map-get? financing-requests financing-id)
        financing-request (let (
            (supplier (get supplier financing-request))
            (total-repayment (get total-repayment financing-request))
            (invoice-id (get invoice-id financing-request))
        )
            (asserts! (is-eq tx-sender supplier) ERR-UNAUTHORIZED)
            (asserts! (is-eq (get status financing-request) STATUS-FINANCED) ERR-INVALID-STATUS)
            (asserts! (>= amount total-repayment) ERR-INVALID-AMOUNT)
            
            ;; Update financing request status
            (map-set financing-requests financing-id (merge financing-request {
                status: STATUS-PAID,
                repayment-date: (some stacks-block-height)
            }))
            
            ;; Update invoice status
            (match (map-get? invoices invoice-id)
                invoice (map-set invoices invoice-id (merge invoice {
                    status: STATUS-PAID,
                    payment-date: (some stacks-block-height)
                }))
                false
            )
            
            ;; Update treasury
            (var-set platform-treasury (+ (var-get platform-treasury) amount))
            
            ;; Update supplier payment history
            (match (map-get? supplier-profiles supplier)
                profile (let (
                    (current-score (get payment-history-score profile))
                    (new-score (if (>= (+ current-score u5) u100) u100 (+ current-score u5)))
                )
                    (map-set supplier-profiles supplier (merge profile {
                        payment-history-score: new-score,
                        last-activity: stacks-block-height
                    }))
                )
                false
            )
            
            (print {
                action: "payment-made",
                financing-id: financing-id,
                supplier: supplier,
                amount: amount
            })
            
            (ok true)
        )
        ERR-NOT-FOUND
    )
)

;; Add funds to platform treasury (admin only)
(define-public (add-treasury-funds (amount uint))
    (begin
        (asserts! (is-admin tx-sender) ERR-UNAUTHORIZED)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (var-set platform-treasury (+ (var-get platform-treasury) amount))
        (print {action: "treasury-funded", amount: amount, new-total: (var-get platform-treasury)})
        (ok (var-get platform-treasury))
    )
)

;; Update supplier credit limit (admin only)
(define-public (update-credit-limit (supplier principal) (new-limit uint))
    (begin
        (asserts! (is-admin tx-sender) ERR-UNAUTHORIZED)
        (match (map-get? supplier-profiles supplier)
            profile (begin
                (map-set supplier-profiles supplier (merge profile {
                    credit-limit: new-limit
                }))
                (print {action: "credit-limit-updated", supplier: supplier, new-limit: new-limit})
                (ok true)
            )
            ERR-NOT-FOUND
        )
    )
)

;; title: supply-chain-finance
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

