;; HeritageX Cultural Vault Contract
;; Manages heritage NFT preservation, funding, and access control

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u200))
(define-constant ERR_NOT_FOUND (err u201))
(define-constant ERR_INSUFFICIENT_FUNDS (err u202))
(define-constant ERR_INVALID_AMOUNT (err u203))
(define-constant ERR_ALREADY_DEPOSITED (err u204))
(define-constant ERR_NOT_DEPOSITED (err u205))
(define-constant ERR_ACCESS_DENIED (err u206))
(define-constant ERR_INVALID_DURATION (err u207))
(define-constant ERR_PROJECT_NOT_ACTIVE (err u208))
(define-constant ERR_FUNDING_GOAL_REACHED (err u209))

;; Access level constants
(define-constant ACCESS_PUBLIC "public")
(define-constant ACCESS_EDUCATIONAL "educational")
(define-constant ACCESS_RESEARCH "research")
(define-constant ACCESS_INSTITUTIONAL "institutional")
(define-constant ACCESS_RESTRICTED "restricted")

;; Preservation status constants
(define-constant STATUS_EXCELLENT "excellent")
(define-constant STATUS_GOOD "good")
(define-constant STATUS_FAIR "fair")
(define-constant STATUS_POOR "poor")
(define-constant STATUS_CRITICAL "critical")

;; Minimum funding amounts
(define-constant MIN_PRESERVATION_FUNDING u100000) ;; 0.1 STX
(define-constant MIN_ACCESS_FEE u10000) ;; 0.01 STX

;; Data Variables
(define-data-var total-vault-balance uint u0)
(define-data-var total-preservation-projects uint u0)
(define-data-var total-access-requests uint u0)
(define-data-var next-project-id uint u1)
(define-data-var next-access-request-id uint u1)

;; Data Maps
(define-map vault-deposits
  { token-id: uint }
  {
    depositor: principal,
    deposit-date: uint,
    access-level: (string-ascii 20),
    preservation-priority: uint,
    funding-received: uint,
    last-maintenance: uint,
    educational-views: uint,
    research-citations: uint
  }
)

(define-map preservation-projects
  { project-id: uint }
  {
    token-id: uint,
    creator: principal,
    title: (string-utf8 100),
    description: (string-utf8 300),
    funding-goal: uint,
    current-funding: uint,
    deadline: uint,
    status: (string-ascii 20),
    created-at: uint,
    contributors-count: uint,
    completion-percentage: uint
  }
)

(define-map project-contributions
  { project-id: uint, contributor: principal }
  {
    amount: uint,
    contribution-date: uint,
    motivation: (string-utf8 200)
  }
)

(define-map access-requests
  { request-id: uint }
  {
    requester: principal,
    token-id: uint,
    access-type: (string-ascii 20),
    purpose: (string-utf8 200),
    duration-blocks: uint,
    fee-paid: uint,
    status: (string-ascii 15),
    requested-at: uint,
    approved-at: (optional uint),
    approved-by: (optional principal)
  }
)

(define-map heritage-access-permissions
  { token-id: uint, user: principal }
  {
    access-level: (string-ascii 20),
    granted-at: uint,
    expires-at: uint,
    usage-count: uint,
    last-accessed: uint
  }
)

(define-map cultural-impact-metrics
  { token-id: uint }
  {
    educational-impact: uint,
    research-value: uint,
    cultural-engagement: uint,
    preservation-urgency: uint,
    community-interest: uint,
    global-significance: uint
  }
)

