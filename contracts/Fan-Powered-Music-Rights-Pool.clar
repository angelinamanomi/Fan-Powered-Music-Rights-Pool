(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_ARTIST_NOT_FOUND (err u101))
(define-constant ERR_INSUFFICIENT_FUNDS (err u102))
(define-constant ERR_INVALID_AMOUNT (err u103))
(define-constant ERR_POOL_NOT_FOUND (err u104))
(define-constant ERR_ALREADY_INVESTED (err u105))
(define-constant ERR_NOT_INVESTOR (err u106))
(define-constant ERR_ROYALTY_PERIOD_ACTIVE (err u107))
(define-constant MIN_INVESTMENT u1000000)
(define-constant ROYALTY_DISTRIBUTION_PERIOD u144)

(define-constant ERR_REFUND_NOT_ALLOWED (err u109))
(define-constant ERR_ALREADY_REFUNDED (err u110))

(define-data-var next-artist-id uint u1)
(define-data-var next-pool-id uint u1)

(define-map artists
  {artist-id: uint}
  {
    wallet: principal,
    name: (string-ascii 50),
    created-at: uint,
    total-raised: uint,
    active: bool
  }
)

(define-map investment-pools
  {pool-id: uint}
  {
    artist-id: uint,
    target-amount: uint,
    current-amount: uint,
    end-block: uint,
    active: bool,
    royalty-rate: uint
  }
)

(define-map pool-investments
  {pool-id: uint, investor: principal}
  {
    amount: uint,
    invested-at: uint
  }
)

(define-map artist-royalties
  {artist-id: uint, period: uint}
  {
    total-royalties: uint,
    distributed: bool,
    period-start: uint
  }
)

(define-map investor-claims
  {investor: principal, pool-id: uint, period: uint}
  {
    amount: uint,
    claimed: bool
  }
)

(define-public (register-artist (name (string-ascii 50)))
  (let
    (
      (artist-id (var-get next-artist-id))
    )
    (map-set artists {artist-id: artist-id}
      {
        wallet: tx-sender,
        name: name,
        created-at: stacks-block-height,
        total-raised: u0,
        active: true
      }
    )
    (var-set next-artist-id (+ artist-id u1))
    (ok artist-id)
  )
)

(define-public (create-investment-pool (artist-id uint) (target-amount uint) (duration-blocks uint) (royalty-rate uint))
  (let
    (
      (artist (unwrap! (map-get? artists {artist-id: artist-id}) ERR_ARTIST_NOT_FOUND))
      (pool-id (var-get next-pool-id))
    )
    (asserts! (is-eq (get wallet artist) tx-sender) ERR_UNAUTHORIZED)
    (asserts! (> target-amount u0) ERR_INVALID_AMOUNT)
    (asserts! (<= royalty-rate u100) ERR_INVALID_AMOUNT)
    (map-set investment-pools {pool-id: pool-id}
      {
        artist-id: artist-id,
        target-amount: target-amount,
        current-amount: u0,
        end-block: (+ stacks-block-height duration-blocks),
        active: true,
        royalty-rate: royalty-rate
      }
    )
    (var-set next-pool-id (+ pool-id u1))
    (ok pool-id)
  )
)

(define-public (invest-in-pool (pool-id uint) (amount uint))
  (let
    (
      (pool (unwrap! (map-get? investment-pools {pool-id: pool-id}) ERR_POOL_NOT_FOUND))
      (existing-investment (map-get? pool-investments {pool-id: pool-id, investor: tx-sender}))
    )
    (asserts! (get active pool) ERR_POOL_NOT_FOUND)
    (asserts! (< stacks-block-height (get end-block pool)) ERR_ROYALTY_PERIOD_ACTIVE)
    (asserts! (>= amount MIN_INVESTMENT) ERR_INVALID_AMOUNT)
    (asserts! (is-none existing-investment) ERR_ALREADY_INVESTED)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (map-set pool-investments {pool-id: pool-id, investor: tx-sender}
      {
        amount: amount,
        invested-at: stacks-block-height
      }
    )
    
    (map-set investment-pools {pool-id: pool-id}
      (merge pool {current-amount: (+ (get current-amount pool) amount)})
    )
    
    (ok true)
  )
)

