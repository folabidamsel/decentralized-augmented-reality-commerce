;; Creator Monetization Engine Smart Contract
;; Enables AR creators to monetize virtual experiences and manage brand partnerships
;; Calculates fair revenue sharing and tracks content performance metrics

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u400))
(define-constant ERR_CREATOR_NOT_FOUND (err u401))
(define-constant ERR_PARTNERSHIP_NOT_FOUND (err u402))
(define-constant ERR_INVALID_DATA (err u403))
(define-constant ERR_INSUFFICIENT_FUNDS (err u404))
(define-constant ERR_ALREADY_EXISTS (err u405))
(define-constant ERR_CONTRACT_EXPIRED (err u406))

;; Data Variables
(define-data-var next-creator-id uint u1)
(define-data-var next-partnership-id uint u1)
(define-data-var next-payout-id uint u1)
(define-data-var platform-fee-percentage uint u10) ;; 10% platform fee
(define-data-var total-creators uint u0)
(define-data-var total-revenue-distributed uint u0)

;; Data Maps

;; Creator profiles and monetization data
(define-map creators 
  { creator-id: uint }
  {
    creator-address: principal,
    username: (string-ascii 50),
    bio: (string-ascii 300),
    specialties: (list 5 (string-ascii 30)), ;; "fashion", "beauty", "home", etc.
    portfolio-urls: (string-ascii 400), ;; JSON array of portfolio links
    total-experiences: uint,
    total-revenue: uint,
    average-rating: uint, ;; 1-100 scale
    total-ratings: uint,
    tier: (string-ascii 20), ;; "bronze", "silver", "gold", "platinum"
    verification-status: bool,
    joined-block: uint,
    active: bool
  }
)

;; Brand partnership contracts
(define-map brand-partnerships 
  { partnership-id: uint }
  {
    brand-address: principal,
    creator-address: principal,
    partnership-type: (string-ascii 30), ;; "sponsored", "revenue-share", "exclusive"
    contract-terms: (string-ascii 500),
    revenue-split-creator: uint, ;; Percentage * 100
    revenue-split-brand: uint, ;; Percentage * 100
    minimum-engagement: uint,
    bonus-thresholds: (list 3 uint), ;; Engagement targets for bonuses
    bonus-amounts: (list 3 uint), ;; STX amounts for bonuses
    start-block: uint,
    end-block: uint,
    total-earned: uint,
    status: (string-ascii 20), ;; "active", "completed", "terminated"
    performance-metrics: (string-ascii 300) ;; JSON metrics data
  }
)

;; Revenue sharing and payout tracking
(define-map revenue-payouts 
  { payout-id: uint }
  {
    creator-address: principal,
    partnership-id: uint,
    revenue-source: (string-ascii 50), ;; "purchase", "engagement", "bonus"
    gross-amount: uint,
    platform-fee: uint,
    creator-share: uint,
    brand-share: uint,
    payout-block: uint,
    transaction-hash: (string-ascii 64),
    status: (string-ascii 20) ;; "pending", "completed", "failed"
  }
)

;; Content performance tracking
(define-map content-performance 
  { creator-address: principal, content-id: uint }
  {
    content-type: (string-ascii 30), ;; "ar-experience", "ar-filter", "3d-model"
    title: (string-ascii 100),
    views: uint,
    interactions: uint,
    shares: uint,
    purchases-generated: uint,
    revenue-generated: uint,
    engagement-rate: uint, ;; Percentage * 100
    viral-score: uint,
    created-block: uint,
    last-updated: uint
  }
)

;; Creator ratings and reviews
(define-map creator-ratings 
  { creator-address: principal, rater-address: principal }
  {
    rating: uint, ;; 1-100 scale
    review-text: (string-ascii 300),
    partnership-id: uint,
    created-block: uint,
    helpful-votes: uint
  }
)

;; Innovation rewards and incentives
(define-map innovation-rewards 
  { reward-id: uint }
  {
    creator-address: principal,
    innovation-type: (string-ascii 50), ;; "viral-content", "tech-breakthrough", "trend-setter"
    reward-amount: uint,
    description: (string-ascii 200),
    awarded-block: uint,
    performance-data: (string-ascii 300),
    claimed: bool
  }
)

;; Creator address to ID mapping
(define-map creator-addresses 
  { creator-address: principal }
  { creator-id: uint }
)