;; Deposit and Vault Management
(define-public (deposit-heritage (token-id uint) (access-level (string-ascii 20)) (preservation-priority uint))
  (begin
    ;; Validate access level
    (asserts! (or
      (is-eq access-level ACCESS_PUBLIC)
      (is-eq access-level ACCESS_EDUCATIONAL)
      (is-eq access-level ACCESS_RESEARCH)
      (is-eq access-level ACCESS_INSTITUTIONAL)
      (is-eq access-level ACCESS_RESTRICTED)
    ) ERR_NOT_AUTHORIZED)
    
    ;; Validate preservation priority (1-100)
    (asserts! (and (> preservation-priority u0) (<= preservation-priority u100)) ERR_INVALID_AMOUNT)
    
    ;; Check if already deposited
    (asserts! (is-none (map-get? vault-deposits { token-id: token-id })) ERR_ALREADY_DEPOSITED)
    
    ;; Create vault deposit record
    (map-set vault-deposits
      { token-id: token-id }
      {
        depositor: tx-sender,
        deposit-date: stacks-block-height,
        access-level: access-level,
        preservation-priority: preservation-priority,
        funding-received: u0,
        last-maintenance: stacks-block-height,
        educational-views: u0,
        research-citations: u0
      }
    )
    
    ;; Initialize cultural impact metrics
    (map-set cultural-impact-metrics
      { token-id: token-id }
      {
        educational-impact: u10,
        research-value: u10,
        cultural-engagement: u10,
        preservation-urgency: preservation-priority,
        community-interest: u0,
        global-significance: u10
      }
    )
    
    (ok true)
  )
)

(define-public (withdraw-heritage (token-id uint))
  (let (
    (deposit-info (unwrap! (map-get? vault-deposits { token-id: token-id }) ERR_NOT_DEPOSITED))
  )
    ;; Only depositor can withdraw
    (asserts! (is-eq tx-sender (get depositor deposit-info)) ERR_NOT_AUTHORIZED)
    
    ;; Remove from vault
    (map-delete vault-deposits { token-id: token-id })
    (map-delete cultural-impact-metrics { token-id: token-id })
    
    (ok true)
  )
)

;; Preservation Project Management
(define-public (create-preservation-project 
    (token-id uint)
    (title (string-utf8 100))
    (description (string-utf8 300))
    (funding-goal uint)
    (duration-blocks uint)
  )
  (let (
    (project-id (var-get next-project-id))
    (deposit-info (unwrap! (map-get? vault-deposits { token-id: token-id }) ERR_NOT_DEPOSITED))
  )
    ;; Only depositor can create preservation projects
    (asserts! (is-eq tx-sender (get depositor deposit-info)) ERR_NOT_AUTHORIZED)
    
    ;; Validate funding goal
    (asserts! (>= funding-goal MIN_PRESERVATION_FUNDING) ERR_INVALID_AMOUNT)
    
    ;; Validate duration
    (asserts! (and (> duration-blocks u0) (<= duration-blocks u52560)) ERR_INVALID_DURATION) ;; Max 1 year
    
    ;; Create preservation project
    (map-set preservation-projects
      { project-id: project-id }
      {
        token-id: token-id,
        creator: tx-sender,
        title: title,
        description: description,
        funding-goal: funding-goal,
        current-funding: u0,
        deadline: (+ stacks-block-height duration-blocks),
        status: "active",
        created-at: stacks-block-height,
        contributors-count: u0,
        completion-percentage: u0
      }
    )
    
    ;; Update counters
    (var-set next-project-id (+ project-id u1))
    (var-set total-preservation-projects (+ (var-get total-preservation-projects) u1))
    
    (ok project-id)
  )
)

