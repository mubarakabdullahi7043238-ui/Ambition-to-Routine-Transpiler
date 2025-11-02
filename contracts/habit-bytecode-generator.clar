;; habit-bytecode-generator
;; Translates abstract aims into executable micro-steps

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-input (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-goal-completed (err u105))
(define-constant err-step-already-completed (err u106))
(define-constant err-invalid-status (err u107))

;; Goal status constants
(define-constant status-active u1)
(define-constant status-paused u2)
(define-constant status-completed u3)
(define-constant status-abandoned u4)

;; Data Variables
(define-data-var goal-id-nonce uint u0)
(define-data-var step-id-nonce uint u0)
(define-data-var total-goals-created uint u0)
(define-data-var total-steps-completed uint u0)

;; Data Maps
(define-map goals
  { goal-id: uint }
  {
    owner: principal,
    title: (string-utf8 100),
    description: (string-utf8 500),
    target-days: uint,
    created-at: uint,
    status: uint,
    total-steps: uint,
    completed-steps: uint,
    reward-amount: uint
  }
)

(define-map micro-steps
  { step-id: uint }
  {
    goal-id: uint,
    description: (string-utf8 200),
    difficulty: uint,
    scheduled-day: uint,
    completed: bool,
    completed-at: (optional uint)
  }
)

(define-map user-goals
  { user: principal, goal-id: uint }
  { active: bool }
)

(define-map goal-steps
  { goal-id: uint, step-index: uint }
  { step-id: uint }
)

(define-map user-statistics
  { user: principal }
  {
    total-goals: uint,
    completed-goals: uint,
    total-steps-completed: uint,
    current-streak: uint,
    longest-streak: uint
  }
)

;; Private Functions

(define-private (increment-goal-nonce)
  (let ((current-nonce (var-get goal-id-nonce)))
    (var-set goal-id-nonce (+ current-nonce u1))
    current-nonce
  )
)

(define-private (increment-step-nonce)
  (let ((current-nonce (var-get step-id-nonce)))
    (var-set step-id-nonce (+ current-nonce u1))
    current-nonce
  )
)

(define-private (is-goal-owner (goal-id uint) (user principal))
  (match (map-get? goals { goal-id: goal-id })
    goal (is-eq (get owner goal) user)
    false
  )
)

(define-private (update-user-stats (user principal) (goals-delta int) (completed-goals-delta int) (steps-delta int))
  (let (
    (current-stats (default-to 
      { total-goals: u0, completed-goals: u0, total-steps-completed: u0, current-streak: u0, longest-streak: u0 }
      (map-get? user-statistics { user: user })
    ))
  )
    (map-set user-statistics
      { user: user }
      {
        total-goals: (if (> goals-delta 0) 
          (+ (get total-goals current-stats) (to-uint goals-delta)) 
          (get total-goals current-stats)
        ),
        completed-goals: (if (> completed-goals-delta 0)
          (+ (get completed-goals current-stats) (to-uint completed-goals-delta))
          (get completed-goals current-stats)
        ),
        total-steps-completed: (if (> steps-delta 0)
          (+ (get total-steps-completed current-stats) (to-uint steps-delta))
          (get total-steps-completed current-stats)
        ),
        current-streak: (get current-streak current-stats),
        longest-streak: (get longest-streak current-stats)
      }
    )
    (ok true)
  )
)

;; Public Functions

(define-public (register-goal (title (string-utf8 100)) (description (string-utf8 500)) (target-days uint))
  (let (
    (new-goal-id (increment-goal-nonce))
  )
    (asserts! (> (len title) u0) err-invalid-input)
    (asserts! (> target-days u0) err-invalid-input)
    
    (map-set goals
      { goal-id: new-goal-id }
      {
        owner: tx-sender,
        title: title,
        description: description,
        target-days: target-days,
        created-at: stacks-block-height,
        status: status-active,
        total-steps: u0,
        completed-steps: u0,
        reward-amount: u0
      }
    )
    
    (map-set user-goals
      { user: tx-sender, goal-id: new-goal-id }
      { active: true }
    )
    
    (var-set total-goals-created (+ (var-get total-goals-created) u1))
    (unwrap-panic (update-user-stats tx-sender 1 0 0))
    
    (ok new-goal-id)
  )
)

