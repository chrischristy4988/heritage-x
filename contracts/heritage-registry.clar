;; HeritageX Heritage Registry Contract
;; Manages cultural heritage NFTs, institutions, and collections

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_PARAMS (err u103))
(define-constant ERR_INSTITUTION_NOT_VERIFIED (err u104))
(define-constant ERR_TOKEN_NOT_FOUND (err u105))
(define-constant ERR_COLLECTION_NOT_FOUND (err u106))
(define-constant ERR_INVALID_HERITAGE_TYPE (err u107))
(define-constant ERR_TRANSFER_RESTRICTED (err u108))

;; Heritage type constants
(define-constant HERITAGE_ARTIFACT "artifact")
(define-constant HERITAGE_ARTWORK "artwork")
(define-constant HERITAGE_DOCUMENT "document")
(define-constant HERITAGE_ARCHITECTURE "architecture")
(define-constant HERITAGE_TRADITION "tradition")
(define-constant HERITAGE_NATURAL "natural")

;; Institution type constants
(define-constant INSTITUTION_MUSEUM "museum")
(define-constant INSTITUTION_LIBRARY "library")
(define-constant INSTITUTION_ARCHIVE "archive")
(define-constant INSTITUTION_UNIVERSITY "university")
(define-constant INSTITUTION_GOVERNMENT "government")
(define-constant INSTITUTION_COMMUNITY "community")

;; Data Variables
(define-data-var next-token-id uint u1)
(define-data-var next-institution-id uint u1)
(define-data-var next-collection-id uint u1)
(define-data-var total-heritage-tokens uint u0)
(define-data-var total-verified-institutions uint u0)
(define-data-var total-collections uint u0)

;; NFT Definition
(define-non-fungible-token heritage-nft uint)

;; Data Maps
(define-map heritage-tokens
  { token-id: uint }
  {
    owner: principal,
    creator-institution: principal,
    heritage-type: (string-ascii 50),
    title: (string-utf8 100),
    description: (string-utf8 500),
    cultural-origin: (string-utf8 100),
    historical-period: (string-utf8 100),
    creation-date: uint,
    preservation-status: (string-ascii 30),
    metadata-uri: (string-utf8 200),
    authenticity-verified: bool,
    cultural-significance: uint,
    collection-id: (optional uint),
    mint-timestamp: uint,
    last-updated: uint
  }
)

(define-map cultural-institutions
  { institution-id: uint }
  {
    address: principal,
    name: (string-utf8 100),
    institution-type: (string-ascii 50),
    location: (string-utf8 100),
    verified: bool,
    registration-date: uint,
    heritage-tokens-minted: uint,
    reputation-score: uint,
    contact-info: (string-utf8 200)
  }
)

(define-map heritage-collections
  { collection-id: uint }
  {
    creator: principal,
    institution-id: uint,
    name: (string-utf8 100),
    description: (string-utf8 300),
    cultural-theme: (string-utf8 100),
    created-at: uint,
    token-count: uint,
    public-visibility: bool,
    featured: bool
  }
)

(define-map institution-by-address
  { address: principal }
  { institution-id: uint }
)

(define-map token-provenance
  { token-id: uint, transfer-id: uint }
  {
    from-owner: principal,
    to-owner: principal,
    transfer-date: uint,
    transfer-reason: (string-utf8 200),
    verified-by: (optional principal)
  }
)

;; Authorization Functions
(define-public (register-institution 
    (name (string-utf8 100))
    (institution-type (string-ascii 50))
    (location (string-utf8 100))
    (contact-info (string-utf8 200))
  )
  (let (
    (institution-id (var-get next-institution-id))
  )
    ;; Validate institution type
    (asserts! (or
      (is-eq institution-type INSTITUTION_MUSEUM)
      (is-eq institution-type INSTITUTION_LIBRARY)
      (is-eq institution-type INSTITUTION_ARCHIVE)
      (is-eq institution-type INSTITUTION_UNIVERSITY)
      (is-eq institution-type INSTITUTION_GOVERNMENT)
      (is-eq institution-type INSTITUTION_COMMUNITY)
    ) ERR_INVALID_PARAMS)
    
    ;; Check if institution already exists
    (asserts! (is-none (map-get? institution-by-address { address: tx-sender })) ERR_ALREADY_EXISTS)
    
    ;; Create institution record
    (map-set cultural-institutions
      { institution-id: institution-id }
      {
        address: tx-sender,
        name: name,
        institution-type: institution-type,
        location: location,
        verified: false,
        registration-date: stacks-block-height,
        heritage-tokens-minted: u0,
        reputation-score: u50,
        contact-info: contact-info
      }
    )
    
    ;; Map address to institution ID
    (map-set institution-by-address
      { address: tx-sender }
      { institution-id: institution-id }
    )
    
    ;; Update counters
    (var-set next-institution-id (+ institution-id u1))
    
    (ok institution-id)
  )
)

