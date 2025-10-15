;; AR Experience Coordinator Smart Contract
;; Coordinates immersive AR shopping experiences and manages virtual product catalogs
;; Tracks user engagement metrics and optimizes AR commerce interactions

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u300))
(define-constant ERR_EXPERIENCE_NOT_FOUND (err u301))
(define-constant ERR_PRODUCT_NOT_FOUND (err u302))
(define-constant ERR_INVALID_DATA (err u303))
(define-constant ERR_ALREADY_EXISTS (err u304))
(define-constant ERR_SESSION_EXPIRED (err u305))
(define-constant ERR_INSUFFICIENT_ENGAGEMENT (err u306))

;; Data Variables
(define-data-var next-experience-id uint u1)
(define-data-var next-product-id uint u1)
(define-data-var next-session-id uint u1)
(define-data-var total-experiences uint u0)
(define-data-var total-products uint u0)
(define-data-var total-sessions uint u0)

;; Data Maps

;; AR Experiences registry
(define-map ar-experiences 
  { experience-id: uint }
  {
    creator-address: principal,
    name: (string-ascii 100),
    description: (string-ascii 300),
    category: (string-ascii 50), ;; "fashion", "home", "beauty", "electronics"
    ar-assets: (string-ascii 500), ;; JSON array of asset URLs
    interaction-types: (string-ascii 200), ;; "tryOn", "placement", "demo"
    target-products: (list 20 uint),
    engagement-score: uint,
    conversion-rate: uint, ;; Percentage * 100
    created-block: uint,
    active: bool,
    total-sessions: uint
  }
)

;; Virtual product catalog
(define-map virtual-products 
  { product-id: uint }
  {
    brand-address: principal,
    name: (string-ascii 100),
    description: (string-ascii 400),
    category: (string-ascii 50),
    price-stx: uint,
    ar-model-url: (string-ascii 200),
    texture-urls: (string-ascii 300), ;; JSON array
    dimensions: (string-ascii 100), ;; "width,height,depth"
    compatibility-tags: (string-ascii 200),
    featured: bool,
    ar-enabled: bool,
    total-views: uint,
    total-interactions: uint
  }
)

;; User AR sessions
(define-map ar-sessions 
  { session-id: uint }
  {
    user-address: principal,
    experience-id: uint,
    product-ids: (list 10 uint),
    started-block: uint,
    duration-blocks: uint,
    interactions-count: uint,
    engagement-score: uint,
    conversion-achieved: bool,
    device-type: (string-ascii 20), ;; "mobile", "web", "headset"
    location-data: (string-ascii 100), ;; Encrypted location hash
    completed: bool
  }
)

;; Engagement analytics
(define-map engagement-metrics 
  { experience-id: uint, time-period: uint }
  {
    total-users: uint,
    total-sessions: uint,
    average-duration: uint,
    average-interactions: uint,
    conversion-count: uint,
    bounce-rate: uint, ;; Percentage * 100
    popular-products: (list 5 uint),
    peak-usage-hour: uint
  }
)

;; Product interaction tracking
(define-map product-interactions 
  { product-id: uint, interaction-type: (string-ascii 20) }
  {
    total-count: uint,
    unique-users: uint,
    average-duration: uint,
    conversion-rate: uint,
    last-interaction: uint,
    trending-score: uint
  }
)

;; AR asset library
(define-map ar-assets 
  { asset-id: uint }
  {
    owner-address: principal,
    name: (string-ascii 100),
    asset-type: (string-ascii 30), ;; "model", "texture", "animation", "shader"
    file-url: (string-ascii 200),
    file-hash: (string-ascii 64), ;; SHA-256
    file-size: uint,
    usage-count: uint,
    license-type: (string-ascii 20), ;; "free", "premium", "exclusive"
    price-stx: uint,
    active: bool
  }
)

;; Experience to creator mapping
(define-map creator-experiences 
  { creator-address: principal }
  { experience-ids: (list 50 uint) }
)

;; Private Functions

;; Validate AR asset URL format
(define-private (is-valid-asset-url (url (string-ascii 200)))
  (and (> (len url) u10) (< (len url) u200))
)

;; Calculate engagement score based on session data
(define-private (calculate-engagement-score (duration uint) (interactions uint) (conversion bool))
  (let ((base-score u50)
        (duration-bonus (if (> duration u10) u20 u10))
        (interaction-bonus (* interactions u5))
        (conversion-bonus (if conversion u25 u0)))
    (+ base-score duration-bonus interaction-bonus conversion-bonus)
  )
)

;; Validate product category
(define-private (is-valid-category (category (string-ascii 50)))
  (or (is-eq category "fashion")
      (is-eq category "home")
      (is-eq category "beauty")
      (is-eq category "electronics"))
)

;; Check if session is still active
(define-private (is-session-active (started-block uint) (max-duration uint))
  (< (- block-height started-block) max-duration)
)

