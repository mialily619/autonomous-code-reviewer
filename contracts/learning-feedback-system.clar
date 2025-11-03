;; Learning Feedback System
;; Learns from approved and rejected suggestions, adapts to team coding standards,
;; generates explanations, and tracks code quality improvement metrics

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-input (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-already-processed (err u204))

;; Feedback types
(define-constant feedback-approved u1)
(define-constant feedback-rejected u2)
(define-constant feedback-modified u3)

;; Suggestion categories
(define-constant category-refactoring u1)
(define-constant category-security u2)
(define-constant category-performance u3)
(define-constant category-style u4)
(define-constant category-documentation u5)

;; Data Variables
(define-data-var suggestion-counter uint u0)
(define-data-var total-feedback-received uint u0)
(define-data-var accuracy-rate uint u0)
(define-data-var learning-iterations uint u0)

;; Data Maps
(define-map suggestions
  { suggestion-id: uint }
  {
    reviewer: principal,
    category: uint,
    title: (string-utf8 128),
    description: (string-utf8 512),
    code-snippet: (string-utf8 256),
    analysis-id: uint,
    timestamp: uint,
    processed: bool
  }
)

(define-map feedback-records
  { suggestion-id: uint }
  {
    feedback-type: uint,
    provided-by: principal,
    comment: (string-utf8 256),
    timestamp: uint,
    applied: bool
  }
)

(define-map coding-standards
  { standard-id: uint }
  {
    standard-name: (string-ascii 64),
    category: uint,
    rule-description: (string-utf8 256),
    enforcement-level: uint,
    adoption-count: uint
  }
)

(define-map quality-metrics
  { metric-period: uint }
  {
    total-suggestions: uint,
    approved-suggestions: uint,
    rejected-suggestions: uint,
    avg-resolution-time: uint,
    improvement-percentage: uint
  }
)

(define-map team-preferences
  { team-id: principal }
  {
    style-preference: (string-ascii 32),
    complexity-tolerance: uint,
    auto-apply-enabled: bool,
    notification-enabled: bool
  }
)

(define-map learning-patterns
  { pattern-id: uint }
  {
    pattern-type: uint,
    success-rate: uint,
    total-applications: uint,
    last-updated: uint,
    confidence-score: uint
  }
)

;; Suggestion Management Functions
(define-public (create-suggestion
  (category uint)
  (title (string-utf8 128))
  (description (string-utf8 512))
  (code-snippet (string-utf8 256))
  (analysis-id uint)
)
  (let
    (
      (suggestion-id (+ (var-get suggestion-counter) u1))
    )
    (asserts! (<= category category-documentation) err-invalid-input)
    (asserts! (> (len title) u0) err-invalid-input)
    (var-set suggestion-counter suggestion-id)
    (ok (map-set suggestions
      { suggestion-id: suggestion-id }
      {
        reviewer: tx-sender,
        category: category,
        title: title,
        description: description,
        code-snippet: code-snippet,
        analysis-id: analysis-id,
        timestamp: stacks-block-height,
        processed: false
      }
    ))
  )
)

(define-public (submit-feedback
  (suggestion-id uint)
  (feedback-type uint)
  (comment (string-utf8 256))
  (applied bool)
)
  (let
    (
      (suggestion (unwrap! (map-get? suggestions { suggestion-id: suggestion-id }) err-not-found))
    )
    (asserts! (<= feedback-type feedback-modified) err-invalid-input)
    (asserts! (not (get processed suggestion)) err-already-processed)
    (var-set total-feedback-received (+ (var-get total-feedback-received) u1))
    (map-set feedback-records
      { suggestion-id: suggestion-id }
      {
        feedback-type: feedback-type,
        provided-by: tx-sender,
        comment: comment,
        timestamp: stacks-block-height,
        applied: applied
      }
    )
    (map-set suggestions
      { suggestion-id: suggestion-id }
      (merge suggestion { processed: true })
    )
    (unwrap! (update-learning-patterns feedback-type category-refactoring) (ok true))
    (ok true)
  )
)

(define-public (register-coding-standard
  (standard-id uint)
  (standard-name (string-ascii 64))
  (category uint)
  (rule-description (string-utf8 256))
  (enforcement-level uint)
)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= category category-documentation) err-invalid-input)
    (ok (map-set coding-standards
      { standard-id: standard-id }
      {
        standard-name: standard-name,
        category: category,
        rule-description: rule-description,
        enforcement-level: enforcement-level,
        adoption-count: u0
      }
    ))
  )
)

