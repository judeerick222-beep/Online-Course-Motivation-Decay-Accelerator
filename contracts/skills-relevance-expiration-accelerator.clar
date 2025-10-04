;; Skills Relevance Expiration Accelerator
;; Ensures technologies learned become obsolete before course completion
;; Implements predictive algorithms for identifying soon-to-be-deprecated technologies

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u300))
(define-constant ERR_SKILL_NOT_FOUND (err u301))
(define-constant ERR_INVALID_TECHNOLOGY (err u302))
(define-constant ERR_EXPIRATION_FAILED (err u303))
(define-constant RAPID_OBSOLESCENCE_RATE u30) ;; 30% per year
(define-constant SLOW_OBSOLESCENCE_RATE u5)   ;; 5% per year
(define-constant EXPONENTIAL_DECAY_FACTOR u2)
(define-constant MAX_RELEVANCE_SCORE u100)

;; Technology Categories for Obsolescence Tracking
(define-constant TECH_FRONTEND u1)      ;; JavaScript frameworks, CSS libraries
(define-constant TECH_BACKEND u2)       ;; Server frameworks, databases
(define-constant TECH_MOBILE u3)        ;; Mobile development platforms
(define-constant TECH_DEVOPS u4)        ;; Infrastructure and deployment tools
(define-constant TECH_DATA_SCIENCE u5)  ;; ML/AI frameworks and tools
(define-constant TECH_BLOCKCHAIN u6)    ;; Crypto and blockchain technologies
(define-constant TECH_CLOUD u7)         ;; Cloud services and platforms
(define-constant TECH_LEGACY u8)        ;; Already deprecated technologies

;; Data Variables
(define-data-var total-skills uint u0)
(define-data-var total-obsolete-skills uint u0)
(define-data-var accelerator-active bool true)
(define-data-var global-obsolescence-multiplier uint u100)

;; Data Maps
(define-map learned-skills
  { skill-id: uint }
  {
    learner: principal,
    skill-name: (string-ascii 100),
    technology-category: uint,
    learned-date: uint,
    current-relevance: uint,
    expiration-date: uint,
    obsolescence-rate: uint,
    replacement-technology: (optional (string-ascii 100)),
    market-demand: uint
  }
)

(define-map technology-trends
  { tech-id: uint }
  {
    category: uint,
    name: (string-ascii 100),
    hype-cycle-stage: uint, ;; 1: Innovation, 2: Peak, 3: Disillusionment, 4: Enlightenment, 5: Productivity
    adoption-rate: uint,
    obsolescence-probability: uint,
    replacement-candidates: (list 3 (string-ascii 50))
  }
)

(define-map user-skill-portfolio
  { user: principal }
  {
    total-skills: uint,
    obsolete-skills: uint,
    relevance-score: uint,
    career-risk-level: uint,
    recommended-updates: (list 5 uint)
  }
)

(define-map obsolescence-predictions
  { prediction-id: uint }
  {
    skill-name: (string-ascii 100),
    current-relevance: uint,
    predicted-obsolescence-date: uint,
    confidence-level: uint,
    contributing-factors: (list 3 uint)
  }
)

;; Private Functions

(define-private (calculate-obsolescence-rate (tech-category uint) (market-demand uint))
  (let (
    (base-rate (if (is-eq tech-category u1) (* RAPID_OBSOLESCENCE_RATE u3)
                  (if (is-eq tech-category u2) RAPID_OBSOLESCENCE_RATE
                    (if (is-eq tech-category u3) (* RAPID_OBSOLESCENCE_RATE u2)
                      (if (is-eq tech-category u4) SLOW_OBSOLESCENCE_RATE
                        (if (is-eq tech-category u5) (* RAPID_OBSOLESCENCE_RATE u4)
                          (if (is-eq tech-category u6) (* RAPID_OBSOLESCENCE_RATE u5)
                            (if (is-eq tech-category u7) (* SLOW_OBSOLESCENCE_RATE u2)
                              (if (is-eq tech-category u8) u100
                                RAPID_OBSOLESCENCE_RATE)))))))))
    (demand-modifier (if (< market-demand u20) u150 u100)) ;; Low demand accelerates obsolescence
  )
    (/ (* base-rate demand-modifier) u100)
  )
)

