;; Carbon Tracker Smart Contract
;; Comprehensive carbon footprint tracking and sustainability management

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-invalid-goal (err u105))
(define-constant err-invalid-offset (err u106))
(define-constant err-invalid-period (err u107))

;; Data Variables
(define-data-var total-facilities uint u0)
(define-data-var total-emissions uint u0)
(define-data-var total-offsets uint u0)
(define-data-var report-counter uint u0)

;; Data Maps

;; Facilities registry
(define-map facilities
    { facility-id: uint }
    {
        owner: principal,
        name: (string-ascii 100),
        location: (string-ascii 100),
        facility-type: (string-ascii 50),
        total-emissions: uint,
        active: bool,
        registration-block: uint
    }
)

;; Emission records
(define-map emission-records
    { record-id: uint }
    {
        facility-id: uint,
        amount: uint,
        scope: uint,
        source: (string-ascii 100),
        timestamp: uint,
        verified: bool,
        recorded-by: principal
    }
)

;; Reduction goals
(define-map reduction-goals
    { goal-id: uint }
    {
        facility-id: uint,
        target-reduction: uint,
        baseline-emissions: uint,
        target-year: uint,
        current-progress: uint,
        status: (string-ascii 20),
        set-by: principal
    }
)

;; Carbon offsets
(define-map carbon-offsets
    { offset-id: uint }
    {
        facility-id: uint,
        amount: uint,
        offset-type: (string-ascii 50),
        registry: (string-ascii 100),
        verified: bool,
        purchase-price: uint,
        retirement-date: uint,
        purchased-by: principal
    }
)

;; Supply chain partners
(define-map supply-chain-partners
    { partner-id: uint }
    {
        facility-id: uint,
        partner-name: (string-ascii 100),
        emissions-contribution: uint,
        sustainability-score: uint,
        active: bool,
        added-by: principal
    }
)

;; Sustainability reports
(define-map sustainability-reports
    { report-id: uint }
    {
        facility-id: uint,
        reporting-period-start: uint,
        reporting-period-end: uint,
        total-emissions: uint,
        total-offsets: uint,
        net-emissions: uint,
        goals-met: uint,
        generated-by: principal,
        generation-timestamp: uint
    }
)

;; Facility ownership mapping
(define-map facility-owners
    { owner: principal, facility-id: uint }
    { authorized: bool }
)

;; Record counters
(define-data-var emission-record-counter uint u0)
(define-data-var goal-counter uint u0)
(define-data-var offset-counter uint u0)
(define-data-var partner-counter uint u0)

;; Read-only functions

(define-read-only (get-facility (facility-id uint))
    (map-get? facilities { facility-id: facility-id })
)

(define-read-only (get-emission-record (record-id uint))
    (map-get? emission-records { record-id: record-id })
)

(define-read-only (get-reduction-goal (goal-id uint))
    (map-get? reduction-goals { goal-id: goal-id })
)

(define-read-only (get-carbon-offset (offset-id uint))
    (map-get? carbon-offsets { offset-id: offset-id })
)

(define-read-only (get-supply-chain-partner (partner-id uint))
    (map-get? supply-chain-partners { partner-id: partner-id })
)

(define-read-only (get-sustainability-report (report-id uint))
    (map-get? sustainability-reports { report-id: report-id })
)

(define-read-only (get-total-facilities)
    (ok (var-get total-facilities))
)

(define-read-only (get-total-emissions)
    (ok (var-get total-emissions))
)

(define-read-only (get-total-offsets)
    (ok (var-get total-offsets))
)

(define-read-only (calculate-net-emissions (facility-id uint))
    (let
        (
            (facility-data (unwrap! (get-facility facility-id) err-not-found))
            (facility-emissions (get total-emissions facility-data))
        )
        (ok facility-emissions)
    )
)

(define-read-only (is-facility-owner (facility-id uint) (owner principal))
    (default-to false (get authorized (map-get? facility-owners { owner: owner, facility-id: facility-id })))
)

;; Public functions

(define-public (register-facility (name (string-ascii 100)) (location (string-ascii 100)) (facility-type (string-ascii 50)))
    (let
        (
            (new-facility-id (+ (var-get total-facilities) u1))
        )
        (asserts! (> (len name) u0) err-invalid-amount)
        (map-set facilities
            { facility-id: new-facility-id }
            {
                owner: tx-sender,
                name: name,
                location: location,
                facility-type: facility-type,
                total-emissions: u0,
                active: true,
                registration-block: block-height
            }
        )
        (map-set facility-owners
            { owner: tx-sender, facility-id: new-facility-id }
            { authorized: true }
        )
        (var-set total-facilities new-facility-id)
        (ok new-facility-id)
    )
)

(define-public (record-emissions (facility-id uint) (amount uint) (scope uint) (source (string-ascii 100)))
    (let
        (
            (facility-data (unwrap! (get-facility facility-id) err-not-found))
            (new-record-id (+ (var-get emission-record-counter) u1))
            (current-emissions (get total-emissions facility-data))
        )
        (asserts! (is-facility-owner facility-id tx-sender) err-unauthorized)
        (asserts! (get active facility-data) err-unauthorized)
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (and (>= scope u1) (<= scope u3)) err-invalid-amount)
        
        (map-set emission-records
            { record-id: new-record-id }
            {
                facility-id: facility-id,
                amount: amount,
                scope: scope,
                source: source,
                timestamp: block-height,
                verified: false,
                recorded-by: tx-sender
            }
        )
        
        (map-set facilities
            { facility-id: facility-id }
            (merge facility-data { total-emissions: (+ current-emissions amount) })
        )
        
        (var-set emission-record-counter new-record-id)
        (var-set total-emissions (+ (var-get total-emissions) amount))
        (ok new-record-id)
    )
)