(define-public (update-team-preferences
  (team-id principal)
  (style (string-ascii 32))
  (complexity-tolerance uint)
  (auto-apply bool)
  (notifications bool)
)
  (begin
    (asserts! (or (is-eq tx-sender contract-owner) (is-eq tx-sender team-id)) err-unauthorized)
    (ok (map-set team-preferences
      { team-id: team-id }
      {
        style-preference: style,
        complexity-tolerance: complexity-tolerance,
        auto-apply-enabled: auto-apply,
        notification-enabled: notifications
      }
    ))
  )
)

(define-public (record-quality-metrics
  (period uint)
  (total uint)
  (approved uint)
  (rejected uint)
  (avg-time uint)
  (improvement uint)
)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set quality-metrics
      { metric-period: period }
      {
        total-suggestions: total,
        approved-suggestions: approved,
        rejected-suggestions: rejected,
        avg-resolution-time: avg-time,
        improvement-percentage: improvement
      }
    ))
  )
)

(define-public (initialize-learning-pattern
  (pattern-id uint)
  (pattern-type uint)
  (initial-confidence uint)
)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set learning-patterns
      { pattern-id: pattern-id }
      {
        pattern-type: pattern-type,
        success-rate: u0,
        total-applications: u0,
        last-updated: stacks-block-height,
        confidence-score: initial-confidence
      }
    ))
  )
)

(define-private (update-learning-patterns (feedback-type uint) (category uint))
  (let
    (
      (iterations (var-get learning-iterations))
      (is-success (is-eq feedback-type feedback-approved))
    )
    (var-set learning-iterations (+ iterations u1))
    (if is-success
      (var-set accuracy-rate (+ (var-get accuracy-rate) u1))
      (var-set accuracy-rate (var-get accuracy-rate))
    )
    (ok true)
  )
)

(define-public (increment-standard-adoption (standard-id uint))
  (let
    (
      (standard (unwrap! (map-get? coding-standards { standard-id: standard-id }) err-not-found))
      (current-count (get adoption-count standard))
    )
    (ok (map-set coding-standards
      { standard-id: standard-id }
      (merge standard { adoption-count: (+ current-count u1) })
    ))
  )
)

(define-public (update-pattern-confidence
  (pattern-id uint)
  (new-confidence uint)
  (applications uint)
)
  (let
    (
      (pattern (unwrap! (map-get? learning-patterns { pattern-id: pattern-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-confidence u100) err-invalid-input)
    (ok (map-set learning-patterns
      { pattern-id: pattern-id }
      (merge pattern {
        confidence-score: new-confidence,
        total-applications: (+ (get total-applications pattern) applications),
        last-updated: stacks-block-height
      })
    ))
  )
)

;; Read-only Functions
(define-read-only (get-suggestion (suggestion-id uint))
  (map-get? suggestions { suggestion-id: suggestion-id })
)

(define-read-only (get-feedback (suggestion-id uint))
  (map-get? feedback-records { suggestion-id: suggestion-id })
)

(define-read-only (get-coding-standard (standard-id uint))
  (map-get? coding-standards { standard-id: standard-id })
)

(define-read-only (get-quality-metrics (period uint))
  (map-get? quality-metrics { metric-period: period })
)

(define-read-only (get-team-preferences (team-id principal))
  (map-get? team-preferences { team-id: team-id })
)

(define-read-only (get-learning-pattern (pattern-id uint))
  (map-get? learning-patterns { pattern-id: pattern-id })
)

(define-read-only (get-total-suggestions)
  (ok (var-get suggestion-counter))
)

(define-read-only (get-total-feedback)
  (ok (var-get total-feedback-received))
)

(define-read-only (get-accuracy-rate)
  (ok (var-get accuracy-rate))
)

(define-read-only (get-learning-iterations)
  (ok (var-get learning-iterations))
)

(define-read-only (calculate-success-rate)
  (let
    (
      (total (var-get total-feedback-received))
      (accurate (var-get accuracy-rate))
    )
    (if (> total u0)
      (ok (/ (* accurate u100) total))
      (ok u0)
    )
  )
)


;; title: learning-feedback-system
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