(define-public (deposit-royalties (artist-id uint) (amount uint))
  (let
    (
      (artist (unwrap! (map-get? artists {artist-id: artist-id}) ERR_ARTIST_NOT_FOUND))
      (current-period (/ stacks-block-height ROYALTY_DISTRIBUTION_PERIOD))
    )
    (asserts! (is-eq (get wallet artist) tx-sender) ERR_UNAUTHORIZED)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (map-set artist-royalties {artist-id: artist-id, period: current-period}
      {
        total-royalties: amount,
        distributed: false,
        period-start: stacks-block-height
      }
    )
    
    (ok true)
  )
)

(define-public (claim-royalty-share (pool-id uint) (period uint))
  (let
    (
      (pool (unwrap! (map-get? investment-pools {pool-id: pool-id}) ERR_POOL_NOT_FOUND))
      (investment (unwrap! (map-get? pool-investments {pool-id: pool-id, investor: tx-sender}) ERR_NOT_INVESTOR))
      (royalty-data (unwrap! (map-get? artist-royalties {artist-id: (get artist-id pool), period: period}) ERR_ARTIST_NOT_FOUND))
      (existing-claim (map-get? investor-claims {investor: tx-sender, pool-id: pool-id, period: period}))
      (investor-share (/ (* (get amount investment) (get total-royalties royalty-data)) (get current-amount pool)))
      (artist-royalty-cut (/ (* investor-share (get royalty-rate pool)) u100))
      (investor-payout (- investor-share artist-royalty-cut))
    )
    (asserts! (is-none existing-claim) ERR_ALREADY_INVESTED)
    (asserts! (not (get distributed royalty-data)) ERR_ROYALTY_PERIOD_ACTIVE)
    
    (map-set investor-claims {investor: tx-sender, pool-id: pool-id, period: period}
      {
        amount: investor-payout,
        claimed: true
      }
    )
    
    (try! (as-contract (stx-transfer? investor-payout tx-sender tx-sender)))
    
    (ok investor-payout)
  )
)

(define-public (withdraw-pool-funds (pool-id uint))
  (let
    (
      (pool (unwrap! (map-get? investment-pools {pool-id: pool-id}) ERR_POOL_NOT_FOUND))
      (artist (unwrap! (map-get? artists {artist-id: (get artist-id pool)}) ERR_ARTIST_NOT_FOUND))
    )
    (asserts! (is-eq (get wallet artist) tx-sender) ERR_UNAUTHORIZED)
    (asserts! (get active pool) ERR_POOL_NOT_FOUND)
    (asserts! (>= stacks-block-height (get end-block pool)) ERR_ROYALTY_PERIOD_ACTIVE)
    
    (map-set investment-pools {pool-id: pool-id}
      (merge pool {active: false})
    )
    
    (map-set artists {artist-id: (get artist-id pool)}
      (merge artist {total-raised: (+ (get total-raised artist) (get current-amount pool))})
    )
    
    (try! (as-contract (stx-transfer? (get current-amount pool) tx-sender (get wallet artist))))
    
    (ok (get current-amount pool))
  )
)

(define-read-only (get-artist (artist-id uint))
  (map-get? artists {artist-id: artist-id})
)

(define-read-only (get-pool (pool-id uint))
  (map-get? investment-pools {pool-id: pool-id})
)

(define-read-only (get-investment (pool-id uint) (investor principal))
  (map-get? pool-investments {pool-id: pool-id, investor: investor})
)

(define-read-only (get-royalty-data (artist-id uint) (period uint))
  (map-get? artist-royalties {artist-id: artist-id, period: period})
)

(define-read-only (get-investor-claim (investor principal) (pool-id uint) (period uint))
  (map-get? investor-claims {investor: investor, pool-id: pool-id, period: period})
)

