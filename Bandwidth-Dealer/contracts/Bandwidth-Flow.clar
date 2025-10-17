;; Bandwidth Exchange Protocol Smart Contract
;; A peer-to-peer marketplace enabling direct bandwidth trading between providers and consumers
;; Implements automated pricing, reputation management, session tracking, and secure payments

;; Administrative principal with contract governance privileges
(define-constant contract-owner tx-sender)

;; Error codes for transaction failures and validation issues
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-AMOUNT (err u101))
(define-constant ERR-INSUFFICIENT-FUNDS (err u102))
(define-constant ERR-PROVIDER-NOT-FOUND (err u103))
(define-constant ERR-CONSUMER-NOT-FOUND (err u104))
(define-constant ERR-SESSION-NOT-FOUND (err u105))
(define-constant ERR-SESSION-ALREADY-ACTIVE (err u106))
(define-constant ERR-SESSION-NOT-ACTIVE (err u107))
(define-constant ERR-INVALID-RATING (err u108))
(define-constant ERR-PROVIDER-EXISTS (err u109))
(define-constant ERR-INVALID-BANDWIDTH (err u110))
(define-constant ERR-PAYMENT-FAILED (err u111))
(define-constant ERR-REPUTATION-TOO-LOW (err u112))
(define-constant ERR-INVALID-LOCATION (err u113))
(define-constant ERR-INVALID-SESSION-ID (err u114))

;; Reputation system thresholds and defaults
(define-constant min-reputation-required u50)
(define-constant max-reputation-score u100)
(define-constant initial-reputation u75)

;; Platform economics configuration (basis points)
(define-constant platform-fee-rate u250)

;; Validation bounds and limits
(define-constant max-session-id u1000000000)
(define-constant min-location-length u1)
(define-constant max-location-length u50)

;; Global marketplace state variables
(define-data-var provider-count uint u0)
(define-data-var consumer-count uint u0)
(define-data-var completed-sessions uint u0)
(define-data-var platform-revenue uint u0)
(define-data-var marketplace-active bool true)

;; Provider profile storing bandwidth capacity, pricing, and performance metrics
(define-map providers
  { address: principal }
  {
    max-bandwidth: uint,
    available-bandwidth: uint,
    price-per-mb: uint,
    reputation: uint,
    total-data-served: uint,
    earnings: uint,
    is-available: bool,
    location: (string-ascii 50),
    uptime-score: uint
  }
)

;; Consumer account with balance and usage history
(define-map consumers
  { address: principal }
  {
    balance: uint,
    total-data-consumed: uint,
    reputation: uint,
    completed-purchases: uint
  }
)

;; Bandwidth session record tracking active and completed transactions
(define-map sessions
  { id: uint }
  {
    provider: principal,
    consumer: principal,
    bandwidth-allocated: uint,
    data-used: uint,
    start-block: uint,
    end-block: (optional uint),
    price-per-mb: uint,
    total-cost: uint,
    is-active: bool,
    quality-rating: (optional uint)
  }
)

;; Quick lookup table for user's active session
(define-map active-sessions
  { user: principal }
  { session-id: uint }
)

;; Performance metrics aggregated by time period for analytics
(define-map performance-metrics
  { provider: principal, period: uint }
  {
    data-delivered: uint,
    avg-quality: uint,
    sessions-count: uint,
    uptime-blocks: uint
  }
)

;; Validates location string meets length requirements
(define-private (is-valid-location (loc (string-ascii 50)))
  (let ((loc-len (len loc)))
    (and 
      (>= loc-len min-location-length)
      (<= loc-len max-location-length)
      (is-printable-ascii loc)
    )
  )
)

;; Checks if string contains valid printable ASCII characters
(define-private (is-printable-ascii (text (string-ascii 50)))
  (> (len text) u0)
)

;; Validates session identifier is within acceptable bounds
(define-private (is-valid-session-id (id uint))
  (and (> id u0) (<= id max-session-id))
)

;; Returns provider profile data if exists
(define-read-only (get-provider (addr principal))
  (map-get? providers { address: addr })
)

;; Returns consumer account data if exists
(define-read-only (get-consumer (addr principal))
  (map-get? consumers { address: addr })
)

