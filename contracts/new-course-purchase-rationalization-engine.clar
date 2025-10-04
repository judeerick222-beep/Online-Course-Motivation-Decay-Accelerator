;; New Course Purchase Rationalization Engine
;; Convinces users that buying more courses will motivate completion of existing unfinished ones
;; Uses advanced psychological triggers to convince users that quantity leads to quality

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_PURCHASE_NOT_FOUND (err u201))
(define-constant ERR_INVALID_CATEGORY (err u202))
(define-constant ERR_RATIONALIZATION_FAILED (err u203))
(define-constant MAX_RATIONALIZATION_SCORE u500)
(define-constant BASE_MOTIVATION_BOOST u25)
(define-constant SYNERGY_MULTIPLIER u150)

;; Data Variables
(define-data-var total-purchases uint u0)
(define-data-var total-rationalizations uint u0)
(define-data-var engine-active bool true)
(define-data-var daily-rationalization-limit uint u10)

;; Rationalization Categories
(define-constant CATEGORY_SYNERGY u1)     ;; "This course complements your existing ones"
(define-constant CATEGORY_MOTIVATION u2)  ;; "New courses will motivate you to finish old ones"
(define-constant CATEGORY_UPGRADE u3)     ;; "This is an updated version of what you already have"
(define-constant CATEGORY_PREPARATION u4) ;; "You need this as prerequisite knowledge"
(define-constant CATEGORY_OPPORTUNITY u5) ;; "Limited time offer you can't miss"
(define-constant CATEGORY_COMPLETIONIST u6) ;; "Complete the collection for maximum learning"

;; Data Maps
(define-map course-purchases
  { purchase-id: uint }
  {
    buyer: principal,
    course-name: (string-ascii 100),
    category: uint,
    purchase-date: uint,
    rationalization-score: uint,
    completion-likelihood: uint,
    synergy-courses: (list 5 uint),
    motivation-boost: uint
  }
)

(define-map rationalization-templates
  { template-id: uint }
  {
    category: uint,
    message: (string-ascii 200),
    effectiveness-score: uint,
    usage-count: uint,
    success-rate: uint
  }
)

(define-map user-psychology-profile
  { user: principal }
  {
    total-purchases: uint,
    completion-rate: uint,
    rationalization-susceptibility: uint,
    preferred-justifications: (list 3 uint),
    spending-pattern: uint,
    guilt-threshold: uint
  }
)

(define-map daily-rationalization-count
  { user: principal, day: uint }
  { count: uint }
)

;; Private Functions

(define-private (calculate-rationalization-score (category uint) (existing-courses uint) (completion-rate uint))
  (let (
    (base-score (if (is-eq category u1) (* SYNERGY_MULTIPLIER existing-courses)
                  (if (is-eq category u2) (+ BASE_MOTIVATION_BOOST (- u100 completion-rate))
                    (if (is-eq category u3) (* BASE_MOTIVATION_BOOST u2)
                      (if (is-eq category u4) (* BASE_MOTIVATION_BOOST u3)
                        (if (is-eq category u5) (* BASE_MOTIVATION_BOOST u4)
                          (if (is-eq category u6) (* existing-courses u10)
                            BASE_MOTIVATION_BOOST)))))))
    (adjusted-score (if (> base-score MAX_RATIONALIZATION_SCORE) MAX_RATIONALIZATION_SCORE base-score))
  )
    adjusted-score
  )
)

(define-private (generate-psychological-trigger (user principal) (category uint))
  (let (
    (profile (default-to
      { total-purchases: u0, completion-rate: u50, rationalization-susceptibility: u100, 
        preferred-justifications: (list), spending-pattern: u1, guilt-threshold: u50 }
      (map-get? user-psychology-profile { user: user })
    ))
    (susceptibility (get rationalization-susceptibility profile))
    (trigger-strength (+ susceptibility (/ (* category u20) u6)))
  )
    (if (> trigger-strength u200) u200 trigger-strength)
  )
)

(define-private (update-psychology-profile (user principal) (new-purchase-category uint))
  (let (
    (current-profile (default-to
      { total-purchases: u0, completion-rate: u50, rationalization-susceptibility: u100, 
        preferred-justifications: (list), spending-pattern: u1, guilt-threshold: u50 }
      (map-get? user-psychology-profile { user: user })
    ))
    (new-purchase-count (+ (get total-purchases current-profile) u1))
    (new-susceptibility (+ (get rationalization-susceptibility current-profile) u5)) ;; Each purchase increases susceptibility
  )
    (map-set user-psychology-profile { user: user }
      (merge current-profile {
        total-purchases: new-purchase-count,
        rationalization-susceptibility: (if (> new-susceptibility u300) u300 new-susceptibility),
        spending-pattern: (+ (get spending-pattern current-profile) u1)
      })
    )
  )
)

(define-private (check-daily-limit (user principal))
  (let (
    (today (/ stacks-block-height u144)) ;; Approximate day calculation
    (today-count (default-to { count: u0 } 
                    (map-get? daily-rationalization-count { user: user, day: today })))
  )
    (< (get count today-count) (var-get daily-rationalization-limit))
  )
)

;; Public Functions