;; Brand collaboration marketplace
(define-map collaboration-offers 
  { offer-id: uint }
  {
    brand-address: principal,
    target-categories: (list 3 (string-ascii 30)),
    budget-range: (string-ascii 50), ;; "1000-5000 STX"
    project-description: (string-ascii 400),
    requirements: (string-ascii 300),
    deadline-block: uint,
    applications-count: uint,
    selected-creator: (optional principal),
    status: (string-ascii 20) ;; "open", "in-progress", "completed"
  }
)

;; Private Functions

;; Calculate platform fee
(define-private (calculate-platform-fee (amount uint))
  (/ (* amount (var-get platform-fee-percentage)) u100)
)

;; Calculate creator tier based on performance
(define-private (calculate-creator-tier (total-revenue uint) (average-rating uint) (total-experiences uint))
  (if (and (>= total-revenue u100000) (>= average-rating u90) (>= total-experiences u50))
    "platinum"
    (if (and (>= total-revenue u50000) (>= average-rating u80) (>= total-experiences u25))
      "gold"
      (if (and (>= total-revenue u10000) (>= average-rating u70) (>= total-experiences u10))
        "silver"
        "bronze")))
)

;; Validate revenue split percentages
(define-private (is-valid-revenue-split (creator-share uint) (brand-share uint))
  (is-eq (+ creator-share brand-share) u10000) ;; Must equal 100.00%
)

;; Calculate engagement bonus
(define-private (calculate-engagement-bonus (engagement uint) (thresholds (list 3 uint)) (amounts (list 3 uint)))
  ;; Simplified bonus calculation - would need more complex logic
  (if (>= engagement (unwrap-panic (element-at thresholds u2)))
    (unwrap-panic (element-at amounts u2))
    (if (>= engagement (unwrap-panic (element-at thresholds u1)))
      (unwrap-panic (element-at amounts u1))
      (if (>= engagement (unwrap-panic (element-at thresholds u0)))
        (unwrap-panic (element-at amounts u0))
        u0)))
)

;; Update creator statistics
(define-private (update-creator-stats (creator-address principal) (revenue-earned uint))
  (match (map-get? creator-addresses { creator-address: creator-address })
    creator-mapping
      (let ((creator-id (get creator-id creator-mapping))
            (creator-data (unwrap-panic (map-get? creators { creator-id: creator-id }))))
        (map-set creators 
          { creator-id: creator-id }
          (merge creator-data {
            total-revenue: (+ (get total-revenue creator-data) revenue-earned),
            tier: (calculate-creator-tier 
                   (+ (get total-revenue creator-data) revenue-earned)
                   (get average-rating creator-data)
                   (get total-experiences creator-data))
          })
        )
        true)
    false)
)

;; Public Functions

;; Register as AR creator
(define-public (register-creator (username (string-ascii 50))
                                (bio (string-ascii 300))
                                (specialties (list 5 (string-ascii 30)))
                                (portfolio-urls (string-ascii 400)))
  (let ((creator-id (var-get next-creator-id)))
    (asserts! (> (len username) u0) ERR_INVALID_DATA)
    (asserts! (is-none (map-get? creator-addresses { creator-address: tx-sender })) ERR_ALREADY_EXISTS)
    
    (map-set creators 
      { creator-id: creator-id }
      {
        creator-address: tx-sender,
        username: username,
        bio: bio,
        specialties: specialties,
        portfolio-urls: portfolio-urls,
        total-experiences: u0,
        total-revenue: u0,
        average-rating: u50,
        total-ratings: u0,
        tier: "bronze",
        verification-status: false,
        joined-block: block-height,
        active: true
      }
    )
    
    (map-set creator-addresses 
      { creator-address: tx-sender }
      { creator-id: creator-id }
    )
    
    (var-set next-creator-id (+ creator-id u1))
    (var-set total-creators (+ (var-get total-creators) u1))
    
    (ok creator-id)
  )
)