(define-public (fund-preservation (project-id uint) (amount uint) (motivation (string-utf8 200)))
  (let (
    (project (unwrap! (map-get? preservation-projects { project-id: project-id }) ERR_NOT_FOUND))
    (contribution-key { project-id: project-id, contributor: tx-sender })
  )
    ;; Validate project is active
    (asserts! (is-eq (get status project) "active") ERR_PROJECT_NOT_ACTIVE)
    (asserts! (<= stacks-block-height (get deadline project)) ERR_PROJECT_NOT_ACTIVE)
    
    ;; Check funding goal not exceeded
    (asserts! (< (get current-funding project) (get funding-goal project)) ERR_FUNDING_GOAL_REACHED)
    
    ;; Validate amount
    (asserts! (>= amount MIN_PRESERVATION_FUNDING) ERR_INVALID_AMOUNT)
    
    ;; Transfer STX to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Record contribution
    (map-set project-contributions
      contribution-key
      {
        amount: (+ amount (default-to u0 (get amount (map-get? project-contributions contribution-key)))),
        contribution-date: stacks-block-height,
        motivation: motivation
      }
    )
    
    ;; Update project funding
    (let (
      (new-funding (+ (get current-funding project) amount))
      (completion-pct (/ (* new-funding u100) (get funding-goal project)))
      (is-new-contributor (is-none (map-get? project-contributions contribution-key)))
    )
      (map-set preservation-projects
        { project-id: project-id }
        (merge project {
          current-funding: new-funding,
          contributors-count: (if is-new-contributor 
                               (+ (get contributors-count project) u1)
                               (get contributors-count project)),
          completion-percentage: (if (<= completion-pct u100) completion-pct u100),
          status: (if (>= new-funding (get funding-goal project)) "completed" "active")
        })
      )
    )
    
    ;; Update vault deposit funding
    (let (
      (deposit-info (unwrap! (map-get? vault-deposits { token-id: (get token-id project) }) ERR_NOT_FOUND))
    )
      (map-set vault-deposits
        { token-id: (get token-id project) }
        (merge deposit-info {
          funding-received: (+ (get funding-received deposit-info) amount)
        })
      )
    )
    
    ;; Update global balance
    (var-set total-vault-balance (+ (var-get total-vault-balance) amount))
    
    (ok true)
  )
)

;; Access Request Management
(define-public (request-access 
    (token-id uint)
    (access-type (string-ascii 20))
    (purpose (string-utf8 200))
    (duration-blocks uint)
  )
  (let (
    (request-id (var-get next-access-request-id))
    (deposit-info (unwrap! (map-get? vault-deposits { token-id: token-id }) ERR_NOT_DEPOSITED))
    (access-fee (calculate-access-fee access-type duration-blocks))
  )
    ;; Validate access type
    (asserts! (or
      (is-eq access-type ACCESS_EDUCATIONAL)
      (is-eq access-type ACCESS_RESEARCH)
      (is-eq access-type ACCESS_INSTITUTIONAL)
    ) ERR_NOT_AUTHORIZED)
    
    ;; Validate duration
    (asserts! (and (> duration-blocks u0) (<= duration-blocks u10080)) ERR_INVALID_DURATION) ;; Max 10k blocks
    
    ;; Pay access fee
    (try! (stx-transfer? access-fee tx-sender (as-contract tx-sender)))
    
    ;; Create access request
    (map-set access-requests
      { request-id: request-id }
      {
        requester: tx-sender,
        token-id: token-id,
        access-type: access-type,
        purpose: purpose,
        duration-blocks: duration-blocks,
        fee-paid: access-fee,
        status: "pending",
        requested-at: stacks-block-height,
        approved-at: none,
        approved-by: none
      }
    )
    
    ;; Update counters
    (var-set next-access-request-id (+ request-id u1))
    (var-set total-access-requests (+ (var-get total-access-requests) u1))
    
    (ok request-id)
  )
)

(define-public (approve-access-request (request-id uint))
  (let (
    (request (unwrap! (map-get? access-requests { request-id: request-id }) ERR_NOT_FOUND))
    (deposit-info (unwrap! (map-get? vault-deposits { token-id: (get token-id request) }) ERR_NOT_FOUND))
  )
    ;; Only depositor or contract owner can approve
    (asserts! (or 
      (is-eq tx-sender (get depositor deposit-info))
      (is-eq tx-sender CONTRACT_OWNER)
    ) ERR_NOT_AUTHORIZED)
    
    ;; Update request status
    (map-set access-requests
      { request-id: request-id }
      (merge request {
        status: "approved",
        approved-at: (some stacks-block-height),
        approved-by: (some tx-sender)
      })
    )
    
    ;; Grant access permissions
    (map-set heritage-access-permissions
      { token-id: (get token-id request), user: (get requester request) }
      {
        access-level: (get access-type request),
        granted-at: stacks-block-height,
        expires-at: (+ stacks-block-height (get duration-blocks request)),
        usage-count: u0,
        last-accessed: u0
      }
    )
    
    (ok true)
  )
)

