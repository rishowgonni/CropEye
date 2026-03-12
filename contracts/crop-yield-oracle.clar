;; CropEye - Crop Yield Oracle Smart Contract
;; Aggregates verified harvest data from multiple sources
;; Provides reliable agricultural yield information for DeFi and insurance applications

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-AUTHORIZED (err u101))
(define-constant ERR-INVALID-DATA (err u102))
(define-constant ERR-SOURCE-NOT-FOUND (err u103))
(define-constant ERR-ALREADY-EXISTS (err u104))
(define-constant ERR-INSUFFICIENT-VALIDATIONS (err u105))
(define-constant ERR-INVALID-PRICE (err u106))
(define-constant ERR-RECORD-NOT-FOUND (err u107))
(define-constant MIN-VALIDATIONS u3)
(define-constant MAX-YIELD-PER-HECTARE u50000) ;; 50 tons per hectare max
(define-constant MIN-REPUTATION u0)
(define-constant MAX-REPUTATION u100)

;; Data Variables
(define-data-var contract-admin principal CONTRACT-OWNER)
(define-data-var next-source-id uint u1)
(define-data-var next-record-id uint u1)
(define-data-var next-price-id uint u1)
(define-data-var total-data-sources uint u0)
(define-data-var emergency-pause bool false)

;; Data Source Structure
(define-map data-sources
  { source-id: uint }
  {
    owner: principal,
    name: (string-ascii 64),
    location: (string-ascii 32),
    reputation: uint,
    active: bool,
    registration-block: uint,
    total-submissions: uint,
    validated-submissions: uint
  }
)

;; Crop Yield Records
(define-map crop-records
  { record-id: uint }
  {
    source-id: uint,
    crop-type: (string-ascii 32),
    location: (string-ascii 64),
    yield-per-hectare: uint, ;; in kg
    total-area: uint, ;; in hectares
    harvest-date: uint, ;; block height
    weather-conditions: (string-ascii 64),
    farming-method: (string-ascii 32),
    quality-grade: (string-ascii 16),
    validated: bool,
    validation-count: uint,
    submission-block: uint
  }
)

;; Validation Records
(define-map validations
  { record-id: uint, validator-id: uint }
  {
    validator: principal,
    validation-block: uint,
    accuracy-score: uint, ;; 0-100
    notes: (string-ascii 128)
  }
)

;; Price Data for Commodities
(define-map commodity-prices
  { price-id: uint }
  {
    commodity: (string-ascii 32),
    price-per-kg: uint, ;; in micro-STX
    currency: (string-ascii 8),
    update-date: uint,
    data-source: uint,
    volume: uint
  }
)

;; Latest prices by commodity
(define-map latest-prices
  { commodity: (string-ascii 32) }
  { price-id: uint }
)

;; Regional aggregated data
(define-map regional-data
  { region: (string-ascii 32), crop-type: (string-ascii 32), period: uint }
  {
    total-yield: uint,
    total-area: uint,
    average-yield: uint,
    number-of-records: uint,
    last-updated: uint
  }
)

;; Source authorization mapping
(define-map authorized-sources
  { source: principal }
  { authorized: bool }
)

;; Source ID by owner mapping for efficient lookup
(define-map source-by-owner
  { owner: principal }
  { source-id: uint }
)

;; Public Functions

;; Register a new data source
(define-public (register-data-source (name (string-ascii 64)) (location (string-ascii 32)))
  (let
    (
      (source-id (var-get next-source-id))
      (caller tx-sender)
    )
    (asserts! (not (var-get emergency-pause)) ERR-NOT-AUTHORIZED)
    (asserts! (> (len name) u0) ERR-INVALID-DATA)
    (asserts! (> (len location) u0) ERR-INVALID-DATA)
    
    ;; Create the data source record and update all mappings
    (begin
      (map-set data-sources
        { source-id: source-id }
        {
          owner: caller,
          name: name,
          location: location,
          reputation: u50, ;; Starting reputation
          active: true,
          registration-block: stacks-block-height,
          total-submissions: u0,
          validated-submissions: u0
        }
      )
      
      ;; Authorize the source
      (map-set authorized-sources
        { source: caller }
        { authorized: true }
      )
      
      ;; Store source ID by owner for efficient lookup
      (map-set source-by-owner
        { owner: caller }
        { source-id: source-id }
      )
      
      ;; Update counters
      (var-set next-source-id (+ source-id u1))
      (var-set total-data-sources (+ (var-get total-data-sources) u1))
      
      (ok source-id)
    )
  )
)