(define-public (verify-institution (institution-id uint))
  (let (
    (institution (unwrap! (map-get? cultural-institutions { institution-id: institution-id }) ERR_NOT_FOUND))
  )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    
    (map-set cultural-institutions
      { institution-id: institution-id }
      (merge institution { verified: true, reputation-score: u75 })
    )
    
    (var-set total-verified-institutions (+ (var-get total-verified-institutions) u1))
    (ok true)
  )
)

;; Collection Management
(define-public (create-collection 
    (name (string-utf8 100))
    (description (string-utf8 300))
    (cultural-theme (string-utf8 100))
    (public-visibility bool)
  )
  (let (
    (collection-id (var-get next-collection-id))
    (institution-info (unwrap! (map-get? institution-by-address { address: tx-sender }) ERR_NOT_AUTHORIZED))
    (institution (unwrap! (map-get? cultural-institutions { institution-id: (get institution-id institution-info) }) ERR_NOT_FOUND))
  )
    ;; Only verified institutions can create collections
    (asserts! (get verified institution) ERR_INSTITUTION_NOT_VERIFIED)
    
    (map-set heritage-collections
      { collection-id: collection-id }
      {
        creator: tx-sender,
        institution-id: (get institution-id institution-info),
        name: name,
        description: description,
        cultural-theme: cultural-theme,
        created-at: stacks-block-height,
        token-count: u0,
        public-visibility: public-visibility,
        featured: false
      }
    )
    
    (var-set next-collection-id (+ collection-id u1))
    (var-set total-collections (+ (var-get total-collections) u1))
    
    (ok collection-id)
  )
)

;; Heritage NFT Functions
(define-public (mint-heritage-nft
    (heritage-type (string-ascii 50))
    (title (string-utf8 100))
    (description (string-utf8 500))
    (cultural-origin (string-utf8 100))
    (historical-period (string-utf8 100))
    (metadata-uri (string-utf8 200))
    (cultural-significance uint)
    (collection-id (optional uint))
  )
  (let (
    (token-id (var-get next-token-id))
    (institution-info (unwrap! (map-get? institution-by-address { address: tx-sender }) ERR_NOT_AUTHORIZED))
    (institution (unwrap! (map-get? cultural-institutions { institution-id: (get institution-id institution-info) }) ERR_NOT_FOUND))
  )
    ;; Validate heritage type
    (asserts! (or
      (is-eq heritage-type HERITAGE_ARTIFACT)
      (is-eq heritage-type HERITAGE_ARTWORK)
      (is-eq heritage-type HERITAGE_DOCUMENT)
      (is-eq heritage-type HERITAGE_ARCHITECTURE)
      (is-eq heritage-type HERITAGE_TRADITION)
      (is-eq heritage-type HERITAGE_NATURAL)
    ) ERR_INVALID_HERITAGE_TYPE)
    
    ;; Only verified institutions can mint authenticated NFTs
    (asserts! (get verified institution) ERR_INSTITUTION_NOT_VERIFIED)
    
    ;; Validate cultural significance (1-100 scale)
    (asserts! (and (> cultural-significance u0) (<= cultural-significance u100)) ERR_INVALID_PARAMS)
    
    ;; Validate collection exists if provided
    (match collection-id
      coll-id (asserts! (is-some (map-get? heritage-collections { collection-id: coll-id })) ERR_COLLECTION_NOT_FOUND)
      true
    )
    
    ;; Mint NFT to institution
    (try! (nft-mint? heritage-nft token-id tx-sender))
    
    ;; Store heritage token metadata
    (map-set heritage-tokens
      { token-id: token-id }
      {
        owner: tx-sender,
        creator-institution: tx-sender,
        heritage-type: heritage-type,
        title: title,
        description: description,
        cultural-origin: cultural-origin,
        historical-period: historical-period,
        creation-date: stacks-block-height,
        preservation-status: "excellent",
        metadata-uri: metadata-uri,
        authenticity-verified: true,
        cultural-significance: cultural-significance,
        collection-id: collection-id,
        mint-timestamp: stacks-block-height,
        last-updated: stacks-block-height
      }
    )
    
    ;; Update institution stats
    (let (
      (new-reputation (+ (get reputation-score institution) u1))
    )
      (map-set cultural-institutions
        { institution-id: (get institution-id institution-info) }
        (merge institution {
          heritage-tokens-minted: (+ (get heritage-tokens-minted institution) u1),
          reputation-score: (if (<= new-reputation u100) new-reputation u100)
        })
      )
    )
    
    ;; Update collection if specified
    (match collection-id
      coll-id (let (
        (collection (unwrap! (map-get? heritage-collections { collection-id: coll-id }) ERR_COLLECTION_NOT_FOUND))
      )
        (map-set heritage-collections
          { collection-id: coll-id }
          (merge collection { token-count: (+ (get token-count collection) u1) })
        )
      )
      true
    )
    
    ;; Update global counters
    (var-set next-token-id (+ token-id u1))
    (var-set total-heritage-tokens (+ (var-get total-heritage-tokens) u1))
    
    (ok token-id)
  )
)

