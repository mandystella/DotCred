;;;; DotCred - Decentralized Credential & Reputation System on Stacks
;; Credentials are issued to principals (BNS .btc names resolve to principals)
;; Credentials are soulbound: non-transferable once issued
;; Only the issuer can revoke a credential they issued

;; ============================================================
;; CONSTANTS
;; ============================================================

(define-constant CONTRACT-OWNER tx-sender)

(define-constant ERR-NOT-AUTHORIZED        (err u100))
(define-constant ERR-CREDENTIAL-NOT-FOUND  (err u101))
(define-constant ERR-ALREADY-EXISTS        (err u102))
(define-constant ERR-ALREADY-REVOKED       (err u103))
(define-constant ERR-INVALID-INPUT         (err u104))
(define-constant ERR-ISSUER-NOT-REGISTERED (err u105))
(define-constant ERR-SELF-ISSUE            (err u106))

;; ============================================================
;; DATA MAPS & VARS
;; ============================================================

(define-data-var credential-nonce uint u0)

(define-map issuers
  principal
  { name: (string-utf8 100), registered-at: uint, active: bool }
)

(define-map credentials
  uint
  {
    issuer:          principal,
    recipient:       principal,
    credential-type: (string-utf8 50),
    title:           (string-utf8 100),
    metadata-uri:    (string-utf8 256),
    issued-at:       uint,
    revoked:         bool,
    revoked-at:      (optional uint)
  }
)

(define-map recipient-credentials
  principal
  (list 50 uint)
)

(define-map issuer-credentials
  principal
  (list 200 uint)
)

(define-map endorsements
  { credential-id: uint, endorser: principal }
  uint
)

(define-map endorsement-count
  uint
  uint
)

;; ============================================================
;; PRIVATE HELPERS
;; ============================================================

(define-private (get-next-id)
  (let ((current (var-get credential-nonce)))
    (var-set credential-nonce (+ current u1))
    current
  )
)

(define-private (append-to-recipient-list (recipient principal) (cred-id uint))
  (let (
    (existing (default-to (list) (map-get? recipient-credentials recipient)))
  )
    (map-set recipient-credentials recipient
      (unwrap-panic (as-max-len? (append existing cred-id) u50))
    )
  )
)

(define-private (append-to-issuer-list (issuer principal) (cred-id uint))
  (let (
    (existing (default-to (list) (map-get? issuer-credentials issuer)))
  )
    (map-set issuer-credentials issuer
      (unwrap-panic (as-max-len? (append existing cred-id) u200))
    )
  )
)

;; ============================================================
;; ISSUER MANAGEMENT
;; ============================================================

(define-public (register-issuer (name (string-utf8 100)))
  (begin
    (asserts! (> (len name) u0) ERR-INVALID-INPUT)
    (asserts! (is-none (map-get? issuers tx-sender)) ERR-ALREADY-EXISTS)
    (map-set issuers tx-sender
      { name: name, registered-at: block-height, active: true }
    )
    (ok true)
  )
)

(define-public (deactivate-issuer)
  (let ((issuer-data (unwrap! (map-get? issuers tx-sender) ERR-ISSUER-NOT-REGISTERED)))
    (map-set issuers tx-sender
      (merge issuer-data { active: false })
    )
    (ok true)
  )
)

(define-public (remove-issuer (issuer principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (is-some (map-get? issuers issuer)) ERR-ISSUER-NOT-REGISTERED)
    (map-delete issuers issuer)
    (ok true)
  )
)

;; ============================================================
;; CREDENTIAL ISSUANCE
;; ============================================================