(define-private (calculate-current-relevance 
  (learned-date uint) 
  (obsolescence-rate uint) 
  (tech-category uint)
)
  (let (
    (time-elapsed (/ (- stacks-block-height learned-date) u52560)) ;; Approximate blocks per year
    (decay-factor (if (> time-elapsed u0) 
                    (/ u100 (+ u1 (* time-elapsed obsolescence-rate)))
                    u100))
    (category-multiplier (if (is-eq tech-category u1) u50
                           (if (is-eq tech-category u2) u70
                             (if (is-eq tech-category u3) u60
                               (if (is-eq tech-category u4) u80
                                 (if (is-eq tech-category u5) u40
                                   (if (is-eq tech-category u6) u30
                                     (if (is-eq tech-category u7) u85
                                       (if (is-eq tech-category u8) u10
                                         u70)))))))))
  )
    (/ (* decay-factor category-multiplier) u100)
  )
)

(define-private (predict-expiration-date (current-relevance uint) (obsolescence-rate uint))
  (let (
    (relevance-threshold u25) ;; Skills below 25% relevance are considered obsolete
    (decline-rate (/ obsolescence-rate u100))
    (blocks-to-obsolescence (if (> decline-rate u0)
                              (/ (* (- current-relevance relevance-threshold) u52560) decline-rate)
                              u999999999)) ;; Very far future if no decline
  )
    (+ stacks-block-height blocks-to-obsolescence)
  )
)

(define-private (update-portfolio-stats (user principal) (relevance-change int))
  (let (
    (current-portfolio (default-to
      { total-skills: u0, obsolete-skills: u0, relevance-score: u100, 
        career-risk-level: u0, recommended-updates: (list) }
      (map-get? user-skill-portfolio { user: user })
    ))
    (new-total (+ (get total-skills current-portfolio) u1))
    (new-relevance (if (< relevance-change 0)
                     (let ((abs-change (if (< relevance-change -100) u100 u10)))
                       (if (> (get relevance-score current-portfolio) abs-change)
                         (- (get relevance-score current-portfolio) abs-change)
                         u0))
                     (get relevance-score current-portfolio)))
    (risk-level (if (< new-relevance u30) u5 
                  (if (< new-relevance u50) u3 
                    (if (< new-relevance u70) u2 u1))))
  )
    (map-set user-skill-portfolio { user: user }
      {
        total-skills: new-total,
        obsolete-skills: (if (< new-relevance u25) 
                          (+ (get obsolete-skills current-portfolio) u1)
                          (get obsolete-skills current-portfolio)),
        relevance-score: new-relevance,
        career-risk-level: risk-level,
        recommended-updates: (get recommended-updates current-portfolio)
      }
    )
  )
)

;; Public Functions

(define-public (register-learned-skill 
  (skill-name (string-ascii 100)) 
  (technology-category uint)
  (market-demand uint)
)
  (let (
    (skill-id (+ (var-get total-skills) u1))
    (obsolescence-rate (calculate-obsolescence-rate technology-category market-demand))
    (initial-relevance u100)
    (expiration-date (predict-expiration-date initial-relevance obsolescence-rate))
  )
    (asserts! (var-get accelerator-active) ERR_UNAUTHORIZED)
    (asserts! (and (>= technology-category u1) (<= technology-category u8)) ERR_INVALID_TECHNOLOGY)
    
    (map-set learned-skills { skill-id: skill-id }
      {
        learner: tx-sender,
        skill-name: skill-name,
        technology-category: technology-category,
        learned-date: stacks-block-height,
        current-relevance: initial-relevance,
        expiration-date: expiration-date,
        obsolescence-rate: obsolescence-rate,
        replacement-technology: none,
        market-demand: market-demand
      }
    )
    
    (var-set total-skills skill-id)
    (update-portfolio-stats tx-sender 0)
    
    (ok skill-id)
  )
)

