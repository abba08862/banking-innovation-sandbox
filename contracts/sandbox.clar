
;; title: Banking Innovation Sandbox
;; version: 1.0.0
;; summary: A comprehensive regulatory sandbox for banking innovation testing
;; description: Enables financial institutions to test innovative products in a controlled,
;;              regulatory-compliant environment with consumer protection safeguards

;; ===== CONSTANTS =====

;; Error codes
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-INSTITUTION-NOT-FOUND (err u101))
(define-constant ERR-INSTITUTION-ALREADY-EXISTS (err u102))
(define-constant ERR-EXPERIMENT-NOT-FOUND (err u103))
(define-constant ERR-EXPERIMENT-ALREADY-EXISTS (err u104))
(define-constant ERR-INVALID-STATUS (err u105))
(define-constant ERR-INSUFFICIENT-FUNDS (err u106))
(define-constant ERR-EXPERIMENT-EXPIRED (err u107))
(define-constant ERR-INVALID-PARAMETERS (err u108))
(define-constant ERR-GRADUATION-CRITERIA-NOT-MET (err u109))
(define-constant ERR-CONSUMER-PROTECTION-VIOLATION (err u110))

;; Experiment status constants
(define-constant STATUS-PROPOSED u1)
(define-constant STATUS-APPROVED u2)
(define-constant STATUS-ACTIVE u3)
(define-constant STATUS-SUSPENDED u4)
(define-constant STATUS-GRADUATED u5)
(define-constant STATUS-TERMINATED u6)

;; Risk levels
(define-constant RISK-LOW u1)
(define-constant RISK-MEDIUM u2)
(define-constant RISK-HIGH u3)

;; Maximum values
(define-constant MAX-EXPERIMENTS-PER-INSTITUTION u10)
(define-constant MAX-CONSUMER-EXPOSURE u100000000) ;; 1000 STX
(define-constant MAX-EXPERIMENT-DURATION u31536000) ;; 1 year in seconds

;; ===== DATA VARIABLES =====

;; Contract deployer acts as primary regulator
(define-data-var contract-owner principal tx-sender)
(define-data-var next-experiment-id uint u1)
(define-data-var total-institutions uint u0)
(define-data-var total-experiments uint u0)

;; ===== DATA MAPS =====

;; Institution registry
(define-map institutions
  { institution-id: principal }
  {
    name: (string-ascii 50),
    registration-date: uint,
    compliance-status: bool,
    risk-profile: uint,
    total-experiments: uint,
    active-experiments: uint,
    consumer-protection-fund: uint,
    last-audit-date: uint,
    regulator-approved: bool
  }
)

;; Regulatory oversight permissions
(define-map regulators
  { regulator: principal }
  { authorized: bool, role: (string-ascii 20) }
)

;; Experiment definitions
(define-map experiments
  { experiment-id: uint }
  {
    institution: principal,
    name: (string-ascii 100),
    description: (string-ascii 500),
    status: uint,
    risk-level: uint,
    start-date: uint,
    end-date: uint,
    consumer-exposure-limit: uint,
    success-criteria: (string-ascii 200),
    current-consumers: uint,
    total-transactions: uint,
    created-at: uint
  }
)

;; Performance metrics tracking
(define-map performance-metrics
  { experiment-id: uint }
  {
    transaction-volume: uint,
    consumer-satisfaction: uint,
    incident-count: uint,
    compliance-score: uint,
    profitability-score: uint,
    risk-incidents: uint,
    last-updated: uint
  }
)

;; Stakeholder feedback system
(define-map feedback-records
  { experiment-id: uint, feedback-id: uint }
  {
    stakeholder: principal,
    feedback-type: (string-ascii 20),
    rating: uint,
    comments: (string-ascii 300),
    timestamp: uint,
    addressed: bool
  }
)

;; Consumer protection tracking
(define-map consumer-protection
  { experiment-id: uint }
  {
    total-exposure: uint,
    compensation-pool: uint,
    active-disputes: uint,
    resolved-disputes: uint,
    protection-violations: uint
  }
)

;; ===== AUTHORIZATION FUNCTIONS =====

(define-private (is-contract-owner)
  (is-eq tx-sender (var-get contract-owner))
)

(define-private (is-authorized-regulator)
  (default-to false (get authorized (map-get? regulators { regulator: tx-sender })))
)

