;; title: journalism_fellowship_grant_registry
;; version: 1.0.0
;; summary: Smart contract for Journalism Fellowship Grant Registry

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u401)
(define-constant ERR-INVALID-AMOUNT u400)
(define-constant ERR-ALREADY-EXISTS u409)
(define-constant ERR-INSUFFICIENT-FUNDS u402)

(define-data-var contract-owner principal tx-sender)
(define-data-var total-grants uint u0)
(define-data-var total-distributed uint u0)

(define-map fellows
  { fellow-id: uint }
  { name: (string-ascii 100), email: (string-ascii 100), institution: (string-ascii 100), status: (string-ascii 20) }
)

(define-map grants
  { grant-id: uint }
  { fellow-id: uint, amount: uint, created-block: uint, expiration-block: uint, claimed: bool }
)

(define-map grant-applications
  { applicant: principal }
  { fellow-name: (string-ascii 100), research-topic: (string-ascii 200), amount-requested: uint, status: (string-ascii 20) }
)

(define-read-only (get-fellow (fellow-id uint))
  (map-get? fellows { fellow-id: fellow-id })
)

(define-read-only (get-grant (grant-id uint))
  (map-get? grants { grant-id: grant-id })
)

(define-read-only (get-application (applicant principal))
  (map-get? grant-applications { applicant: applicant })
)

(define-public (register-fellow (fellow-id uint) (name (string-ascii 100)) (email (string-ascii 100)) (institution (string-ascii 100)))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) (err ERR-UNAUTHORIZED))
    (asserts! (is-none (map-get? fellows { fellow-id: fellow-id })) (err ERR-ALREADY-EXISTS))
    (map-set fellows
      { fellow-id: fellow-id }
      { name: name, email: email, institution: institution, status: "active" }
    )
    (ok true)
  )
)

(define-public (submit-application (research-topic (string-ascii 200)) (amount-requested uint))
  (begin
    (asserts! (> amount-requested u0) (err ERR-INVALID-AMOUNT))
    (asserts! (is-none (map-get? grant-applications { applicant: tx-sender })) (err ERR-ALREADY-EXISTS))
    (map-set grant-applications
      { applicant: tx-sender }
      { fellow-name: "pending", research-topic: research-topic, amount-requested: amount-requested, status: "pending" }
    )
    (ok true)
  )
)

(define-public (approve-and-grant (grant-id uint) (fellow-id uint) (amount uint) (duration uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) (err ERR-UNAUTHORIZED))
    (asserts! (> amount u0) (err ERR-INVALID-AMOUNT))
    (asserts! (is-some (map-get? fellows { fellow-id: fellow-id })) (err ERR-NOT-FOUND))
    (map-set grants
      { grant-id: grant-id }
      { fellow-id: fellow-id, amount: amount, created-block: burn-block-height, expiration-block: (+ burn-block-height duration), claimed: false }
    )
    (var-set total-grants (+ (var-get total-grants) u1))
    (ok true)
  )
)

(define-public (claim-grant (grant-id uint))
  (let
    ((grant-data (map-get? grants { grant-id: grant-id })))
    (asserts! (is-some grant-data) (err ERR-NOT-FOUND))
    (let
      ((grant (unwrap-panic grant-data)))
      (asserts! (not (get claimed grant)) (err ERR-ALREADY-EXISTS))
      (asserts! (< burn-block-height (get expiration-block grant)) (err ERR-UNAUTHORIZED))
      (map-set grants
        { grant-id: grant-id }
        (merge grant { claimed: true })
      )
      (var-set total-distributed (+ (var-get total-distributed) (get amount grant)))
      (ok (get amount grant))
    )
  )
)

(define-public (update-application-status (applicant principal) (new-status (string-ascii 20)))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) (err ERR-UNAUTHORIZED))
    (asserts! (is-some (map-get? grant-applications { applicant: applicant })) (err ERR-NOT-FOUND))
    (let
      ((app (unwrap-panic (map-get? grant-applications { applicant: applicant }))))
      (map-set grant-applications
        { applicant: applicant }
        (merge app { status: new-status })
      )
      (ok true)
    )
  )
)