;; Utility Functions
(define-private (calculate-access-fee (access-type (string-ascii 20)) (duration-blocks uint))
  (let (
    (base-fee (if (is-eq access-type ACCESS_EDUCATIONAL)
                u10000   ;; 0.01 STX for educational
                (if (is-eq access-type ACCESS_RESEARCH)
                  u25000 ;; 0.025 STX for research
                  u50000 ;; 0.05 STX for institutional
                )
              ))
    (duration-multiplier (/ duration-blocks u144)) ;; Per day approximation
    (final-multiplier (if (> duration-multiplier u1) duration-multiplier u1))
    (calculated-fee (* base-fee final-multiplier))
  )
    (if (> calculated-fee MIN_ACCESS_FEE) calculated-fee MIN_ACCESS_FEE)
  )
)

(define-public (update-cultural-impact 
    (token-id uint)
    (educational-impact uint)
    (research-value uint)
    (cultural-engagement uint)
  )
  (let (
    (deposit-info (unwrap! (map-get? vault-deposits { token-id: token-id }) ERR_NOT_DEPOSITED))
    (current-metrics (unwrap! (map-get? cultural-impact-metrics { token-id: token-id }) ERR_NOT_FOUND))
  )
    ;; Only depositor can update metrics
    (asserts! (is-eq tx-sender (get depositor deposit-info)) ERR_NOT_AUTHORIZED)
    
    ;; Validate metrics (1-100 scale)
    (asserts! (and (<= educational-impact u100) (<= research-value u100) (<= cultural-engagement u100)) ERR_INVALID_AMOUNT)
    
    (map-set cultural-impact-metrics
      { token-id: token-id }
      (merge current-metrics {
        educational-impact: educational-impact,
        research-value: research-value,
        cultural-engagement: cultural-engagement
      })
    )
    
    (ok true)
  )
)

;; Read-only Functions
(define-read-only (get-vault-deposit-info (token-id uint))
  (map-get? vault-deposits { token-id: token-id })
)

(define-read-only (get-preservation-project-info (project-id uint))
  (map-get? preservation-projects { project-id: project-id })
)

(define-read-only (get-access-request-info (request-id uint))
  (map-get? access-requests { request-id: request-id })
)

(define-read-only (get-cultural-impact-metrics (token-id uint))
  (map-get? cultural-impact-metrics { token-id: token-id })
)

(define-read-only (get-heritage-access-permissions (token-id uint) (user principal))
  (map-get? heritage-access-permissions { token-id: token-id, user: user })
)

(define-read-only (calculate-heritage-value (token-id uint))
  (match (map-get? cultural-impact-metrics { token-id: token-id })
    metrics (let (
      (total-impact (+ (+ (get educational-impact metrics) (get research-value metrics)) 
                      (+ (get cultural-engagement metrics) (get preservation-urgency metrics))))
    )
      (/ total-impact u4) ;; Average of all metrics
    )
    u0
  )
)

(define-read-only (get-total-vault-balance)
  (var-get total-vault-balance)
)

(define-read-only (get-total-preservation-projects)
  (var-get total-preservation-projects)
)

(define-read-only (get-total-access-requests)
  (var-get total-access-requests)
)

(define-read-only (is-heritage-accessible (token-id uint) (user principal))
  (match (map-get? heritage-access-permissions { token-id: token-id, user: user })
    permissions (< stacks-block-height (get expires-at permissions))
    false
  )
)

(define-read-only (get-preservation-funding-summary (project-id uint))
  (match (map-get? preservation-projects { project-id: project-id })
    project (some {
      current-funding: (get current-funding project),
      funding-goal: (get funding-goal project),
      completion-percentage: (get completion-percentage project),
      contributors-count: (get contributors-count project),
      days-remaining: (if (> (get deadline project) stacks-block-height)
                       (/ (- (get deadline project) stacks-block-height) u144)
                       u0),
      status: (get status project)
    })
    none
  )
)

;; title: cultural-vault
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

