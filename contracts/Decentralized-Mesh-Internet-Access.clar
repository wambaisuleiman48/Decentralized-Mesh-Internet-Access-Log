(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-insufficient-payment (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-unauthorized (err u105))

(define-data-var base-rate uint u1000000)
(define-data-var total-access-points uint u0)
(define-data-var total-sessions uint u0)
(define-data-var total-revenue uint u0) 

(define-map access-points
  { id: uint }
  {
    owner: principal,
    location: (string-ascii 50),
    bandwidth: uint,
    rate-per-mb: uint,
    status: (string-ascii 10),
    total-earnings: uint,
    created-at: uint
  }
)

(define-map usage-sessions
  { session-id: uint }
  {
    user: principal,
    access-point-id: uint,
    data-consumed: uint,
    cost: uint,
    started-at: uint,
    ended-at: uint,
    status: (string-ascii 10)
  }
)

(define-map contributor-stats
  { contributor: principal }
  {
    total-earnings: uint,
    sessions-served: uint,
    data-provided: uint,
    reputation-score: uint,
    joined-at: uint
  }
)

(define-map user-balances
  { user: principal }
  { balance: uint }
)

(define-public (register-access-point (location (string-ascii 50)) (bandwidth uint) (rate-per-mb uint))
  (let ((new-id (+ (var-get total-access-points) u1)))
    (map-set access-points
      { id: new-id }
      {
        owner: tx-sender,
        location: location,
        bandwidth: bandwidth,
        rate-per-mb: rate-per-mb,
        status: "active",
        total-earnings: u0,
        created-at: stacks-block-height
      }
    )
    (var-set total-access-points new-id)
    (map-set contributor-stats
      { contributor: tx-sender }
      {
        total-earnings: u0,
        sessions-served: u0,
        data-provided: u0,
        reputation-score: u100,
        joined-at: stacks-block-height
      }
    )
    (ok new-id)
  )
)

(define-public (start-session (access-point-id uint))
  (let ((access-point (unwrap! (map-get? access-points { id: access-point-id }) err-not-found))
        (new-session-id (+ (var-get total-sessions) u1)))
    (asserts! (is-eq (get status access-point) "active") err-unauthorized)
    (map-set usage-sessions
      { session-id: new-session-id }
      {
        user: tx-sender,
        access-point-id: access-point-id,
        data-consumed: u0,
        cost: u0,
        started-at: stacks-block-height,
        ended-at: u0,
        status: "active"
      }
    )
    (var-set total-sessions new-session-id)
    (ok new-session-id)
  )
)

(define-public (end-session (session-id uint) (data-consumed uint))
  (let ((session (unwrap! (map-get? usage-sessions { session-id: session-id }) err-not-found))
        (access-point (unwrap! (map-get? access-points { id: (get access-point-id session) }) err-not-found))
        (cost (* data-consumed (get rate-per-mb access-point)))
        (user-balance (default-to u0 (get balance (map-get? user-balances { user: tx-sender })))))
    (asserts! (is-eq (get user session) tx-sender) err-unauthorized)
    (asserts! (is-eq (get status session) "active") err-invalid-input)
    (asserts! (>= user-balance cost) err-insufficient-payment)
    (map-set usage-sessions
      { session-id: session-id }
      (merge session {
        data-consumed: data-consumed,
        cost: cost,
        ended-at: stacks-block-height,
        status: "completed"
      })
    )
    (map-set access-points
      { id: (get access-point-id session) }
      (merge access-point {
        total-earnings: (+ (get total-earnings access-point) cost)
      })
    )
    (map-set user-balances
      { user: tx-sender }
      { balance: (- user-balance cost) }
    )
    (let ((contributor (get owner access-point))
          (contrib-stats (default-to 
            { total-earnings: u0, sessions-served: u0, data-provided: u0, reputation-score: u100, joined-at: stacks-block-height }
            (map-get? contributor-stats { contributor: contributor }))))
      (map-set contributor-stats
        { contributor: contributor }
        {
          total-earnings: (+ (get total-earnings contrib-stats) cost),
          sessions-served: (+ (get sessions-served contrib-stats) u1),
          data-provided: (+ (get data-provided contrib-stats) data-consumed),
          reputation-score: (if (>= (+ (get reputation-score contrib-stats) u1) u1000) 
                              u1000 
                              (+ (get reputation-score contrib-stats) u1)),
          joined-at: (get joined-at contrib-stats)
        }
      )
    )
    (var-set total-revenue (+ (var-get total-revenue) cost))
    (ok cost)
  )
)

(define-public (deposit-funds (amount uint))
  (let ((current-balance (default-to u0 (get balance (map-get? user-balances { user: tx-sender })))))
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (map-set user-balances
      { user: tx-sender }
      { balance: (+ current-balance amount) }
    )
    (ok (+ current-balance amount))
  )
)

(define-public (withdraw-earnings)
  (let ((contributor-data (unwrap! (map-get? contributor-stats { contributor: tx-sender }) err-not-found))
        (earnings (get total-earnings contributor-data)))
    (asserts! (> earnings u0) err-insufficient-payment)
    (try! (as-contract (stx-transfer? earnings tx-sender tx-sender)))
    (map-set contributor-stats
      { contributor: tx-sender }
      (merge contributor-data { total-earnings: u0 })
    )
    (ok earnings)
  )
)

(define-public (update-access-point-status (access-point-id uint) (new-status (string-ascii 10)))
  (let ((access-point (unwrap! (map-get? access-points { id: access-point-id }) err-not-found)))
    (asserts! (is-eq (get owner access-point) tx-sender) err-unauthorized)
    (map-set access-points
      { id: access-point-id }
      (merge access-point { status: new-status })
    )
    (ok true)
  )
)

(define-read-only (get-access-point (id uint))
  (map-get? access-points { id: id })
)

(define-read-only (get-session (session-id uint))
  (map-get? usage-sessions { session-id: session-id })
)

(define-read-only (get-contributor-stats (contributor principal))
  (map-get? contributor-stats { contributor: contributor })
)

(define-read-only (get-user-balance (user principal))
  (default-to u0 (get balance (map-get? user-balances { user: user })))
)

(define-read-only (get-network-stats)
  {
    total-access-points: (var-get total-access-points),
    total-sessions: (var-get total-sessions),
    total-revenue: (var-get total-revenue),
    base-rate: (var-get base-rate)
  }
)