;; Create brand partnership
(define-public (create-brand-partnership (creator-address principal)
                                       (partnership-type (string-ascii 30))
                                       (contract-terms (string-ascii 500))
                                       (creator-share uint)
                                       (brand-share uint)
                                       (minimum-engagement uint)
                                       (bonus-thresholds (list 3 uint))
                                       (bonus-amounts (list 3 uint))
                                       (duration-blocks uint))
  (let ((partnership-id (var-get next-partnership-id)))
    (asserts! (is-some (map-get? creator-addresses { creator-address: creator-address })) ERR_CREATOR_NOT_FOUND)
    (asserts! (is-valid-revenue-split creator-share brand-share) ERR_INVALID_DATA)
    (asserts! (> duration-blocks u0) ERR_INVALID_DATA)
    
    (map-set brand-partnerships 
      { partnership-id: partnership-id }
      {
        brand-address: tx-sender,
        creator-address: creator-address,
        partnership-type: partnership-type,
        contract-terms: contract-terms,
        revenue-split-creator: creator-share,
        revenue-split-brand: brand-share,
        minimum-engagement: minimum-engagement,
        bonus-thresholds: bonus-thresholds,
        bonus-amounts: bonus-amounts,
        start-block: block-height,
        end-block: (+ block-height duration-blocks),
        total-earned: u0,
        status: "active",
        performance-metrics: "{}"
      }
    )
    
    (var-set next-partnership-id (+ partnership-id u1))
    
    (ok partnership-id)
  )
)

;; Process revenue sharing payout
(define-public (process-revenue-payout (partnership-id uint)
                                     (revenue-source (string-ascii 50))
                                     (gross-amount uint)
                                     (transaction-hash (string-ascii 64)))
  (let ((partnership-data (unwrap! (map-get? brand-partnerships { partnership-id: partnership-id }) ERR_PARTNERSHIP_NOT_FOUND))
        (payout-id (var-get next-payout-id)))
    
    (asserts! (is-eq tx-sender (get brand-address partnership-data)) ERR_NOT_AUTHORIZED)
    (asserts! (is-eq (get status partnership-data) "active") ERR_CONTRACT_EXPIRED)
    (asserts! (> gross-amount u0) ERR_INSUFFICIENT_FUNDS)
    
    (let ((platform-fee (calculate-platform-fee gross-amount))
          (net-amount (- gross-amount platform-fee))
          (creator-share (/ (* net-amount (get revenue-split-creator partnership-data)) u10000))
          (brand-share (/ (* net-amount (get revenue-split-brand partnership-data)) u10000)))
      
      ;; Record payout
      (map-set revenue-payouts 
        { payout-id: payout-id }
        {
          creator-address: (get creator-address partnership-data),
          partnership-id: partnership-id,
          revenue-source: revenue-source,
          gross-amount: gross-amount,
          platform-fee: platform-fee,
          creator-share: creator-share,
          brand-share: brand-share,
          payout-block: block-height,
          transaction-hash: transaction-hash,
          status: "completed"
        }
      )
      
      ;; Update partnership total earnings
      (map-set brand-partnerships 
        { partnership-id: partnership-id }
        (merge partnership-data { total-earned: (+ (get total-earned partnership-data) gross-amount) })
      )
      
      ;; Update creator statistics
      (update-creator-stats (get creator-address partnership-data) creator-share)
      
      (var-set next-payout-id (+ payout-id u1))
      (var-set total-revenue-distributed (+ (var-get total-revenue-distributed) gross-amount))
      
      (ok { creator-share: creator-share, brand-share: brand-share, platform-fee: platform-fee })
    )
  )
)

;; Track content performance
(define-public (track-content-performance (content-id uint)
                                        (content-type (string-ascii 30))
                                        (title (string-ascii 100))
                                        (views uint)
                                        (interactions uint)
                                        (shares uint)
                                        (purchases uint)
                                        (revenue uint))
  (let ((engagement-rate (if (> views u0) (/ (* interactions u10000) views) u0))
        (viral-score (+ views (* interactions u2) (* shares u5))))
    
    (map-set content-performance 
      { creator-address: tx-sender, content-id: content-id }
      {
        content-type: content-type,
        title: title,
        views: views,
        interactions: interactions,
        shares: shares,
        purchases-generated: purchases,
        revenue-generated: revenue,
        engagement-rate: engagement-rate,
        viral-score: viral-score,
        created-block: block-height,
        last-updated: block-height
      }
    )
    
    (ok viral-score)
  )
)