(define-public (issue-credential
    (recipient       principal)
    (credential-type (string-utf8 50))
    (title           (string-utf8 100))
    (metadata-uri    (string-utf8 256))
  )
  (let (
    (issuer-data (unwrap! (map-get? issuers tx-sender) ERR-ISSUER-NOT-REGISTERED))
    (cred-id     (get-next-id))
  )
    (asserts! (get active issuer-data)          ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq tx-sender recipient)) ERR-SELF-ISSUE)
    (asserts! (> (len title) u0)                ERR-INVALID-INPUT)
    (asserts! (> (len metadata-uri) u0)         ERR-INVALID-INPUT)
    (asserts! (> (len credential-type) u0)      ERR-INVALID-INPUT)

    (map-set credentials cred-id
      {
        issuer:          tx-sender,
        recipient:       recipient,
        credential-type: credential-type,
        title:           title,
        metadata-uri:    metadata-uri,
        issued-at:       block-height,
        revoked:         false,
        revoked-at:      none
      }
    )

    (append-to-recipient-list recipient cred-id)
    (append-to-issuer-list tx-sender cred-id)
    (map-set endorsement-count cred-id u0)

    (print {
      event:      "credential-issued",
      id:         cred-id,
      issuer:     tx-sender,
      recipient:  recipient,
      type:       credential-type,
      title:      title,
      block:      block-height
    })
    (ok cred-id)
  )
)

;; ============================================================
;; CREDENTIAL REVOCATION
;; ============================================================

(define-public (revoke-credential (cred-id uint))
  (let ((cred (unwrap! (map-get? credentials cred-id) ERR-CREDENTIAL-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get issuer cred)) ERR-NOT-AUTHORIZED)
    (asserts! (not (get revoked cred))            ERR-ALREADY-REVOKED)
    (map-set credentials cred-id
      (merge cred { revoked: true, revoked-at: (some block-height) })
    )
    (print {
      event:    "credential-revoked",
      id:       cred-id,
      issuer:   tx-sender,
      block:    block-height
    })
    (ok true)
  )
)

;; ============================================================
;; ENDORSEMENTS
;; ============================================================

(define-public (endorse-credential (cred-id uint))
  (let (
    (cred  (unwrap! (map-get? credentials cred-id) ERR-CREDENTIAL-NOT-FOUND))
    (count (default-to u0 (map-get? endorsement-count cred-id)))
  )
    (asserts! (not (get revoked cred))                       ERR-ALREADY-REVOKED)
    (asserts! (not (is-eq tx-sender (get issuer cred)))      ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq tx-sender (get recipient cred)))   ERR-NOT-AUTHORIZED)
    (asserts! (is-none (map-get? endorsements { credential-id: cred-id, endorser: tx-sender }))
              ERR-ALREADY-EXISTS)

    (map-set endorsements { credential-id: cred-id, endorser: tx-sender } block-height)
    (map-set endorsement-count cred-id (+ count u1))

    (print {
      event:    "credential-endorsed",
      id:       cred-id,
      endorser: tx-sender,
      block:    block-height
    })
    (ok true)
  )
)

;; ============================================================
;; READ-ONLY QUERIES
;; ============================================================

(define-read-only (get-credential (cred-id uint))
  (map-get? credentials cred-id)
)

(define-read-only (get-recipient-credentials (recipient principal))
  (default-to (list) (map-get? recipient-credentials recipient))
)

(define-read-only (get-issuer-credentials (issuer principal))
  (default-to (list) (map-get? issuer-credentials issuer))
)

(define-read-only (get-issuer (issuer principal))
  (map-get? issuers issuer)
)

(define-read-only (verify-credential (cred-id uint))
  (match (map-get? credentials cred-id)
    cred (ok {
      valid:     (not (get revoked cred)),
      issuer:    (get issuer cred),
      recipient: (get recipient cred),
      type:      (get credential-type cred),
      title:     (get title cred),
      issued-at: (get issued-at cred)
    })
    ERR-CREDENTIAL-NOT-FOUND
  )
)

(define-read-only (get-endorsement-count (cred-id uint))
  (default-to u0 (map-get? endorsement-count cred-id))
)

(define-read-only (has-endorsed (cred-id uint) (endorser principal))
  (is-some (map-get? endorsements { credential-id: cred-id, endorser: endorser }))
)

(define-read-only (get-total-credentials)
  (var-get credential-nonce)
)