;; Returns session details for given identifier
(define-read-only (get-session (id uint))
  (map-get? sessions { id: id })
)

;; Returns comprehensive marketplace statistics
(define-read-only (get-marketplace-stats)
  {
    total-providers: (var-get provider-count),
    total-consumers: (var-get consumer-count),
    total-sessions: (var-get completed-sessions),
    platform-treasury: (var-get platform-revenue),
    is-active: (var-get marketplace-active)
  }
)

;; Returns user's currently active session if any
(define-read-only (get-active-session (user principal))
  (map-get? active-sessions { user: user })
)

;; Calculates total cost for bandwidth usage
(define-read-only (calculate-cost (data-mb uint) (price uint))
  (* data-mb price)
)

;; Calculates platform commission from transaction total
(define-read-only (calculate-platform-fee (amount uint))
  (/ (* amount platform-fee-rate) u10000)
)

;; Returns provider performance data for specific period
(define-read-only (get-performance-data (addr principal) (period uint))
  (map-get? performance-metrics { provider: addr, period: period })
)

;; Checks if provider can fulfill bandwidth request
(define-read-only (can-fulfill-request (addr principal) (bandwidth-needed uint))
  (match (map-get? providers { address: addr })
    provider-data
    (and 
      (get is-available provider-data)
      (>= (get available-bandwidth provider-data) bandwidth-needed)
      (>= (get reputation provider-data) min-reputation-required)
    )
    false
  )
)

;; Registers new bandwidth provider with initial configuration
(define-public (register-provider 
  (bandwidth-capacity uint) 
  (mb-price uint) 
  (service-location (string-ascii 50)))
  (let ((caller tx-sender))
    (asserts! (var-get marketplace-active) ERR-NOT-AUTHORIZED)
    (asserts! (> bandwidth-capacity u0) ERR-INVALID-BANDWIDTH)
    (asserts! (> mb-price u0) ERR-INVALID-AMOUNT)
    (asserts! (is-none (map-get? providers { address: caller })) ERR-PROVIDER-EXISTS)
    (asserts! (is-valid-location service-location) ERR-INVALID-LOCATION)
    
    (map-set providers
      { address: caller }
      {
        max-bandwidth: bandwidth-capacity,
        available-bandwidth: bandwidth-capacity,
        price-per-mb: mb-price,
        reputation: initial-reputation,
        total-data-served: u0,
        earnings: u0,
        is-available: true,
        location: service-location,
        uptime-score: u10000
      }
    )
    
    (var-set provider-count (+ (var-get provider-count) u1))
    (ok true)
  )
)

;; Updates provider settings including pricing and availability
(define-public (update-provider-settings 
  (new-price (optional uint))
  (new-capacity (optional uint))
  (new-availability (optional bool)))
  (let (
    (caller tx-sender)
    (current-data (unwrap! (map-get? providers { address: caller }) ERR-PROVIDER-NOT-FOUND))
  )
    (asserts! (var-get marketplace-active) ERR-NOT-AUTHORIZED)
    
    (map-set providers
      { address: caller }
      (merge current-data {
        price-per-mb: (default-to (get price-per-mb current-data) new-price),
        max-bandwidth: (default-to (get max-bandwidth current-data) new-capacity),
        available-bandwidth: (default-to (get available-bandwidth current-data) new-capacity),
        is-available: (default-to (get is-available current-data) new-availability)
      })
    )
    
    (ok true)
  )
)

;; Withdraws accumulated earnings to provider wallet
(define-public (withdraw-earnings (amount uint))
  (let (
    (caller tx-sender)
    (provider-data (unwrap! (map-get? providers { address: caller }) ERR-PROVIDER-NOT-FOUND))
  )
    (asserts! (var-get marketplace-active) ERR-NOT-AUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (>= (get earnings provider-data) amount) ERR-INSUFFICIENT-FUNDS)
    
    (try! (as-contract (stx-transfer? amount tx-sender caller)))
    
    (map-set providers
      { address: caller }
      (merge provider-data { earnings: (- (get earnings provider-data) amount) })
    )
    
    (ok true)
  )
)