(define-private (is-registered-institution)
  (is-some (map-get? institutions { institution-id: tx-sender }))
)

(define-private (has-regulatory-permission)
  (or (is-contract-owner) (is-authorized-regulator))
)

;; ===== INSTITUTION MANAGEMENT =====

;; Register a new financial institution in the sandbox
(define-public (register-institution 
    (name (string-ascii 50))
    (initial-protection-fund uint))
  (begin
    (asserts! (has-regulatory-permission) ERR-UNAUTHORIZED)
    (asserts! (is-none (map-get? institutions { institution-id: tx-sender })) 
              ERR-INSTITUTION-ALREADY-EXISTS)
    (asserts! (>= initial-protection-fund u1000000) ERR-INSUFFICIENT-FUNDS) ;; Min 10 STX
    
    (map-set institutions
      { institution-id: tx-sender }
      {
        name: name,
        registration-date: block-height,
        compliance-status: true,
        risk-profile: RISK-LOW,
        total-experiments: u0,
        active-experiments: u0,
        consumer-protection-fund: initial-protection-fund,
        last-audit-date: block-height,
        regulator-approved: false
      }
    )
    
    (var-set total-institutions (+ (var-get total-institutions) u1))
    (ok true)
  )
)

;; Approve institution for sandbox participation
(define-public (approve-institution (institution principal))
  (begin
    (asserts! (has-regulatory-permission) ERR-UNAUTHORIZED)
    (let ((institution-data (unwrap! (map-get? institutions { institution-id: institution })
                                     ERR-INSTITUTION-NOT-FOUND)))
      (map-set institutions
        { institution-id: institution }
        (merge institution-data { regulator-approved: true })
      )
      (ok true)
    )
  )
)

;; ===== EXPERIMENT MANAGEMENT =====

;; Propose a new experiment
(define-public (propose-experiment
    (name (string-ascii 100))
    (description (string-ascii 500))
    (risk-level uint)
    (duration uint)
    (consumer-exposure-limit uint)
    (success-criteria (string-ascii 200)))
  (begin
    (asserts! (is-registered-institution) ERR-UNAUTHORIZED)
    (asserts! (<= risk-level RISK-HIGH) ERR-INVALID-PARAMETERS)
    (asserts! (<= duration MAX-EXPERIMENT-DURATION) ERR-INVALID-PARAMETERS)
    (asserts! (<= consumer-exposure-limit MAX-CONSUMER-EXPOSURE) ERR-INVALID-PARAMETERS)
    
    (let ((experiment-id (var-get next-experiment-id))
          (institution-data (unwrap! (map-get? institutions { institution-id: tx-sender })
                                     ERR-INSTITUTION-NOT-FOUND)))
      
      (asserts! (get regulator-approved institution-data) ERR-UNAUTHORIZED)
      (asserts! (< (get active-experiments institution-data) MAX-EXPERIMENTS-PER-INSTITUTION)
                ERR-INVALID-PARAMETERS)
      
      (map-set experiments
        { experiment-id: experiment-id }
        {
          institution: tx-sender,
          name: name,
          description: description,
          status: STATUS-PROPOSED,
          risk-level: risk-level,
          start-date: u0,
          end-date: u0,
          consumer-exposure-limit: consumer-exposure-limit,
          success-criteria: success-criteria,
          current-consumers: u0,
          total-transactions: u0,
          created-at: block-height
        }
      )
      
      ;; Initialize performance metrics
      (map-set performance-metrics
        { experiment-id: experiment-id }
        {
          transaction-volume: u0,
          consumer-satisfaction: u0,
          incident-count: u0,
          compliance-score: u100,
          profitability-score: u0,
          risk-incidents: u0,
          last-updated: block-height
        }
      )
      
      ;; Initialize consumer protection tracking
      (map-set consumer-protection
        { experiment-id: experiment-id }
        {
          total-exposure: u0,
          compensation-pool: u0,
          active-disputes: u0,
          resolved-disputes: u0,
          protection-violations: u0
        }
      )
      
      (var-set next-experiment-id (+ experiment-id u1))
      (var-set total-experiments (+ (var-get total-experiments) u1))
      (ok experiment-id)
    )
  )
)