;; Update trending scores based on recent interactions
(define-private (update-trending-score (current-score uint) (recent-interactions uint))
  (let ((decay-factor u95) ;; 95% of previous score retained
        (boost-factor u5))
    (+ (/ (* current-score decay-factor) u100)
       (* recent-interactions boost-factor))
  )
)

;; Public Functions

;; Create AR experience
(define-public (create-ar-experience (name (string-ascii 100))
                                   (description (string-ascii 300))
                                   (category (string-ascii 50))
                                   (ar-asset-urls (string-ascii 500))
                                   (interaction-types (string-ascii 200))
                                   (target-products (list 20 uint)))
  (let ((experience-id (var-get next-experience-id)))
    (asserts! (> (len name) u0) ERR_INVALID_DATA)
    (asserts! (is-valid-category category) ERR_INVALID_DATA)
    (asserts! (> (len ar-asset-urls) u10) ERR_INVALID_DATA)
    
    (map-set ar-experiences 
      { experience-id: experience-id }
      {
        creator-address: tx-sender,
        name: name,
        description: description,
        category: category,
        ar-assets: ar-asset-urls,
        interaction-types: interaction-types,
        target-products: target-products,
        engagement-score: u0,
        conversion-rate: u0,
        created-block: block-height,
        active: true,
        total-sessions: u0
      }
    )
    
    ;; Update creator's experience list
    (match (map-get? creator-experiences { creator-address: tx-sender })
      existing-list 
        (map-set creator-experiences 
          { creator-address: tx-sender }
          { experience-ids: (unwrap! (as-max-len? (append (get experience-ids existing-list) experience-id) u50) ERR_INVALID_DATA) })
      (map-set creator-experiences 
        { creator-address: tx-sender }
        { experience-ids: (list experience-id) })
    )
    
    (var-set next-experience-id (+ experience-id u1))
    (var-set total-experiences (+ (var-get total-experiences) u1))
    
    (ok experience-id)
  )
)

;; Add virtual product to catalog
(define-public (add-virtual-product (name (string-ascii 100))
                                  (description (string-ascii 400))
                                  (category (string-ascii 50))
                                  (price-stx uint)
                                  (ar-model-url (string-ascii 200))
                                  (texture-urls (string-ascii 300))
                                  (dimensions (string-ascii 100))
                                  (compatibility-tags (string-ascii 200)))
  (let ((product-id (var-get next-product-id)))
    (asserts! (> (len name) u0) ERR_INVALID_DATA)
    (asserts! (is-valid-category category) ERR_INVALID_DATA)
    (asserts! (is-valid-asset-url ar-model-url) ERR_INVALID_DATA)
    (asserts! (> price-stx u0) ERR_INVALID_DATA)
    
    (map-set virtual-products 
      { product-id: product-id }
      {
        brand-address: tx-sender,
        name: name,
        description: description,
        category: category,
        price-stx: price-stx,
        ar-model-url: ar-model-url,
        texture-urls: texture-urls,
        dimensions: dimensions,
        compatibility-tags: compatibility-tags,
        featured: false,
        ar-enabled: true,
        total-views: u0,
        total-interactions: u0
      }
    )
    
    (var-set next-product-id (+ product-id u1))
    (var-set total-products (+ (var-get total-products) u1))
    
    (ok product-id)
  )
)

;; Start AR session
(define-public (start-ar-session (experience-id uint)
                               (product-ids (list 10 uint))
                               (device-type (string-ascii 20))
                               (location-data (string-ascii 100)))
  (let ((session-id (var-get next-session-id))
        (experience-data (unwrap! (map-get? ar-experiences { experience-id: experience-id }) ERR_EXPERIENCE_NOT_FOUND)))
    
    (asserts! (get active experience-data) ERR_EXPERIENCE_NOT_FOUND)
    
    (map-set ar-sessions 
      { session-id: session-id }
      {
        user-address: tx-sender,
        experience-id: experience-id,
        product-ids: product-ids,
        started-block: block-height,
        duration-blocks: u0,
        interactions-count: u0,
        engagement-score: u0,
        conversion-achieved: false,
        device-type: device-type,
        location-data: location-data,
        completed: false
      }
    )
    
    (var-set next-session-id (+ session-id u1))
    (var-set total-sessions (+ (var-get total-sessions) u1))
    
    (ok session-id)
  )
)