;; Rate creator performance
(define-public (rate-creator (creator-address principal) (rating uint) (review-text (string-ascii 300)) (partnership-id uint))
  (begin
    (asserts! (and (>= rating u1) (<= rating u100)) ERR_INVALID_DATA)
    (asserts! (is-some (map-get? creator-addresses { creator-address: creator-address })) ERR_CREATOR_NOT_FOUND)
    
    (map-set creator-ratings 
      { creator-address: creator-address, rater-address: tx-sender }
      {
        rating: rating,
        review-text: review-text,
        partnership-id: partnership-id,
        created-block: block-height,
        helpful-votes: u0
      }
    )
    
    ;; Update creator's average rating (simplified calculation)
    (match (map-get? creator-addresses { creator-address: creator-address })
      creator-mapping
        (let ((creator-id (get creator-id creator-mapping))
              (creator-data (unwrap! (map-get? creators { creator-id: creator-id }) ERR_CREATOR_NOT_FOUND))
              (new-total-ratings (+ (get total-ratings creator-data) u1))
              (new-average (/ (+ (* (get average-rating creator-data) (get total-ratings creator-data)) rating) new-total-ratings)))
          (map-set creators 
            { creator-id: creator-id }
            (merge creator-data {
              average-rating: new-average,
              total-ratings: new-total-ratings,
              tier: (calculate-creator-tier 
                     (get total-revenue creator-data)
                     new-average
                     (get total-experiences creator-data))
            })
          )
          (ok new-average))
      ERR_CREATOR_NOT_FOUND)
  )
)

;; Award innovation reward
(define-public (award-innovation-reward (creator-address principal)
                                      (innovation-type (string-ascii 50))
                                      (reward-amount uint)
                                      (description (string-ascii 200))
                                      (performance-data (string-ascii 300)))
  (let ((reward-id (var-get next-creator-id))) ;; Reusing ID counter
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (asserts! (is-some (map-get? creator-addresses { creator-address: creator-address })) ERR_CREATOR_NOT_FOUND)
    
    (map-set innovation-rewards 
      { reward-id: reward-id }
      {
        creator-address: creator-address,
        innovation-type: innovation-type,
        reward-amount: reward-amount,
        description: description,
        awarded-block: block-height,
        performance-data: performance-data,
        claimed: false
      }
    )
    
    (ok reward-id)
  )
)

;; Claim innovation reward
(define-public (claim-innovation-reward (reward-id uint))
  (let ((reward-data (unwrap! (map-get? innovation-rewards { reward-id: reward-id }) ERR_INVALID_DATA)))
    
    (asserts! (is-eq tx-sender (get creator-address reward-data)) ERR_NOT_AUTHORIZED)
    (asserts! (not (get claimed reward-data)) ERR_ALREADY_EXISTS)
    
    (map-set innovation-rewards 
      { reward-id: reward-id }
      (merge reward-data { claimed: true })
    )
    
    ;; Update creator revenue statistics
    (update-creator-stats tx-sender (get reward-amount reward-data))
    
    (ok (get reward-amount reward-data))
  )
)

;; Read-only functions

;; Get creator profile
(define-read-only (get-creator (creator-id uint))
  (map-get? creators { creator-id: creator-id })
)

;; Get creator by address
(define-read-only (get-creator-by-address (creator-address principal))
  (match (map-get? creator-addresses { creator-address: creator-address })
    creator-mapping (map-get? creators { creator-id: (get creator-id creator-mapping) })
    none
  )
)

;; Get brand partnership details
(define-read-only (get-brand-partnership (partnership-id uint))
  (map-get? brand-partnerships { partnership-id: partnership-id })
)

;; Get revenue payout details
(define-read-only (get-revenue-payout (payout-id uint))
  (map-get? revenue-payouts { payout-id: payout-id })
)

;; Get content performance metrics
(define-read-only (get-content-performance (creator-address principal) (content-id uint))
  (map-get? content-performance { creator-address: creator-address, content-id: content-id })
)

;; Get creator rating
(define-read-only (get-creator-rating (creator-address principal) (rater-address principal))
  (map-get? creator-ratings { creator-address: creator-address, rater-address: rater-address })
)

;; Get innovation reward
(define-read-only (get-innovation-reward (reward-id uint))
  (map-get? innovation-rewards { reward-id: reward-id })
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  {
    total-creators: (var-get total-creators),
    total-revenue-distributed: (var-get total-revenue-distributed),
    platform-fee-percentage: (var-get platform-fee-percentage),
    next-creator-id: (var-get next-creator-id),
    next-partnership-id: (var-get next-partnership-id),
    next-payout-id: (var-get next-payout-id)
  }
)