;; Approve experiment for testing
(define-public (approve-experiment (experiment-id uint))
  (begin
    (asserts! (has-regulatory-permission) ERR-UNAUTHORIZED)
    (let ((experiment-data (unwrap! (map-get? experiments { experiment-id: experiment-id })
                                    ERR-EXPERIMENT-NOT-FOUND)))
      (asserts! (is-eq (get status experiment-data) STATUS-PROPOSED) ERR-INVALID-STATUS)
      
      (map-set experiments
        { experiment-id: experiment-id }
        (merge experiment-data {
          status: STATUS-APPROVED,
          start-date: block-height,
          end-date: (+ block-height u144000) ;; ~100 days default
        })
      )
      (ok true)
    )
  )
)

;; Activate approved experiment
(define-public (activate-experiment (experiment-id uint))
  (begin
    (let ((experiment-data (unwrap! (map-get? experiments { experiment-id: experiment-id })
                                    ERR-EXPERIMENT-NOT-FOUND)))
      (asserts! (is-eq tx-sender (get institution experiment-data)) ERR-UNAUTHORIZED)
      (asserts! (is-eq (get status experiment-data) STATUS-APPROVED) ERR-INVALID-STATUS)
      
      (map-set experiments
        { experiment-id: experiment-id }
        (merge experiment-data { status: STATUS-ACTIVE })
      )
      
      ;; Update institution active experiments count
      (let ((institution-data (unwrap! (map-get? institutions { institution-id: tx-sender })
                                       ERR-INSTITUTION-NOT-FOUND)))
        (map-set institutions
          { institution-id: tx-sender }
          (merge institution-data {
            active-experiments: (+ (get active-experiments institution-data) u1),
            total-experiments: (+ (get total-experiments institution-data) u1)
          })
        )
      )
      (ok true)
    )
  )
)

;; ===== PERFORMANCE MONITORING =====

;; Update experiment performance metrics
(define-public (update-performance-metrics
    (experiment-id uint)
    (transaction-volume uint)
    (consumer-satisfaction uint)
    (incident-count uint))
  (begin
    (let ((experiment-data (unwrap! (map-get? experiments { experiment-id: experiment-id })
                                    ERR-EXPERIMENT-NOT-FOUND)))
      (asserts! (is-eq tx-sender (get institution experiment-data)) ERR-UNAUTHORIZED)
      (asserts! (is-eq (get status experiment-data) STATUS-ACTIVE) ERR-INVALID-STATUS)
      (asserts! (<= consumer-satisfaction u100) ERR-INVALID-PARAMETERS)
      
      (let ((current-metrics (unwrap! (map-get? performance-metrics { experiment-id: experiment-id })
                                      ERR-EXPERIMENT-NOT-FOUND)))
        (map-set performance-metrics
          { experiment-id: experiment-id }
          (merge current-metrics {
            transaction-volume: (+ (get transaction-volume current-metrics) transaction-volume),
            consumer-satisfaction: consumer-satisfaction,
            incident-count: (+ (get incident-count current-metrics) incident-count),
            last-updated: block-height
          })
        )
      )
      (ok true)
    )
  )
)

;; Record risk incident
(define-public (record-risk-incident (experiment-id uint) (severity uint))
  (begin
    (asserts! (has-regulatory-permission) ERR-UNAUTHORIZED)
    (let ((current-metrics (unwrap! (map-get? performance-metrics { experiment-id: experiment-id })
                                    ERR-EXPERIMENT-NOT-FOUND)))
      (map-set performance-metrics
        { experiment-id: experiment-id }
        (merge current-metrics {
          risk-incidents: (+ (get risk-incidents current-metrics) u1),
          compliance-score: (if (> severity u2) 
                              (- (get compliance-score current-metrics) u10)
                              (- (get compliance-score current-metrics) u5)),
          last-updated: block-height
        })
      )
      
      ;; Auto-suspend if too many high-severity incidents
      (if (and (> severity u2) (>= (get risk-incidents current-metrics) u3))
        (suspend-experiment experiment-id)
        (ok true)
      )
    )
  )
)

;; ===== STAKEHOLDER FEEDBACK =====