;; Track user interaction
(define-public (track-interaction (session-id uint)
                                (product-id uint)
                                (interaction-type (string-ascii 20))
                                (duration uint))
  (let ((session-data (unwrap! (map-get? ar-sessions { session-id: session-id }) ERR_EXPERIENCE_NOT_FOUND))
        (product-data (unwrap! (map-get? virtual-products { product-id: product-id }) ERR_PRODUCT_NOT_FOUND)))
    
    (asserts! (is-eq tx-sender (get user-address session-data)) ERR_NOT_AUTHORIZED)
    (asserts! (not (get completed session-data)) ERR_SESSION_EXPIRED)
    (asserts! (is-session-active (get started-block session-data) u100) ERR_SESSION_EXPIRED)
    
    ;; Update session interaction count
    (map-set ar-sessions 
      { session-id: session-id }
      (merge session-data { interactions-count: (+ (get interactions-count session-data) u1) })
    )
    
    ;; Update product interaction tracking
    (match (map-get? product-interactions { product-id: product-id, interaction-type: interaction-type })
      existing-data 
        (map-set product-interactions 
          { product-id: product-id, interaction-type: interaction-type }
          {
            total-count: (+ (get total-count existing-data) u1),
            unique-users: (get unique-users existing-data), ;; Would need more complex tracking
            average-duration: (/ (+ (* (get average-duration existing-data) (get total-count existing-data)) duration)
                                (+ (get total-count existing-data) u1)),
            conversion-rate: (get conversion-rate existing-data),
            last-interaction: block-height,
            trending-score: (update-trending-score (get trending-score existing-data) u1)
          })
      (map-set product-interactions 
        { product-id: product-id, interaction-type: interaction-type }
        {
          total-count: u1,
          unique-users: u1,
          average-duration: duration,
          conversion-rate: u0,
          last-interaction: block-height,
          trending-score: u50
        })
    )
    
    ;; Update product total interactions
    (map-set virtual-products 
      { product-id: product-id }
      (merge product-data { total-interactions: (+ (get total-interactions product-data) u1) })
    )
    
    (ok true)
  )
)

;; Complete AR session
(define-public (complete-ar-session (session-id uint) (conversion-achieved bool))
  (let ((session-data (unwrap! (map-get? ar-sessions { session-id: session-id }) ERR_EXPERIENCE_NOT_FOUND)))
    
    (asserts! (is-eq tx-sender (get user-address session-data)) ERR_NOT_AUTHORIZED)
    (asserts! (not (get completed session-data)) ERR_SESSION_EXPIRED)
    
    (let ((duration (- block-height (get started-block session-data)))
          (engagement-score (calculate-engagement-score 
                           duration 
                           (get interactions-count session-data)
                           conversion-achieved)))
      
      ;; Update session with completion data
      (map-set ar-sessions 
        { session-id: session-id }
        (merge session-data {
          duration-blocks: duration,
          engagement-score: engagement-score,
          conversion-achieved: conversion-achieved,
          completed: true
        })
      )
      
      ;; Update experience statistics
      (let ((experience-data (unwrap! (map-get? ar-experiences { experience-id: (get experience-id session-data) }) ERR_EXPERIENCE_NOT_FOUND)))
        (map-set ar-experiences 
          { experience-id: (get experience-id session-data) }
          (merge experience-data {
            total-sessions: (+ (get total-sessions experience-data) u1),
            engagement-score: (/ (+ (* (get engagement-score experience-data) (get total-sessions experience-data))
                                   engagement-score)
                               (+ (get total-sessions experience-data) u1))
          })
        )
      )
      
      (ok engagement-score)
    )
  )
)

;; Feature product (admin only)
(define-public (feature-product (product-id uint) (featured bool))
  (let ((product-data (unwrap! (map-get? virtual-products { product-id: product-id }) ERR_PRODUCT_NOT_FOUND)))
    
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    
    (map-set virtual-products 
      { product-id: product-id }
      (merge product-data { featured: featured })
    )
    
    (ok true)
  )
)

;; Read-only functions

;; Get AR experience details
(define-read-only (get-ar-experience (experience-id uint))
  (map-get? ar-experiences { experience-id: experience-id })
)

;; Get virtual product details
(define-read-only (get-virtual-product (product-id uint))
  (map-get? virtual-products { product-id: product-id })
)

;; Get AR session details
(define-read-only (get-ar-session (session-id uint))
  (map-get? ar-sessions { session-id: session-id })
)

;; Get product interaction data
(define-read-only (get-product-interactions (product-id uint) (interaction-type (string-ascii 20)))
  (map-get? product-interactions { product-id: product-id, interaction-type: interaction-type })
)

;; Get creator's experiences
(define-read-only (get-creator-experiences (creator-address principal))
  (map-get? creator-experiences { creator-address: creator-address })
)

;; Get engagement metrics for experience
(define-read-only (get-engagement-metrics (experience-id uint) (time-period uint))
  (map-get? engagement-metrics { experience-id: experience-id, time-period: time-period })
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  {
    total-experiences: (var-get total-experiences),
    total-products: (var-get total-products),
    total-sessions: (var-get total-sessions),
    next-experience-id: (var-get next-experience-id),
    next-product-id: (var-get next-product-id),
    next-session-id: (var-get next-session-id)
  }
)