(define-read-only (calculate-current-period)
  (/ stacks-block-height ROYALTY_DISTRIBUTION_PERIOD)
)

(define-read-only (get-pool-time-remaining (pool-id uint))
  (match (map-get? investment-pools {pool-id: pool-id})
    pool (if (> (get end-block pool) stacks-block-height)
           (some (- (get end-block pool) stacks-block-height))
           (some u0))
    none
  )
)

(define-map artist-reputation
  {artist-id: uint}
  {
    total-pools-created: uint,
    successful-pools: uint,
    total-royalties-paid: uint,
    reputation-score: uint,
    last-activity: uint
  }
)

(define-map artist-performance-history
  {artist-id: uint, pool-id: uint}
  {
    pool-completed: bool,
    royalties-paid: uint,
    completion-block: uint
  }
)

(define-read-only (get-artist-reputation (artist-id uint))
  (match (map-get? artist-reputation {artist-id: artist-id})
    rep (some rep)
    none
  )
)

(define-read-only (get-reputation-score (artist-id uint))
  (match (map-get? artist-reputation {artist-id: artist-id})
    rep (some (get reputation-score rep))
    (some u0)
  )
)

(define-read-only (calculate-reputation-score (artist-id uint))
  (let
    (
      (rep (default-to 
        {total-pools-created: u0, successful-pools: u0, total-royalties-paid: u0, reputation-score: u0, last-activity: u0}
        (map-get? artist-reputation {artist-id: artist-id})
      ))
      (success-rate (if (> (get total-pools-created rep) u0)
        (/ (* (get successful-pools rep) u100) (get total-pools-created rep))
        u0))
      (activity-bonus (if (< (- stacks-block-height (get last-activity rep)) u1008) u20 u0))
      (volume-score (if (> (get total-royalties-paid rep) u50) (/ (get total-royalties-paid rep) u10000000) u0))
    )
    (+ success-rate activity-bonus volume-score)
  )
)

(define-private (update-reputation-on-pool-creation (artist-id uint) (pool-id uint))
  (let
    (
      (current-rep (default-to 
        {total-pools-created: u0, successful-pools: u0, total-royalties-paid: u0, reputation-score: u0, last-activity: u0}
        (map-get? artist-reputation {artist-id: artist-id})
      ))
      (updated-rep (merge current-rep {
        total-pools-created: (+ (get total-pools-created current-rep) u1),
        last-activity: stacks-block-height
      }))
    )
    (map-set artist-reputation {artist-id: artist-id} 
      (merge updated-rep {reputation-score: (calculate-reputation-score artist-id)}))
    (map-set artist-performance-history {artist-id: artist-id, pool-id: pool-id}
      {pool-completed: false, royalties-paid: u0, completion-block: u0})
  )
)

(define-private (update-reputation-on-withdrawal (artist-id uint) (pool-id uint))
  (let
    (
      (current-rep (unwrap-panic (map-get? artist-reputation {artist-id: artist-id})))
      (updated-rep (merge current-rep {
        successful-pools: (+ (get successful-pools current-rep) u1),
        last-activity: stacks-block-height
      }))
    )
    (map-set artist-reputation {artist-id: artist-id}
      (merge updated-rep {reputation-score: (calculate-reputation-score artist-id)}))
    (map-set artist-performance-history {artist-id: artist-id, pool-id: pool-id}
      {pool-completed: true, royalties-paid: u0, completion-block: stacks-block-height})
  )
)

(define-private (update-reputation-on-royalty (artist-id uint) (amount uint))
  (let
    (
      (current-rep (unwrap-panic (map-get? artist-reputation {artist-id: artist-id})))
      (updated-rep (merge current-rep {
        total-royalties-paid: (+ (get total-royalties-paid current-rep) amount),
        last-activity: stacks-block-height
      }))
    )
    (map-set artist-reputation {artist-id: artist-id}
      (merge updated-rep {reputation-score: (calculate-reputation-score artist-id)}))
  )
)