(define-public (transfer-heritage (token-id uint) (recipient principal) (reason (string-utf8 200)))
  (let (
    (token-info (unwrap! (map-get? heritage-tokens { token-id: token-id }) ERR_TOKEN_NOT_FOUND))
    (current-owner (unwrap! (nft-get-owner? heritage-nft token-id) ERR_TOKEN_NOT_FOUND))
  )
    ;; Only current owner can transfer
    (asserts! (is-eq tx-sender current-owner) ERR_NOT_AUTHORIZED)
    
    ;; Transfer NFT
    (try! (nft-transfer? heritage-nft token-id current-owner recipient))
    
    ;; Update token owner
    (map-set heritage-tokens
      { token-id: token-id }
      (merge token-info {
        owner: recipient,
        last-updated: stacks-block-height
      })
    )
    
    ;; Record provenance (simplified - would need counter for transfer-id)
    (map-set token-provenance
      { token-id: token-id, transfer-id: u1 }
      {
        from-owner: current-owner,
        to-owner: recipient,
        transfer-date: stacks-block-height,
        transfer-reason: reason,
        verified-by: none
      }
    )
    
    (ok true)
  )
)

(define-public (update-preservation-status (token-id uint) (new-status (string-ascii 30)))
  (let (
    (token-info (unwrap! (map-get? heritage-tokens { token-id: token-id }) ERR_TOKEN_NOT_FOUND))
  )
    ;; Only creator institution or owner can update
    (asserts! (or 
      (is-eq tx-sender (get creator-institution token-info))
      (is-eq tx-sender (get owner token-info))
    ) ERR_NOT_AUTHORIZED)
    
    (map-set heritage-tokens
      { token-id: token-id }
      (merge token-info {
        preservation-status: new-status,
        last-updated: stacks-block-height
      })
    )
    
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-heritage-info (token-id uint))
  (map-get? heritage-tokens { token-id: token-id })
)

(define-read-only (get-institution-info (institution-id uint))
  (map-get? cultural-institutions { institution-id: institution-id })
)

(define-read-only (get-collection-info (collection-id uint))
  (map-get? heritage-collections { collection-id: collection-id })
)

(define-read-only (get-institution-by-address (address principal))
  (match (map-get? institution-by-address { address: address })
    inst-info (map-get? cultural-institutions { institution-id: (get institution-id inst-info) })
    none
  )
)

(define-read-only (get-heritage-owner (token-id uint))
  (nft-get-owner? heritage-nft token-id)
)

(define-read-only (get-total-heritage-tokens)
  (var-get total-heritage-tokens)
)

(define-read-only (get-total-verified-institutions)
  (var-get total-verified-institutions)
)

(define-read-only (get-total-collections)
  (var-get total-collections)
)

(define-read-only (is-valid-heritage-type (heritage-type (string-ascii 50)))
  (or
    (is-eq heritage-type HERITAGE_ARTIFACT)
    (is-eq heritage-type HERITAGE_ARTWORK)
    (is-eq heritage-type HERITAGE_DOCUMENT)
    (is-eq heritage-type HERITAGE_ARCHITECTURE)
    (is-eq heritage-type HERITAGE_TRADITION)
    (is-eq heritage-type HERITAGE_NATURAL)
  )
)

(define-read-only (get-next-token-id)
  (var-get next-token-id)
)

(define-read-only (get-heritage-by-collection (collection-id uint))
  ;; This would return heritage tokens in a collection
  ;; Implementation would require additional data structures for efficiency
  (ok collection-id)
)

;; SIP-009 NFT Standard Functions
(define-read-only (get-last-token-id)
  (ok (- (var-get next-token-id) u1))
)

(define-read-only (get-token-uri (token-id uint))
  (match (map-get? heritage-tokens { token-id: token-id })
    token-info (ok (some (get metadata-uri token-info)))
    (ok none)
  )
)

(define-read-only (get-owner (token-id uint))
  (ok (nft-get-owner? heritage-nft token-id))
)

;; title: heritage-registry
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