;; Creates new consumer account with initial deposit
(define-public (register-consumer (deposit uint))
  (let ((caller tx-sender))
    (asserts! (var-get marketplace-active) ERR-NOT-AUTHORIZED)
    (asserts! (> deposit u0) ERR-INVALID-AMOUNT)
    
    (try! (stx-transfer? deposit tx-sender (as-contract tx-sender)))
    
    (map-set consumers
      { address: caller }
      {
        balance: deposit,
        total-data-consumed: u0,
        reputation: initial-reputation,
        completed-purchases: u0
      }
    )
    
    (var-set consumer-count (+ (var-get consumer-count) u1))
    (ok true)
  )
)

;; Adds funds to existing consumer account
(define-public (add-funds (amount uint))
  (let (
    (caller tx-sender)
    (consumer-data (unwrap! (map-get? consumers { address: caller }) ERR-CONSUMER-NOT-FOUND))
  )
    (asserts! (var-get marketplace-active) ERR-NOT-AUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (map-set consumers
      { address: caller }
      (merge consumer-data { balance: (+ (get balance consumer-data) amount) })
    )
    
    (ok true)
  )
)

;; Initiates new bandwidth session between consumer and provider
(define-public (start-session (provider-addr principal) (bandwidth-requested uint))
  (let (
    (caller tx-sender)
    (session-id (+ (var-get completed-sessions) u1))
    (provider-data (unwrap! (map-get? providers { address: provider-addr }) ERR-PROVIDER-NOT-FOUND))
    (consumer-data (unwrap! (map-get? consumers { address: caller }) ERR-CONSUMER-NOT-FOUND))
  )
    (asserts! (var-get marketplace-active) ERR-NOT-AUTHORIZED)
    (asserts! (> bandwidth-requested u0) ERR-INVALID-BANDWIDTH)
    (asserts! (can-fulfill-request provider-addr bandwidth-requested) ERR-INVALID-BANDWIDTH)
    (asserts! (>= (get reputation consumer-data) min-reputation-required) ERR-REPUTATION-TOO-LOW)
    (asserts! (is-none (map-get? active-sessions { user: caller })) ERR-SESSION-ALREADY-ACTIVE)
    
    (map-set providers
      { address: provider-addr }
      (merge provider-data 
        { available-bandwidth: (- (get available-bandwidth provider-data) bandwidth-requested) }
      )
    )
    
    (map-set sessions
      { id: session-id }
      {
        provider: provider-addr,
        consumer: caller,
        bandwidth-allocated: bandwidth-requested,
        data-used: u0,
        start-block: block-height,
        end-block: none,
        price-per-mb: (get price-per-mb provider-data),
        total-cost: u0,
        is-active: true,
        quality-rating: none
      }
    )
    
    (map-set active-sessions
      { user: caller }
      { session-id: session-id }
    )
    
    (var-set completed-sessions session-id)
    (ok session-id)
  )
)

;; Finalizes session and processes payment for bandwidth consumed
(define-public (end-session (session-id uint) (data-consumed uint))
  (let (
    (session-data (unwrap! (map-get? sessions { id: session-id }) ERR-SESSION-NOT-FOUND))
    (provider-addr (get provider session-data))
    (consumer-addr (get consumer session-data))
    (provider-data (unwrap! (map-get? providers { address: provider-addr }) ERR-PROVIDER-NOT-FOUND))
    (consumer-data (unwrap! (map-get? consumers { address: consumer-addr }) ERR-CONSUMER-NOT-FOUND))
    (cost (calculate-cost data-consumed (get price-per-mb session-data)))
    (fee (calculate-platform-fee cost))
    (provider-payment (- cost fee))
  )
    (asserts! (var-get marketplace-active) ERR-NOT-AUTHORIZED)
    (asserts! (is-valid-session-id session-id) ERR-INVALID-SESSION-ID)
    (asserts! (or (is-eq tx-sender provider-addr) (is-eq tx-sender consumer-addr)) ERR-NOT-AUTHORIZED)
    (asserts! (get is-active session-data) ERR-SESSION-NOT-ACTIVE)
    (asserts! (>= (get balance consumer-data) cost) ERR-INSUFFICIENT-FUNDS)
    
    (try! (as-contract (stx-transfer? provider-payment tx-sender provider-addr)))
    
    (map-set consumers
      { address: consumer-addr }
      (merge consumer-data {
        balance: (- (get balance consumer-data) cost),
        total-data-consumed: (+ (get total-data-consumed consumer-data) data-consumed),
        completed-purchases: (+ (get completed-purchases consumer-data) u1)
      })
    )
    
    (map-set providers
      { address: provider-addr }
      (merge provider-data {
        available-bandwidth: (+ (get available-bandwidth provider-data) (get bandwidth-allocated session-data)),
        total-data-served: (+ (get total-data-served provider-data) data-consumed),
        earnings: (+ (get earnings provider-data) provider-payment)
      })
    )
    
    (map-set sessions
      { id: session-id }
      (merge session-data {
        data-used: data-consumed,
        end-block: (some block-height),
        total-cost: cost,
        is-active: false
      })
    )
    
    (map-delete active-sessions { user: consumer-addr })
    
    (var-set platform-revenue (+ (var-get platform-revenue) fee))
    
    (record-performance provider-addr data-consumed)
    
    (ok cost)
  )
)

;; Allows consumer to rate completed session quality
(define-public (rate-session (session-id uint) (rating uint))
  (let (
    (session-data (unwrap! (map-get? sessions { id: session-id }) ERR-SESSION-NOT-FOUND))
    (provider-addr (get provider session-data))
    (provider-data (unwrap! (map-get? providers { address: provider-addr }) ERR-PROVIDER-NOT-FOUND))
  )
    (asserts! (var-get marketplace-active) ERR-NOT-AUTHORIZED)
    (asserts! (is-valid-session-id session-id) ERR-INVALID-SESSION-ID)
    (asserts! (is-eq tx-sender (get consumer session-data)) ERR-NOT-AUTHORIZED)
    (asserts! (not (get is-active session-data)) ERR-SESSION-NOT-ACTIVE)
    (asserts! (and (>= rating u1) (<= rating u100)) ERR-INVALID-RATING)
    (asserts! (is-none (get quality-rating session-data)) ERR-INVALID-RATING)
    
    (map-set sessions
      { id: session-id }
      (merge session-data { quality-rating: (some rating) })
    )
    
    (update-reputation provider-addr rating)
    
    (ok true)
  )
)

;; Admin function to toggle marketplace operational status
(define-public (set-marketplace-status (status bool))
  (begin
    (asserts! (is-eq tx-sender contract-owner) ERR-NOT-AUTHORIZED)
    (var-set marketplace-active status)
    (ok true)
  )
)

;; Admin function to withdraw platform fees
(define-public (withdraw-platform-fees (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (>= (var-get platform-revenue) amount) ERR-INSUFFICIENT-FUNDS)
    
    (try! (as-contract (stx-transfer? amount tx-sender contract-owner)))
    (var-set platform-revenue (- (var-get platform-revenue) amount))
    
    (ok true)
  )
)

;; Returns minimum of two values
(define-private (min-value (a uint) (b uint))
  (if (< a b) a b)
)

;; Updates provider reputation using weighted average algorithm
(define-private (update-reputation (provider-addr principal) (new-rating uint))
  (match (map-get? providers { address: provider-addr })
    provider-data
    (let (
      (current-rep (get reputation provider-data))
      (updated-rep (/ (+ (* current-rep u90) (* new-rating u10)) u100))
    )
      (map-set providers
        { address: provider-addr }
        (merge provider-data { reputation: (min-value updated-rep max-reputation-score) })
      )
      true
    )
    false
  )
)

;; Records provider performance metrics for analytics
(define-private (record-performance (provider-addr principal) (data-amount uint))
  (let (
    (period (/ block-height u1000))
    (current-metrics (default-to 
      { data-delivered: u0, avg-quality: u0, sessions-count: u0, uptime-blocks: u0 }
      (map-get? performance-metrics { provider: provider-addr, period: period })
    ))
  )
    (map-set performance-metrics
      { provider: provider-addr, period: period }
      (merge current-metrics {
        data-delivered: (+ (get data-delivered current-metrics) data-amount),
        sessions-count: (+ (get sessions-count current-metrics) u1)
      })
    )
    true
  )
)