;; Submit crop yield data
(define-public (submit-yield-data 
  (crop-type (string-ascii 32))
  (location (string-ascii 64))
  (yield-per-hectare uint)
  (total-area uint)
  (weather-conditions (string-ascii 64))
  (farming-method (string-ascii 32))
  (quality-grade (string-ascii 16))
)
  (let
    (
      (record-id (var-get next-record-id))
      (caller tx-sender)
      (source-result (get-source-by-owner caller))
    )
    (asserts! (not (var-get emergency-pause)) ERR-NOT-AUTHORIZED)
    (asserts! (is-some source-result) ERR-SOURCE-NOT-FOUND)
    (asserts! (> yield-per-hectare u0) ERR-INVALID-DATA)
    (asserts! (<= yield-per-hectare MAX-YIELD-PER-HECTARE) ERR-INVALID-DATA)
    (asserts! (> total-area u0) ERR-INVALID-DATA)
    (asserts! (> (len crop-type) u0) ERR-INVALID-DATA)
    
    (let
      (
        (source-info (unwrap-panic source-result))
        (source-id (get source-id source-info))
      )
      ;; Create the crop record and update statistics
      (begin
        (map-set crop-records
          { record-id: record-id }
          {
            source-id: source-id,
            crop-type: crop-type,
            location: location,
            yield-per-hectare: yield-per-hectare,
            total-area: total-area,
            harvest-date: stacks-block-height,
            weather-conditions: weather-conditions,
            farming-method: farming-method,
            quality-grade: quality-grade,
            validated: false,
            validation-count: u0,
            submission-block: stacks-block-height
          }
        )
        
        ;; Update source statistics and counters
        (update-source-submissions source-id)
        (var-set next-record-id (+ record-id u1))
        (ok record-id)
      )
    )
  )
)

;; Validate submitted data
(define-public (validate-data (record-id uint) (accuracy-score uint) (notes (string-ascii 128)))
  (let
    (
      (caller tx-sender)
      (validator-result (get-source-by-owner caller))
      (record (map-get? crop-records { record-id: record-id }))
    )
    (asserts! (not (var-get emergency-pause)) ERR-NOT-AUTHORIZED)
    (asserts! (is-some validator-result) ERR-SOURCE-NOT-FOUND)
    (asserts! (is-some record) ERR-RECORD-NOT-FOUND)
    (asserts! (<= accuracy-score u100) ERR-INVALID-DATA)
    
    (let
      (
        (validator-info (unwrap-panic validator-result))
        (validator-id (get source-id validator-info))
        (record-info (unwrap-panic record))
        (existing-validation (map-get? validations { record-id: record-id, validator-id: validator-id }))
      )
      ;; Ensure validator hasn't already validated this record
      (asserts! (is-none existing-validation) ERR-ALREADY-EXISTS)
      ;; Ensure validator isn't validating their own submission
      (asserts! (not (is-eq validator-id (get source-id record-info))) ERR-NOT-AUTHORIZED)
      
      ;; Update validation count and status
      (let
        (
          (new-count (+ (get validation-count record-info) u1))
          (is-validated (>= new-count MIN-VALIDATIONS))
        )
        ;; Create validation record
        (map-set validations
          { record-id: record-id, validator-id: validator-id }
          {
            validator: caller,
            validation-block: stacks-block-height,
            accuracy-score: accuracy-score,
            notes: notes
          }
        )
        
        ;; Update crop record
        (map-set crop-records
          { record-id: record-id }
          (merge record-info {
            validation-count: new-count,
            validated: is-validated
          })
        )
        
        ;; Update source reputation if validated and return result
        (if is-validated
          (update-source-reputation (get source-id record-info) accuracy-score)
          (ok true)
        )
      )
    )
  )
)

