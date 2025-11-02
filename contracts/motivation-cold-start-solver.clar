;; motivation-cold-start-solver
;; Bootstraps action when willpower latency is high

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-exists (err u202))
(define-constant err-invalid-input (err u203))
(define-constant err-unauthorized (err u204))
(define-constant err-cold-start-active (err u205))
(define-constant err-insufficient-motivation (err u206))
(define-constant err-streak-broken (err u207))

;; Motivation level constants
(define-constant level-critical u1)
(define-constant level-low u2)
(define-constant level-medium u3)
(define-constant level-high u4)
(define-constant level-peak u5)

;; Cold-start intervention types
(define-constant intervention-micro-action u1)
(define-constant intervention-reminder u2)
(define-constant intervention-accountability u3)
(define-constant intervention-reward u4)

;; Data Variables
(define-data-var action-id-nonce uint u0)
(define-data-var total-actions-recorded uint u0)
(define-data-var total-cold-starts-triggered uint u0)
(define-data-var total-recoveries-applied uint u0)
(define-data-var global-average-motivation uint u50)

;; Data Maps
(define-map motivation-states
  { user: principal }
  {
    current-level: uint,
    current-streak: uint,
    longest-streak: uint,
    last-action-block: uint,
    total-actions: uint,
    cold-start-count: uint,
    recovery-mode: bool,
    motivation-score: uint
  }
)

(define-map action-history
  { action-id: uint }
  {
    user: principal,
    action-type: (string-utf8 50),
    difficulty: uint,
    completed-at: uint,
    motivation-before: uint,
    motivation-after: uint
  }
)

(define-map cold-start-interventions
  { user: principal, intervention-id: uint }
  {
    intervention-type: uint,
    triggered-at: uint,
    completed: bool,
    effectiveness: uint
  }
)

(define-map user-cold-start-config
  { user: principal }
  {
    threshold: uint,
    auto-trigger: bool,
    preferred-intervention: uint,
    max-retries: uint
  }
)

(define-map daily-check-ins
  { user: principal, day: uint }
  {
    checked-in: bool,
    motivation-level: uint,
    actions-completed: uint
  }
)

;; Private Functions

(define-private (increment-action-nonce)
  (let ((current-nonce (var-get action-id-nonce)))
    (var-set action-id-nonce (+ current-nonce u1))
    current-nonce
  )
)

(define-private (calculate-motivation-level (score uint))
  (if (<= score u20)
    level-critical
    (if (<= score u40)
      level-low
      (if (<= score u60)
        level-medium
        (if (<= score u80)
          level-high
          level-peak
        )
      )
    )
  )
)

(define-private (is-streak-intact (user principal))
  (match (map-get? motivation-states { user: user })
    state (let ((blocks-since-last (- stacks-block-height (get last-action-block state))))
      (< blocks-since-last u144) ;; approximately 1 day
    )
    false
  )
)

(define-private (update-streak (user principal))
  (match (map-get? motivation-states { user: user })
    state (let (
      (is-intact (is-streak-intact user))
      (new-streak (if is-intact (+ (get current-streak state) u1) u1))
    )
      (map-set motivation-states
        { user: user }
        (merge state {
          current-streak: new-streak,
          longest-streak: (if (> new-streak (get longest-streak state))
            new-streak
            (get longest-streak state)
          )
        })
      )
      (ok new-streak)
    )
    err-not-found
  )
)

(define-private (adjust-motivation-score (current-score uint) (action-difficulty uint) (success bool))
  (let (
    (base-change (* action-difficulty u5))
    (change (if success base-change (- u0 base-change)))
  )
    (if success
      (if (>= (+ current-score change) u100)
        u100
        (+ current-score change)
      )
      (if (<= current-score change)
        u0
        (- current-score change)
      )
    )
  )
)

;; Public Functions

(define-public (initialize-user)
  (let (
    (existing-state (map-get? motivation-states { user: tx-sender }))
  )
    (asserts! (is-none existing-state) err-already-exists)
    
    (map-set motivation-states
      { user: tx-sender }
      {
        current-level: level-medium,
        current-streak: u0,
        longest-streak: u0,
        last-action-block: stacks-block-height,
        total-actions: u0,
        cold-start-count: u0,
        recovery-mode: false,
        motivation-score: u50
      }
    )
    
    (map-set user-cold-start-config
      { user: tx-sender }
      {
        threshold: u30,
        auto-trigger: true,
        preferred-intervention: intervention-micro-action,
        max-retries: u3
      }
    )
    
    (ok true)
  )
)

(define-public (record-action (action-type (string-utf8 50)) (difficulty uint) (success bool))
  (let (
    (state (unwrap! (map-get? motivation-states { user: tx-sender }) err-not-found))
    (new-action-id (increment-action-nonce))
    (motivation-before (get motivation-score state))
    (motivation-after (adjust-motivation-score motivation-before difficulty success))
    (new-level (calculate-motivation-level motivation-after))
  )
    (asserts! (<= difficulty u5) err-invalid-input)
    (asserts! (> (len action-type) u0) err-invalid-input)
    
    (map-set action-history
      { action-id: new-action-id }
      {
        user: tx-sender,
        action-type: action-type,
        difficulty: difficulty,
        completed-at: stacks-block-height,
        motivation-before: motivation-before,
        motivation-after: motivation-after
      }
    )
    
    (unwrap! (update-streak tx-sender) err-streak-broken)
    
    (map-set motivation-states
      { user: tx-sender }
      (merge state {
        motivation-score: motivation-after,
        current-level: new-level,
        last-action-block: stacks-block-height,
        total-actions: (+ (get total-actions state) u1)
      })
    )
    
    (var-set total-actions-recorded (+ (var-get total-actions-recorded) u1))
    
    (ok {
      action-id: new-action-id,
      new-motivation: motivation-after,
      new-level: new-level
    })
  )
)