(define-public (accelerate-obsolescence (skill-id uint) (acceleration-factor uint))
  (let (
    (skill-data (unwrap! (map-get? learned-skills { skill-id: skill-id }) ERR_SKILL_NOT_FOUND))
    (new-obsolescence-rate (/ (* (get obsolescence-rate skill-data) 
                                 (+ u100 acceleration-factor) 
                                 (var-get global-obsolescence-multiplier))
                              u10000))
    (new-relevance (calculate-current-relevance 
                     (get learned-date skill-data)
                     new-obsolescence-rate
                     (get technology-category skill-data)))
    (new-expiration-date (predict-expiration-date new-relevance new-obsolescence-rate))
  )
    (asserts! (is-eq tx-sender (get learner skill-data)) ERR_UNAUTHORIZED)
    
    (map-set learned-skills { skill-id: skill-id }
      (merge skill-data {
        current-relevance: new-relevance,
        expiration-date: new-expiration-date,
        obsolescence-rate: new-obsolescence-rate
      })
    )
    
    ;; Update global obsolete count if skill becomes obsolete
    (if (< new-relevance u25)
      (var-set total-obsolete-skills (+ (var-get total-obsolete-skills) u1))
      true
    )
    
    (update-portfolio-stats (get learner skill-data) (to-int (- new-relevance (get current-relevance skill-data))))
    
    (ok new-relevance)
  )
)

(define-public (generate-obsolescence-prediction (skill-name (string-ascii 100)) (tech-category uint))
  (let (
    (prediction-id (+ (var-get total-skills) u1)) ;; Reuse counter for simplicity
    (base-obsolescence (calculate-obsolescence-rate tech-category u50))
    (predicted-date (+ stacks-block-height
                      (/ (* u52560 u2) base-obsolescence))) ;; 2 years adjusted by obsolescence rate
    (confidence (if (is-eq tech-category u1) u95
                  (if (is-eq tech-category u2) u80
                    (if (is-eq tech-category u3) u85
                      (if (is-eq tech-category u4) u60
                        (if (is-eq tech-category u5) u90
                          (if (is-eq tech-category u6) u99
                            (if (is-eq tech-category u7) u70
                              (if (is-eq tech-category u8) u100
                                u75)))))))))
  )
    (map-set obsolescence-predictions { prediction-id: prediction-id }
      {
        skill-name: skill-name,
        current-relevance: u100,
        predicted-obsolescence-date: predicted-date,
        confidence-level: confidence,
        contributing-factors: (list u1 u2 u3) ;; Tech evolution, market demand, competition
      }
    )
    
    (ok {
      prediction-id: prediction-id,
      obsolescence-date: predicted-date,
      confidence: confidence,
      time-to-obsolescence: (/ (- predicted-date stacks-block-height) u52560)
    })
  )
)

;; Read-only Functions

(define-read-only (get-skill-info (skill-id uint))
  (map-get? learned-skills { skill-id: skill-id })
)

(define-read-only (get-user-portfolio (user principal))
  (map-get? user-skill-portfolio { user: user })
)

(define-read-only (get-technology-trend (tech-id uint))
  (map-get? technology-trends { tech-id: tech-id })
)

(define-read-only (get-obsolescence-prediction (prediction-id uint))
  (map-get? obsolescence-predictions { prediction-id: prediction-id })
)

(define-read-only (calculate-career-risk-score (user principal))
  (match (map-get? user-skill-portfolio { user: user })
    portfolio
    (let (
      (portfolio-total-skills (get total-skills portfolio))
      (obsolete-skills (get obsolete-skills portfolio))
      (relevance-score (get relevance-score portfolio))
      (obsolescence-ratio (if (> portfolio-total-skills u0) 
                           (/ (* obsolete-skills u100) portfolio-total-skills)
                           u0))
      (risk-score (+ obsolescence-ratio (- u100 relevance-score)))
    )
      (ok risk-score)
    )
    ERR_SKILL_NOT_FOUND
  )
)

(define-read-only (get-total-skills)
  (var-get total-skills)
)

(define-read-only (get-total-obsolete-skills)
  (var-get total-obsolete-skills)
)

(define-read-only (get-global-obsolescence-rate)
  (var-get global-obsolescence-multiplier)
)