(define-constant ERR_PORTFOLIO_LIMIT (err u108))

(define-map investor-portfolio
  {investor: principal, index: uint}
  {
    pool-id: uint,
    artist-id: uint,
    amount-invested: uint,
    joined-at: uint
  }
)

(define-map investor-stats
  {investor: principal}
  {
    total-pools: uint,
    total-invested: uint,
    total-claimed: uint,
    unique-artists: uint,
    first-investment: uint
  }
)

(define-map investor-artist-set
  {investor: principal, artist-id: uint}
  {exists: bool}
)

(define-private (add-to-portfolio (investor principal) (pool-id uint) (artist-id uint) (amount uint))
  (let
    (
      (stats (default-to 
        {total-pools: u0, total-invested: u0, total-claimed: u0, unique-artists: u0, first-investment: stacks-block-height}
        (map-get? investor-stats {investor: investor})
      ))
      (is-new-artist (is-none (map-get? investor-artist-set {investor: investor, artist-id: artist-id})))
    )
    (map-set investor-portfolio {investor: investor, index: (get total-pools stats)}
      {pool-id: pool-id, artist-id: artist-id, amount-invested: amount, joined-at: stacks-block-height}
    )
    (if is-new-artist
      (map-set investor-artist-set {investor: investor, artist-id: artist-id} {exists: true})
      true
    )
    (map-set investor-stats {investor: investor}
      (merge stats {
        total-pools: (+ (get total-pools stats) u1),
        total-invested: (+ (get total-invested stats) amount),
        unique-artists: (if is-new-artist (+ (get unique-artists stats) u1) (get unique-artists stats))
      })
    )
  )
)

(define-read-only (get-portfolio-stats (investor principal))
  (map-get? investor-stats {investor: investor})
)

(define-read-only (get-portfolio-entry (investor principal) (index uint))
  (map-get? investor-portfolio {investor: investor, index: index})
)

(define-public (refund-underfunded-investment (pool-id uint))
  (let
    (
      (pool (unwrap! (map-get? investment-pools {pool-id: pool-id}) ERR_POOL_NOT_FOUND))
      (investment (unwrap! (map-get? pool-investments {pool-id: pool-id, investor: tx-sender}) ERR_NOT_INVESTOR))
      (refund-amount (get amount investment))
      (new-pool-amount (- (get current-amount pool) refund-amount))
    )
    (asserts! (get active pool) ERR_REFUND_NOT_ALLOWED)
    (asserts! (>= stacks-block-height (get end-block pool)) ERR_REFUND_NOT_ALLOWED)
    (asserts! (< (get current-amount pool) (get target-amount pool)) ERR_REFUND_NOT_ALLOWED)
    (asserts! (> refund-amount u0) ERR_ALREADY_REFUNDED)
    
    (map-set investment-pools {pool-id: pool-id}
      (merge pool {current-amount: new-pool-amount})
    )
    
    (map-set pool-investments {pool-id: pool-id, investor: tx-sender}
      (merge investment {amount: u0})
    )
    
    (try! (as-contract (stx-transfer? refund-amount tx-sender tx-sender)))
    
    (ok refund-amount)
  )
)

(define-read-only (is-pool-underfunded (pool-id uint))
  (match (map-get? investment-pools {pool-id: pool-id})
    pool (if (and 
               (get active pool)
               (>= stacks-block-height (get end-block pool))
               (< (get current-amount pool) (get target-amount pool)))
            (some true)
            (some false))
    none
  )
)

(define-read-only (get-refundable-amount (pool-id uint) (investor principal))
  (match (map-get? investment-pools {pool-id: pool-id})
    pool (if (and 
               (get active pool)
               (>= stacks-block-height (get end-block pool))
               (< (get current-amount pool) (get target-amount pool)))
            (match (map-get? pool-investments {pool-id: pool-id, investor: investor})
              investment (some (get amount investment))
              none)
            none)
    none
  )
)