(define-public (add-micro-step (goal-id uint) (description (string-utf8 200)) (difficulty uint) (scheduled-day uint))
  (let (
    (goal (unwrap! (map-get? goals { goal-id: goal-id }) err-not-found))
    (new-step-id (increment-step-nonce))
    (current-steps (get total-steps goal))
  )
    (asserts! (is-goal-owner goal-id tx-sender) err-unauthorized)
    (asserts! (is-eq (get status goal) status-active) err-invalid-status)
    (asserts! (> (len description) u0) err-invalid-input)
    (asserts! (<= difficulty u5) err-invalid-input)
    
    (map-set micro-steps
      { step-id: new-step-id }
      {
        goal-id: goal-id,
        description: description,
        difficulty: difficulty,
        scheduled-day: scheduled-day,
        completed: false,
        completed-at: none
      }
    )
    
    (map-set goal-steps
      { goal-id: goal-id, step-index: current-steps }
      { step-id: new-step-id }
    )
    
    (map-set goals
      { goal-id: goal-id }
      (merge goal { total-steps: (+ current-steps u1) })
    )
    
    (ok new-step-id)
  )
)

(define-public (record-completion (step-id uint))
  (let (
    (step (unwrap! (map-get? micro-steps { step-id: step-id }) err-not-found))
    (goal (unwrap! (map-get? goals { goal-id: (get goal-id step) }) err-not-found))
  )
    (asserts! (is-goal-owner (get goal-id step) tx-sender) err-unauthorized)
    (asserts! (not (get completed step)) err-step-already-completed)
    
    (map-set micro-steps
      { step-id: step-id }
      (merge step { 
        completed: true, 
        completed-at: (some stacks-block-height) 
      })
    )
    
    (let ((new-completed-count (+ (get completed-steps goal) u1)))
      (map-set goals
        { goal-id: (get goal-id step) }
        (merge goal { completed-steps: new-completed-count })
      )
      
      (var-set total-steps-completed (+ (var-get total-steps-completed) u1))
      (unwrap-panic (update-user-stats tx-sender 0 0 1))
      
      (if (is-eq new-completed-count (get total-steps goal))
        (begin
          (map-set goals
            { goal-id: (get goal-id step) }
            (merge goal { 
              completed-steps: new-completed-count,
              status: status-completed 
            })
          )
          (unwrap-panic (update-user-stats tx-sender 0 1 0))
          (ok { completed: true, goal-completed: true })
        )
        (ok { completed: true, goal-completed: false })
      )
    )
  )
)

(define-public (update-goal-status (goal-id uint) (new-status uint))
  (let (
    (goal (unwrap! (map-get? goals { goal-id: goal-id }) err-not-found))
  )
    (asserts! (is-goal-owner goal-id tx-sender) err-unauthorized)
    (asserts! (or (is-eq new-status status-active) 
                  (is-eq new-status status-paused)
                  (is-eq new-status status-abandoned)) err-invalid-status)
    
    (map-set goals
      { goal-id: goal-id }
      (merge goal { status: new-status })
    )
    
    (ok true)
  )
)

;; Read-only Functions

(define-read-only (get-goal (goal-id uint))
  (map-get? goals { goal-id: goal-id })
)

(define-read-only (get-micro-step (step-id uint))
  (map-get? micro-steps { step-id: step-id })
)

(define-read-only (get-goal-step (goal-id uint) (step-index uint))
  (match (map-get? goal-steps { goal-id: goal-id, step-index: step-index })
    entry (map-get? micro-steps { step-id: (get step-id entry) })
    none
  )
)

(define-read-only (get-progress (goal-id uint))
  (match (map-get? goals { goal-id: goal-id })
    goal (ok {
      total-steps: (get total-steps goal),
      completed-steps: (get completed-steps goal),
      status: (get status goal),
      progress-percentage: (if (> (get total-steps goal) u0)
        (/ (* (get completed-steps goal) u100) (get total-steps goal))
        u0
      )
    })
    err-not-found
  )
)

(define-read-only (get-user-statistics (user principal))
  (map-get? user-statistics { user: user })
)

(define-read-only (get-contract-stats)
  (ok {
    total-goals: (var-get total-goals-created),
    total-steps-completed: (var-get total-steps-completed),
    current-goal-nonce: (var-get goal-id-nonce),
    current-step-nonce: (var-get step-id-nonce)
  })
)

(define-read-only (is-user-goal-owner (goal-id uint) (user principal))
  (is-goal-owner goal-id user)
)

;; title: habit-bytecode-generator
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

