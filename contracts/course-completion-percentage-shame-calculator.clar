;; Course Completion Percentage Shame Calculator
;; Displays progress bars showing 3% completion on courses purchased 2 years ago
;; Implements shame algorithms to maximize guilt per incomplete module

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_COURSE_NOT_FOUND (err u101))
(define-constant ERR_INVALID_PROGRESS (err u102))
(define-constant ERR_ALREADY_EXISTS (err u103))
(define-constant MAX_SHAME_MULTIPLIER u1000)
(define-constant BASE_GUILT_SCORE u50)
(define-constant TIME_DECAY_FACTOR u365) ;; Days in a year

;; Data Variables
(define-data-var total-courses uint u0)
(define-data-var total-shame-points uint u0)
(define-data-var contract-active bool true)

;; Data Maps
(define-map courses
  { course-id: uint }
  {
    owner: principal,
    course-name: (string-ascii 100),
    purchase-date: uint,
    completion-percentage: uint,
    modules-total: uint,
    modules-completed: uint,
    last-activity: uint,
    shame-score: uint,
    guilt-multiplier: uint
  }
)

(define-map user-stats
  { user: principal }
  {
    total-courses: uint,
    total-shame: uint,
    avg-completion: uint,
    guilt-rank: uint,
    last-purchase: uint
  }
)

(define-map shame-leaderboard
  { rank: uint }
  {
    user: principal,
    shame-score: uint,
    course-count: uint
  }
)

;; Private Functions

(define-private (calculate-time-decay (purchase-date uint) (current-time uint))
  (let (
    (days-elapsed (/ (- current-time purchase-date) u86400)) ;; Convert seconds to days
    (decay-factor (if (> days-elapsed TIME_DECAY_FACTOR) TIME_DECAY_FACTOR days-elapsed))
  )
    (+ u1 (/ (* decay-factor u100) TIME_DECAY_FACTOR))
  )
)

(define-private (calculate-shame-score 
  (completion-percentage uint) 
  (days-since-purchase uint) 
  (modules-total uint) 
  (modules-completed uint)
)
  (let (
    (incompletion-factor (- u100 completion-percentage))
    (time-multiplier (calculate-time-decay u0 (* days-since-purchase u86400)))
    (module-ratio (if (> modules-total u0) (/ (* modules-completed u100) modules-total) u0))
    (base-shame (* incompletion-factor time-multiplier))
  )
    (+ BASE_GUILT_SCORE 
       (/ (* base-shame MAX_SHAME_MULTIPLIER) u10000)
       (- u100 module-ratio)
    )
  )
)

(define-private (update-user-stats (user principal) (shame-increase uint))
  (let (
    (current-stats (default-to 
      { total-courses: u0, total-shame: u0, avg-completion: u0, guilt-rank: u0, last-purchase: u0 }
      (map-get? user-stats { user: user })
    ))
    (new-total-courses (+ (get total-courses current-stats) u1))
    (new-total-shame (+ (get total-shame current-stats) shame-increase))
  )
    (map-set user-stats { user: user }
      {
        total-courses: new-total-courses,
        total-shame: new-total-shame,
        avg-completion: (if (> new-total-courses u0) (/ new-total-shame new-total-courses) u0),
        guilt-rank: (get guilt-rank current-stats),
        last-purchase: (get last-purchase current-stats)
      }
    )
  )
)

;; Public Functions

(define-public (register-course 
  (course-name (string-ascii 100)) 
  (modules-total uint)
)
  (let (
    (course-id (+ (var-get total-courses) u1))
    (shame-score (calculate-shame-score u0 u0 modules-total u0))
  )
    (asserts! (var-get contract-active) ERR_UNAUTHORIZED)
    (asserts! (> modules-total u0) ERR_INVALID_PROGRESS)
    
    (map-set courses { course-id: course-id }
      {
        owner: tx-sender,
        course-name: course-name,
        purchase-date: stacks-block-height,
        completion-percentage: u0,
        modules-total: modules-total,
        modules-completed: u0,
        last-activity: stacks-block-height,
        shame-score: shame-score,
        guilt-multiplier: u100
      }
    )
    
    (var-set total-courses course-id)
    (var-set total-shame-points (+ (var-get total-shame-points) shame-score))
    (update-user-stats tx-sender shame-score)
    
    (ok course-id)
  )
)

(define-public (update-progress (course-id uint) (modules-completed uint))
  (let (
    (course-data (unwrap! (map-get? courses { course-id: course-id }) ERR_COURSE_NOT_FOUND))
    (modules-total (get modules-total course-data))
    (completion-percentage (if (> modules-total u0) 
                            (/ (* modules-completed u100) modules-total) 
                            u0))
    (days-since-purchase (/ (- stacks-block-height (get purchase-date course-data)) u144)) ;; Approx blocks per day
    (new-shame-score (calculate-shame-score completion-percentage days-since-purchase modules-total modules-completed))
  )
    (asserts! (is-eq tx-sender (get owner course-data)) ERR_UNAUTHORIZED)
    (asserts! (<= modules-completed modules-total) ERR_INVALID_PROGRESS)
    
    (map-set courses { course-id: course-id }
      (merge course-data {
        modules-completed: modules-completed,
        completion-percentage: completion-percentage,
        last-activity: stacks-block-height,
        shame-score: new-shame-score,
        guilt-multiplier: (if (< completion-percentage u10) u200 u100)
      })
    )
    
    (ok new-shame-score)
  )
)

(define-public (calculate-guilt-index (user principal))
  (let (
    (user-data (unwrap! (map-get? user-stats { user: user }) ERR_COURSE_NOT_FOUND))
    (total-shame (get total-shame user-data))
    (user-total-courses (get total-courses user-data))
    (avg-completion (get avg-completion user-data))
    (guilt-index (+ total-shame (* (- u100 avg-completion) user-total-courses)))
  )
    (ok guilt-index)
  )
)

;; Read-only Functions

(define-read-only (get-course-info (course-id uint))
  (map-get? courses { course-id: course-id })
)

(define-read-only (get-user-stats (user principal))
  (map-get? user-stats { user: user })
)

(define-read-only (get-shame-leaderboard (rank uint))
  (map-get? shame-leaderboard { rank: rank })
)

(define-read-only (get-total-courses)
  (var-get total-courses)
)

(define-read-only (get-total-shame-points)
  (var-get total-shame-points)
)

(define-read-only (calculate-procrastination-score (course-id uint))
  (match (map-get? courses { course-id: course-id })
    course-data
    (let (
      (days-inactive (/ (- stacks-block-height (get last-activity course-data)) u144))
      (completion-rate (get completion-percentage course-data))
      (procrastination-multiplier (+ u1 (/ days-inactive u7))) ;; Weekly multiplier
    )
      (ok (* (- u100 completion-rate) procrastination-multiplier))
    )
    ERR_COURSE_NOT_FOUND
  )
)