;; Update commodity price data
(define-public (update-price-data 
  (commodity (string-ascii 32))
  (price-per-kg uint)
  (currency (string-ascii 8))
  (volume uint)
)
  (let
    (
      (price-id (var-get next-price-id))
      (caller tx-sender)
      (source-result (get-source-by-owner caller))
    )
    (asserts! (not (var-get emergency-pause)) ERR-NOT-AUTHORIZED)
    (asserts! (is-some source-result) ERR-SOURCE-NOT-FOUND)
    (asserts! (> price-per-kg u0) ERR-INVALID-PRICE)
    (asserts! (> (len commodity) u0) ERR-INVALID-DATA)
    
    (let
      (
        (source-info (unwrap-panic source-result))
        (source-id (get source-id source-info))
      )
      ;; Create price record and update mappings
      (begin
        (map-set commodity-prices
          { price-id: price-id }
          {
            commodity: commodity,
            price-per-kg: price-per-kg,
            currency: currency,
            update-date: stacks-block-height,
            data-source: source-id,
            volume: volume
          }
        )
        
        ;; Update latest price mapping
        (map-set latest-prices
          { commodity: commodity }
          { price-id: price-id }
        )
        
        ;; Update counter
        (var-set next-price-id (+ price-id u1))
        
        (ok price-id)
      )
    )
  )
)

;; Admin function to pause/unpause contract
(define-public (set-emergency-pause (paused bool))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-OWNER-ONLY)
    (var-set emergency-pause paused)
    (ok paused)
  )
)

;; Admin function to update contract admin
(define-public (set-contract-admin (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-OWNER-ONLY)
    (var-set contract-admin new-admin)
    (ok new-admin)
  )
)

;; Read-Only Functions

;; Get data source information
(define-read-only (get-data-source-info (source-id uint))
  (map-get? data-sources { source-id: source-id })
)

;; Get crop record information
(define-read-only (get-crop-record (record-id uint))
  (map-get? crop-records { record-id: record-id })
)

;; Get latest price for a commodity
(define-read-only (get-latest-price (commodity (string-ascii 32)))
  (match (map-get? latest-prices { commodity: commodity })
    price-ref (map-get? commodity-prices { price-id: (get price-id price-ref) })
    none
  )
)

;; Get validation information
(define-read-only (get-validation (record-id uint) (validator-id uint))
  (map-get? validations { record-id: record-id, validator-id: validator-id })
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  {
    total-sources: (var-get total-data-sources),
    next-record-id: (var-get next-record-id),
    contract-admin: (var-get contract-admin),
    emergency-pause: (var-get emergency-pause)
  }
)

;; Check if source is authorized
(define-read-only (is-source-authorized (source principal))
  (default-to false (get authorized (map-get? authorized-sources { source: source })))
)

;; Get regional data
(define-read-only (get-regional-data (region (string-ascii 32)) (crop-type (string-ascii 32)) (period uint))
  (map-get? regional-data { region: region, crop-type: crop-type, period: period })
)

;; Private Helper Functions

;; Get source by owner using efficient lookup
(define-private (get-source-by-owner (owner principal))
  (match (map-get? source-by-owner { owner: owner })
    source-ref
      (let
        (
          (source-id (get source-id source-ref))
          (source-info (map-get? data-sources { source-id: source-id }))
        )
        (if (is-some source-info)
          (some { source-id: source-id, source-info: (unwrap-panic source-info) })
          none
        )
      )
    none
  )
)

;; Update source submission count
(define-private (update-source-submissions (source-id uint))
  (match (map-get? data-sources { source-id: source-id })
    source-info
      (begin
        (map-set data-sources
          { source-id: source-id }
          (merge source-info {
            total-submissions: (+ (get total-submissions source-info) u1)
          })
        )
        true
      )
    false
  )
)

;; Update source reputation
(define-private (update-source-reputation (source-id uint) (score uint))
  (match (map-get? data-sources { source-id: source-id })
    source-info
      (let
        (
          (current-rep (get reputation source-info))
          (validated-subs (get validated-submissions source-info))
          (new-validated-subs (+ validated-subs u1))
          ;; Simple moving average for reputation
          (new-reputation (/ (+ (* current-rep validated-subs) score) new-validated-subs))
        )
        (map-set data-sources
          { source-id: source-id }
          (merge source-info {
            reputation: new-reputation,
            validated-submissions: new-validated-subs
          })
        )
        (ok true)
      )
    (ok false)
  )
)
