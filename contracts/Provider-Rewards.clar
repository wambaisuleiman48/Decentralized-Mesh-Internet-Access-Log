(define-constant err-unauthorized (err u400))
(define-constant err-insufficient-funds (err u401))
(define-constant err-already-claimed (err u402))
(define-constant err-reward-period-active (err u403))
(define-constant err-no-eligible-providers (err u404))

(define-data-var reward-pool uint u0)
(define-data-var current-period uint u0)
(define-data-var period-duration uint u2016)
(define-data-var min-quality-threshold uint u75)
(define-data-var total-rewards-distributed uint u0)

(define-map reward-periods
  { period-id: uint }
  {
    total-pool: uint,
    start-height: uint,
    end-height: uint,
    finalized: bool,
    top-providers: (list 10 principal)
  }
)

(define-map provider-rankings
  { period-id: uint, provider: principal }
  {
    quality-score: uint,
    total-sessions: uint,
    reward-amount: uint,
    claimed: bool,
    rank-position: uint
  }
)

(define-map provider-lifetime-rewards
  { provider: principal }
  { total-earned: uint, periods-participated: uint, best-rank: uint }
)

(define-public (contribute-to-reward-pool (amount uint))
  (begin
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set reward-pool (+ (var-get reward-pool) amount))
    (ok (var-get reward-pool))
  )
)

(define-public (start-new-reward-period)
  (let ((current-pool (var-get reward-pool))
        (new-period-id (+ (var-get current-period) u1))
        (current-height stacks-block-height))
    (asserts! (> current-pool u0) err-insufficient-funds)
    (map-set reward-periods
      { period-id: new-period-id }
      {
        total-pool: current-pool,
        start-height: current-height,
        end-height: (+ current-height (var-get period-duration)),
        finalized: false,
        top-providers: (list)
      }
    )
    (var-set current-period new-period-id)
    (var-set reward-pool u0)
    (ok new-period-id)
  )
)

(define-public (register-provider-score (period-id uint) (quality-score uint) (sessions-served uint))
  (let ((period-data (unwrap! (map-get? reward-periods { period-id: period-id }) err-unauthorized))
        (reward-share (calculate-reward-share (get total-pool period-data) quality-score sessions-served)))
    (asserts! (>= quality-score (var-get min-quality-threshold)) err-unauthorized)
    (asserts! (not (get finalized period-data)) err-reward-period-active)
    (map-set provider-rankings
      { period-id: period-id, provider: tx-sender }
      {
        quality-score: quality-score,
        total-sessions: sessions-served,
        reward-amount: reward-share,
        claimed: false,
        rank-position: u0
      }
    )
    (ok reward-share)
  )
)

(define-public (claim-period-reward (period-id uint))
  (let ((ranking (unwrap! (map-get? provider-rankings { period-id: period-id, provider: tx-sender }) err-unauthorized))
        (reward-amount (get reward-amount ranking)))
    (asserts! (not (get claimed ranking)) err-already-claimed)
    (try! (as-contract (stx-transfer? reward-amount tx-sender tx-sender)))
    (map-set provider-rankings
      { period-id: period-id, provider: tx-sender }
      (merge ranking { claimed: true })
    )
    (update-lifetime-rewards tx-sender reward-amount (get rank-position ranking))
    (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) reward-amount))
    (ok reward-amount)
  )
)

(define-private (calculate-reward-share (total-pool uint) (quality-score uint) (sessions uint))
  (let ((quality-weight (/ (* total-pool quality-score) u10000))
        (session-weight (/ (* total-pool sessions) u10000)))
    (/ (+ quality-weight session-weight) u2)
  )
)

(define-private (update-lifetime-rewards (provider principal) (reward-amount uint) (rank uint))
  (let ((lifetime (default-to 
                    { total-earned: u0, periods-participated: u0, best-rank: u999 } 
                    (map-get? provider-lifetime-rewards { provider: provider }))))
    (map-set provider-lifetime-rewards
      { provider: provider }
      {
        total-earned: (+ (get total-earned lifetime) reward-amount),
        periods-participated: (+ (get periods-participated lifetime) u1),
        best-rank: (if (< rank (get best-rank lifetime)) rank (get best-rank lifetime))
      }
    )
    true
  )
)

(define-read-only (get-reward-period (period-id uint))
  (map-get? reward-periods { period-id: period-id })
)

(define-read-only (get-provider-ranking (period-id uint) (provider principal))
  (map-get? provider-rankings { period-id: period-id, provider: provider })
)

(define-read-only (get-lifetime-rewards (provider principal))
  (map-get? provider-lifetime-rewards { provider: provider })
)

(define-read-only (get-reward-stats)
  {
    current-pool: (var-get reward-pool),
    current-period: (var-get current-period),
    total-distributed: (var-get total-rewards-distributed),
    min-threshold: (var-get min-quality-threshold)
  }
)