(define-public (register-purchase 
  (course-name (string-ascii 100)) 
  (category uint)
  (synergy-courses (list 5 uint))
)
  (let (
    (purchase-id (+ (var-get total-purchases) u1))
    (user-profile (default-to
      { total-purchases: u0, completion-rate: u50, rationalization-susceptibility: u100, 
        preferred-justifications: (list), spending-pattern: u1, guilt-threshold: u50 }
      (map-get? user-psychology-profile { user: tx-sender })
    ))
    (rationalization-score (calculate-rationalization-score 
      category 
      (get total-purchases user-profile) 
      (get completion-rate user-profile)))
    (motivation-boost (generate-psychological-trigger tx-sender category))
  )
    (asserts! (var-get engine-active) ERR_UNAUTHORIZED)
    (asserts! (and (>= category u1) (<= category u6)) ERR_INVALID_CATEGORY)
    (asserts! (check-daily-limit tx-sender) ERR_RATIONALIZATION_FAILED)
    
    (map-set course-purchases { purchase-id: purchase-id }
      {
        buyer: tx-sender,
        course-name: course-name,
        category: category,
        purchase-date: stacks-block-height,
        rationalization-score: rationalization-score,
        completion-likelihood: (- u100 (/ rationalization-score u5)), ;; Higher rationalization = lower completion
        synergy-courses: synergy-courses,
        motivation-boost: motivation-boost
      }
    )
    
    (var-set total-purchases purchase-id)
    (var-set total-rationalizations (+ (var-get total-rationalizations) u1))
    (update-psychology-profile tx-sender category)
    
    ;; Update daily count
    (let (
      (today (/ stacks-block-height u144))
      (current-count (default-to { count: u0 } 
                        (map-get? daily-rationalization-count { user: tx-sender, day: today })))
    )
      (map-set daily-rationalization-count { user: tx-sender, day: today }
        { count: (+ (get count current-count) u1) })
    )
    
    (ok purchase-id)
  )
)

(define-public (generate-rationalization (category uint) (existing-courses uint))
  (let (
    (rationalization-id (+ (var-get total-rationalizations) u1))
    (effectiveness (calculate-rationalization-score category existing-courses u50))
    (message (if (is-eq category u1) "This course creates perfect synergy with your existing collection - you'll understand everything better!"
                (if (is-eq category u2) "Buying this will give you the motivation boost needed to complete your other courses!"
                  (if (is-eq category u3) "This updated course makes your old one obsolete - you NEED the latest information!"
                    (if (is-eq category u4) "You can't understand your other courses without this prerequisite knowledge!"
                      (if (is-eq category u5) "This deal won't last - you'll regret missing out on this opportunity!"
                        (if (is-eq category u6) "Complete your learning journey - you're so close to having the full collection!"
                          "This course is exactly what you need right now!")))))))
  )
    (asserts! (check-daily-limit tx-sender) ERR_RATIONALIZATION_FAILED)
    
    (map-set rationalization-templates { template-id: rationalization-id }
      {
        category: category,
        message: message,
        effectiveness-score: effectiveness,
        usage-count: u1,
        success-rate: effectiveness
      }
    )
    
    (var-set total-rationalizations rationalization-id)
    (ok { message: message, effectiveness: effectiveness })
  )
)

(define-public (calculate-purchase-justification (user principal) (proposed-course (string-ascii 100)))
  (let (
    (user-profile (unwrap! (map-get? user-psychology-profile { user: user }) ERR_PURCHASE_NOT_FOUND))
    (total-courses (get total-purchases user-profile))
    (completion-rate (get completion-rate user-profile))
    (susceptibility (get rationalization-susceptibility user-profile))
    (justification-strength (+ (* total-courses u10) (- u100 completion-rate) (/ susceptibility u2)))
  )
    (ok {
      justification-score: justification-strength,
      recommendation: (if (> justification-strength u150) "HIGHLY RECOMMENDED" 
                         (if (> justification-strength u100) "RECOMMENDED" "CONSIDER CAREFULLY")),
      psychological-trigger: (generate-psychological-trigger user u2)
    })
  )
)

;; Read-only Functions

(define-read-only (get-purchase-info (purchase-id uint))
  (map-get? course-purchases { purchase-id: purchase-id })
)

(define-read-only (get-user-profile (user principal))
  (map-get? user-psychology-profile { user: user })
)

(define-read-only (get-rationalization-template (template-id uint))
  (map-get? rationalization-templates { template-id: template-id })
)

(define-read-only (get-daily-usage (user principal))
  (let (
    (today (/ stacks-block-height u144))
  )
    (map-get? daily-rationalization-count { user: user, day: today })
  )
)

(define-read-only (calculate-addiction-score (user principal))
  (match (map-get? user-psychology-profile { user: user })
    profile
    (let (
      (purchases (get total-purchases profile))
      (susceptibility (get rationalization-susceptibility profile))
      (completion-rate (get completion-rate profile))
      (addiction-score (+ purchases (* susceptibility u2) (- u100 completion-rate)))
    )
      (ok addiction-score)
    )
    ERR_PURCHASE_NOT_FOUND
  )
)

(define-read-only (get-total-purchases)
  (var-get total-purchases)
)

(define-read-only (get-total-rationalizations)
  (var-get total-rationalizations)
)