;; Submit stakeholder feedback
(define-public (submit-feedback
    (experiment-id uint)
    (feedback-id uint)
    (feedback-type (string-ascii 20))
    (rating uint)
    (comments (string-ascii 300)))
  (begin
    (asserts! (<= rating u10) ERR-INVALID-PARAMETERS)
    (asserts! (is-some (map-get? experiments { experiment-id: experiment-id }))
              ERR-EXPERIMENT-NOT-FOUND)
    
    (map-set feedback-records
      { experiment-id: experiment-id, feedback-id: feedback-id }
      {
        stakeholder: tx-sender,
        feedback-type: feedback-type,
        rating: rating,
        comments: comments,
        timestamp: block-height,
        addressed: false
      }
    )
    (ok true)
  )
)

;; Address feedback (mark as resolved)
(define-public (address-feedback (experiment-id uint) (feedback-id uint))
  (begin
    (let ((experiment-data (unwrap! (map-get? experiments { experiment-id: experiment-id })
                                    ERR-EXPERIMENT-NOT-FOUND))
          (feedback-data (unwrap! (map-get? feedback-records 
                                           { experiment-id: experiment-id, feedback-id: feedback-id })
                                  ERR-EXPERIMENT-NOT-FOUND)))
      (asserts! (is-eq tx-sender (get institution experiment-data)) ERR-UNAUTHORIZED)
      
      (map-set feedback-records
        { experiment-id: experiment-id, feedback-id: feedback-id }
        (merge feedback-data { addressed: true })
      )
      (ok true)
    )
  )
)

;; ===== CONSUMER PROTECTION =====

;; Update consumer exposure tracking
(define-public (update-consumer-exposure (experiment-id uint) (exposure-amount uint))
  (begin
    (let ((experiment-data (unwrap! (map-get? experiments { experiment-id: experiment-id })
                                    ERR-EXPERIMENT-NOT-FOUND))
          (protection-data (unwrap! (map-get? consumer-protection { experiment-id: experiment-id })
                                    ERR-EXPERIMENT-NOT-FOUND)))
      
      (asserts! (is-eq tx-sender (get institution experiment-data)) ERR-UNAUTHORIZED)
      (asserts! (is-eq (get status experiment-data) STATUS-ACTIVE) ERR-INVALID-STATUS)
      
      (let ((new-total-exposure (+ (get total-exposure protection-data) exposure-amount)))
        (asserts! (<= new-total-exposure (get consumer-exposure-limit experiment-data))
                  ERR-CONSUMER-PROTECTION-VIOLATION)
        
        (map-set consumer-protection
          { experiment-id: experiment-id }
          (merge protection-data { total-exposure: new-total-exposure })
        )
        (ok true)
      )
    )
  )
)

;; Record consumer dispute
(define-public (record-consumer-dispute (experiment-id uint))
  (begin
    (asserts! (has-regulatory-permission) ERR-UNAUTHORIZED)
    (let ((protection-data (unwrap! (map-get? consumer-protection { experiment-id: experiment-id })
                                    ERR-EXPERIMENT-NOT-FOUND)))
      (map-set consumer-protection
        { experiment-id: experiment-id }
        (merge protection-data {
          active-disputes: (+ (get active-disputes protection-data) u1)
        })
      )
      (ok true)
    )
  )
)

;; ===== EXPERIMENT LIFECYCLE =====

;; Suspend experiment due to issues
(define-public (suspend-experiment (experiment-id uint))
  (begin
    (asserts! (has-regulatory-permission) ERR-UNAUTHORIZED)
    (let ((experiment-data (unwrap! (map-get? experiments { experiment-id: experiment-id })
                                    ERR-EXPERIMENT-NOT-FOUND)))
      (asserts! (is-eq (get status experiment-data) STATUS-ACTIVE) ERR-INVALID-STATUS)
      
      (map-set experiments
        { experiment-id: experiment-id }
        (merge experiment-data { status: STATUS-SUSPENDED })
      )
      (ok true)
    )
  )
)