(define-public (set-reduction-goal (facility-id uint) (target-reduction uint) (target-year uint))
    (let
        (
            (facility-data (unwrap! (get-facility facility-id) err-not-found))
            (new-goal-id (+ (var-get goal-counter) u1))
            (baseline (get total-emissions facility-data))
        )
        (asserts! (is-facility-owner facility-id tx-sender) err-unauthorized)
        (asserts! (> target-reduction u0) err-invalid-goal)
        (asserts! (<= target-reduction u100) err-invalid-goal)
        (asserts! (> target-year block-height) err-invalid-goal)
        
        (map-set reduction-goals
            { goal-id: new-goal-id }
            {
                facility-id: facility-id,
                target-reduction: target-reduction,
                baseline-emissions: baseline,
                target-year: target-year,
                current-progress: u0,
                status: "active",
                set-by: tx-sender
            }
        )
        
        (var-set goal-counter new-goal-id)
        (ok new-goal-id)
    )
)

(define-public (purchase-offset (facility-id uint) (amount uint) (offset-type (string-ascii 50)) (registry (string-ascii 100)) (price uint))
    (let
        (
            (facility-data (unwrap! (get-facility facility-id) err-not-found))
            (new-offset-id (+ (var-get offset-counter) u1))
        )
        (asserts! (is-facility-owner facility-id tx-sender) err-unauthorized)
        (asserts! (> amount u0) err-invalid-offset)
        (asserts! (> (len offset-type) u0) err-invalid-offset)
        
        (map-set carbon-offsets
            { offset-id: new-offset-id }
            {
                facility-id: facility-id,
                amount: amount,
                offset-type: offset-type,
                registry: registry,
                verified: false,
                purchase-price: price,
                retirement-date: u0,
                purchased-by: tx-sender
            }
        )
        
        (var-set offset-counter new-offset-id)
        (var-set total-offsets (+ (var-get total-offsets) amount))
        (ok new-offset-id)
    )
)

(define-public (verify-offset (offset-id uint))
    (let
        (
            (offset-data (unwrap! (get-carbon-offset offset-id) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (not (get verified offset-data)) err-already-exists)
        
        (map-set carbon-offsets
            { offset-id: offset-id }
            (merge offset-data { verified: true, retirement-date: block-height })
        )
        (ok true)
    )
)

(define-public (add-supply-chain-partner (facility-id uint) (partner-name (string-ascii 100)) (emissions uint) (score uint))
    (let
        (
            (facility-data (unwrap! (get-facility facility-id) err-not-found))
            (new-partner-id (+ (var-get partner-counter) u1))
        )
        (asserts! (is-facility-owner facility-id tx-sender) err-unauthorized)
        (asserts! (> (len partner-name) u0) err-invalid-amount)
        (asserts! (<= score u100) err-invalid-amount)
        
        (map-set supply-chain-partners
            { partner-id: new-partner-id }
            {
                facility-id: facility-id,
                partner-name: partner-name,
                emissions-contribution: emissions,
                sustainability-score: score,
                active: true,
                added-by: tx-sender
            }
        )
        
        (var-set partner-counter new-partner-id)
        (ok new-partner-id)
    )
)

(define-public (generate-report (facility-id uint) (period-start uint) (period-end uint))
    (let
        (
            (facility-data (unwrap! (get-facility facility-id) err-not-found))
            (new-report-id (+ (var-get report-counter) u1))
            (total-facility-emissions (get total-emissions facility-data))
        )
        (asserts! (is-facility-owner facility-id tx-sender) err-unauthorized)
        (asserts! (< period-start period-end) err-invalid-period)
        (asserts! (<= period-end block-height) err-invalid-period)
        
        (map-set sustainability-reports
            { report-id: new-report-id }
            {
                facility-id: facility-id,
                reporting-period-start: period-start,
                reporting-period-end: period-end,
                total-emissions: total-facility-emissions,
                total-offsets: u0,
                net-emissions: total-facility-emissions,
                goals-met: u0,
                generated-by: tx-sender,
                generation-timestamp: block-height
            }
        )
        
        (var-set report-counter new-report-id)
        (ok new-report-id)
    )
)

(define-public (update-facility-status (facility-id uint) (active bool))
    (let
        (
            (facility-data (unwrap! (get-facility facility-id) err-not-found))
        )
        (asserts! (is-facility-owner facility-id tx-sender) err-unauthorized)
        
        (map-set facilities
            { facility-id: facility-id }
            (merge facility-data { active: active })
        )
        (ok true)
    )
)

(define-public (verify-emission-record (record-id uint))
    (let
        (
            (record-data (unwrap! (get-emission-record record-id) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        
        (map-set emission-records
            { record-id: record-id }
            (merge record-data { verified: true })
        )
        (ok true)
    )
)

(define-public (update-goal-progress (goal-id uint) (progress uint))
    (let
        (
            (goal-data (unwrap! (get-reduction-goal goal-id) err-not-found))
            (facility-id (get facility-id goal-data))
        )
        (asserts! (is-facility-owner facility-id tx-sender) err-unauthorized)
        (asserts! (<= progress u100) err-invalid-goal)
        
        (map-set reduction-goals
            { goal-id: goal-id }
            (merge goal-data { current-progress: progress })
        )
        (ok true)
    )
)