(define-public (trigger-cold-start)
  (let (
    (state (unwrap! (map-get? motivation-states { user: tx-sender }) err-not-found))
    (config (unwrap! (map-get? user-cold-start-config { user: tx-sender }) err-not-found))
  )
    (asserts! (not (get recovery-mode state)) err-cold-start-active)
    (asserts! (< (get motivation-score state) (get threshold config)) err-insufficient-motivation)
    
    (map-set motivation-states
      { user: tx-sender }
      (merge state {
        recovery-mode: true,
        cold-start-count: (+ (get cold-start-count state) u1)
      })
    )
    
    (var-set total-cold-starts-triggered (+ (var-get total-cold-starts-triggered) u1))
    
    (ok (get cold-start-count state))
  )
)

(define-public (apply-recovery (intervention-type uint))
  (let (
    (state (unwrap! (map-get? motivation-states { user: tx-sender }) err-not-found))
  )
    (asserts! (get recovery-mode state) err-not-found)
    (asserts! (<= intervention-type intervention-reward) err-invalid-input)
    
    (let (
      (boost-amount (if (is-eq intervention-type intervention-micro-action)
        u10
        (if (is-eq intervention-type intervention-reminder)
          u15
          (if (is-eq intervention-type intervention-accountability)
            u20
            u25
          )
        )
      ))
      (new-score (if (>= (+ (get motivation-score state) boost-amount) u100)
        u100
        (+ (get motivation-score state) boost-amount)
      ))
    )
      (map-set motivation-states
        { user: tx-sender }
        (merge state {
          motivation-score: new-score,
          current-level: (calculate-motivation-level new-score),
          recovery-mode: false
        })
      )
      
      (var-set total-recoveries-applied (+ (var-get total-recoveries-applied) u1))
      
      (ok { new-score: new-score, boost: boost-amount })
    )
  )
)

(define-public (daily-check-in (motivation-level uint))
  (let (
    (current-day (/ stacks-block-height u144))
    (state (unwrap! (map-get? motivation-states { user: tx-sender }) err-not-found))
  )
    (asserts! (<= motivation-level u100) err-invalid-input)
    
    (map-set daily-check-ins
      { user: tx-sender, day: current-day }
      {
        checked-in: true,
        motivation-level: motivation-level,
        actions-completed: (get total-actions state)
      }
    )
    
    (ok current-day)
  )
)

(define-public (update-cold-start-config (threshold uint) (auto-trigger bool) (preferred-intervention uint))
  (let (
    (config (unwrap! (map-get? user-cold-start-config { user: tx-sender }) err-not-found))
  )
    (asserts! (<= threshold u100) err-invalid-input)
    (asserts! (<= preferred-intervention intervention-reward) err-invalid-input)
    
    (map-set user-cold-start-config
      { user: tx-sender }
      (merge config {
        threshold: threshold,
        auto-trigger: auto-trigger,
        preferred-intervention: preferred-intervention
      })
    )
    
    (ok true)
  )
)

;; Read-only Functions

(define-read-only (get-motivation-state (user principal))
  (map-get? motivation-states { user: user })
)

(define-read-only (check-motivation-level (user principal))
  (match (map-get? motivation-states { user: user })
    state (ok {
      level: (get current-level state),
      score: (get motivation-score state),
      streak: (get current-streak state),
      recovery-mode: (get recovery-mode state)
    })
    err-not-found
  )
)

(define-read-only (calculate-streak (user principal))
  (match (map-get? motivation-states { user: user })
    state (ok {
      current: (get current-streak state),
      longest: (get longest-streak state),
      intact: (is-streak-intact user)
    })
    err-not-found
  )
)

(define-read-only (get-action-history (action-id uint))
  (map-get? action-history { action-id: action-id })
)

(define-read-only (get-cold-start-config (user principal))
  (map-get? user-cold-start-config { user: user })
)

(define-read-only (get-daily-check-in (user principal) (day uint))
  (map-get? daily-check-ins { user: user, day: day })
)

(define-read-only (get-contract-statistics)
  (ok {
    total-actions: (var-get total-actions-recorded),
    total-cold-starts: (var-get total-cold-starts-triggered),
    total-recoveries: (var-get total-recoveries-applied),
    average-motivation: (var-get global-average-motivation)
  })
)

(define-read-only (needs-intervention (user principal))
  (match (map-get? motivation-states { user: user })
    state (match (map-get? user-cold-start-config { user: user })
      config (ok (< (get motivation-score state) (get threshold config)))
      err-not-found
    )
    err-not-found
  )
)

;; title: motivation-cold-start-solver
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