;; Graduate experiment to full market deployment
(define-public (graduate-experiment (experiment-id uint))
  (begin
    (asserts! (has-regulatory-permission) ERR-UNAUTHORIZED)
    (let ((experiment-data (unwrap! (map-get? experiments { experiment-id: experiment-id })
                                    ERR-EXPERIMENT-NOT-FOUND))
          (metrics-data (unwrap! (map-get? performance-metrics { experiment-id: experiment-id })
                                 ERR-EXPERIMENT-NOT-FOUND))
          (protection-data (unwrap! (map-get? consumer-protection { experiment-id: experiment-id })
                                    ERR-EXPERIMENT-NOT-FOUND)))
      
      (asserts! (is-eq (get status experiment-data) STATUS-ACTIVE) ERR-INVALID-STATUS)
      
      ;; Check graduation criteria
      (asserts! (>= (get compliance-score metrics-data) u80) ERR-GRADUATION-CRITERIA-NOT-MET)
      (asserts! (>= (get consumer-satisfaction metrics-data) u70) ERR-GRADUATION-CRITERIA-NOT-MET)
      (asserts! (<= (get risk-incidents metrics-data) u2) ERR-GRADUATION-CRITERIA-NOT-MET)
      (asserts! (is-eq (get active-disputes protection-data) u0) ERR-GRADUATION-CRITERIA-NOT-MET)
      
      (map-set experiments
        { experiment-id: experiment-id }
        (merge experiment-data { status: STATUS-GRADUATED })
      )
      
      ;; Update institution stats
      (let ((institution-data (unwrap! (map-get? institutions { institution-id: (get institution experiment-data) })
                                       ERR-INSTITUTION-NOT-FOUND)))
        (map-set institutions
          { institution-id: (get institution experiment-data) }
          (merge institution-data {
            active-experiments: (- (get active-experiments institution-data) u1)
          })
        )
      )
      (ok true)
    )
  )
)

;; Terminate experiment
(define-public (terminate-experiment (experiment-id uint) (reason (string-ascii 100)))
  (begin
    (asserts! (has-regulatory-permission) ERR-UNAUTHORIZED)
    (let ((experiment-data (unwrap! (map-get? experiments { experiment-id: experiment-id })
                                    ERR-EXPERIMENT-NOT-FOUND)))
      (asserts! (or (is-eq (get status experiment-data) STATUS-ACTIVE)
                    (is-eq (get status experiment-data) STATUS-SUSPENDED)) ERR-INVALID-STATUS)
      
      (map-set experiments
        { experiment-id: experiment-id }
        (merge experiment-data { status: STATUS-TERMINATED })
      )
      
      ;; Update institution stats
      (let ((institution-data (unwrap! (map-get? institutions { institution-id: (get institution experiment-data) })
                                       ERR-INSTITUTION-NOT-FOUND)))
        (map-set institutions
          { institution-id: (get institution experiment-data) }
          (merge institution-data {
            active-experiments: (if (> (get active-experiments institution-data) u0)
                                  (- (get active-experiments institution-data) u1)
                                  u0)
          })
        )
      )
      (ok true)
    )
  )
)

;; ===== REGULATORY FUNCTIONS =====

;; Add authorized regulator
(define-public (add-regulator (regulator principal) (role (string-ascii 20)))
  (begin
    (asserts! (is-contract-owner) ERR-UNAUTHORIZED)
    (map-set regulators
      { regulator: regulator }
      { authorized: true, role: role }
    )
    (ok true)
  )
)

;; Remove regulator authorization
(define-public (remove-regulator (regulator principal))
  (begin
    (asserts! (is-contract-owner) ERR-UNAUTHORIZED)
    (map-set regulators
      { regulator: regulator }
      { authorized: false, role: "" }
    )
    (ok true)
  )
)

;; ===== READ-ONLY FUNCTIONS =====

;; Get institution details
(define-read-only (get-institution (institution principal))
  (map-get? institutions { institution-id: institution })
)

;; Get experiment details
(define-read-only (get-experiment (experiment-id uint))
  (map-get? experiments { experiment-id: experiment-id })
)

;; Get performance metrics
(define-read-only (get-performance-metrics (experiment-id uint))
  (map-get? performance-metrics { experiment-id: experiment-id })
)

;; Get consumer protection data
(define-read-only (get-consumer-protection (experiment-id uint))
  (map-get? consumer-protection { experiment-id: experiment-id })
)

;; Get feedback record
(define-read-only (get-feedback (experiment-id uint) (feedback-id uint))
  (map-get? feedback-records { experiment-id: experiment-id, feedback-id: feedback-id })
)

;; Get sandbox statistics
(define-read-only (get-sandbox-stats)
  {
    total-institutions: (var-get total-institutions),
    total-experiments: (var-get total-experiments),
    next-experiment-id: (var-get next-experiment-id)
  }
)

;; Check if address is authorized regulator
(define-read-only (is-regulator (address principal))
  (default-to false (get authorized (map-get? regulators { regulator: address })))
)

