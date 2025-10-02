(define-constant err-unauthorized (err u300))
(define-constant err-insufficient-stake (err u301))
(define-constant err-invalid-claim (err u302))
(define-constant err-already-staked (err u303))
(define-constant err-no-stake-found (err u304))
(define-constant err-claim-expired (err u305))

(define-data-var min-stake-amount uint u5000000)
(define-data-var claim-window uint u144)
(define-data-var total-pool-value uint u0)
(define-data-var total-claims-paid uint u0)

(define-map provider-stakes
  { provider: principal, access-point-id: uint }
  {
    stake-amount: uint,
    guaranteed-uptime: uint,
    guaranteed-latency: uint,
    stake-height: uint,
    active: bool
  }
)

(define-map insurance-claims
  { claim-id: uint }
  {
    claimant: principal,
    access-point-id: uint,
    provider: principal,
    claimed-downtime: uint,
    claimed-latency: uint,
    compensation-amount: uint,
    filed-at: uint,
    status: (string-ascii 10)
  }
)

(define-map claim-counter
  { counter: (string-ascii 7) }
  { value: uint }
)

(define-public (stake-for-reliability 
  (access-point-id uint) 
  (stake-amount uint) 
  (guaranteed-uptime uint) 
  (guaranteed-latency uint))
  (let ((existing-stake (map-get? provider-stakes { provider: tx-sender, access-point-id: access-point-id })))
    (asserts! (>= stake-amount (var-get min-stake-amount)) err-insufficient-stake)
    (asserts! (is-none existing-stake) err-already-staked)
    (asserts! (<= guaranteed-uptime u100) err-invalid-claim)
    (asserts! (>= guaranteed-uptime u90) err-invalid-claim)
    (try! (stx-transfer? stake-amount tx-sender (as-contract tx-sender)))
    (map-set provider-stakes
      { provider: tx-sender, access-point-id: access-point-id }
      {
        stake-amount: stake-amount,
        guaranteed-uptime: guaranteed-uptime,
        guaranteed-latency: guaranteed-latency,
        stake-height: stacks-block-height,
        active: true
      }
    )
    (var-set total-pool-value (+ (var-get total-pool-value) stake-amount))
    (ok true)
  )
)

(define-public (file-compensation-claim 
  (access-point-id uint) 
  (provider principal) 
  (actual-uptime uint) 
  (actual-latency uint))
  (let ((stake-info (unwrap! (map-get? provider-stakes { provider: provider, access-point-id: access-point-id }) err-no-stake-found))
        (claim-id (get-next-claim-id))
        (guaranteed-uptime (get guaranteed-uptime stake-info))
        (guaranteed-latency (get guaranteed-latency stake-info))
        (stake-amount (get stake-amount stake-info)))
    (asserts! (get active stake-info) err-invalid-claim)
    (asserts! (< actual-uptime guaranteed-uptime) err-invalid-claim)
    (let ((uptime-breach (- guaranteed-uptime actual-uptime))
          (latency-breach (if (> actual-latency guaranteed-latency) (- actual-latency guaranteed-latency) u0))
          (compensation (calculate-compensation stake-amount uptime-breach latency-breach)))
      (map-set insurance-claims
        { claim-id: claim-id }
        {
          claimant: tx-sender,
          access-point-id: access-point-id,
          provider: provider,
          claimed-downtime: uptime-breach,
          claimed-latency: latency-breach,
          compensation-amount: compensation,
          filed-at: stacks-block-height,
          status: "pending"
        }
      )
      (try! (process-claim claim-id))
      (ok claim-id)
    )
  )
)

(define-private (calculate-compensation (stake-amount uint) (uptime-breach uint) (latency-breach uint))
  (let ((base-compensation (/ (* stake-amount uptime-breach) u100))
        (latency-penalty (/ (* stake-amount latency-breach) u1000)))
    (if (> (+ base-compensation latency-penalty) (/ stake-amount u2))
        (/ stake-amount u2)
        (+ base-compensation latency-penalty))
  )
)

(define-private (process-claim (claim-id uint))
  (let ((claim (unwrap! (map-get? insurance-claims { claim-id: claim-id }) err-invalid-claim)))
    (let ((compensation (get compensation-amount claim))
          (provider (get provider claim))
          (claimant (get claimant claim))
          (access-point-id (get access-point-id claim)))
      (try! (as-contract (stx-transfer? compensation tx-sender claimant)))
      (map-set insurance-claims
        { claim-id: claim-id }
        (merge claim { status: "paid" })
      )
      (let ((stake-info (unwrap! (map-get? provider-stakes { provider: provider, access-point-id: access-point-id }) err-no-stake-found))
            (remaining-stake (- (get stake-amount stake-info) compensation)))
        (if (< remaining-stake (/ (var-get min-stake-amount) u2))
            (map-set provider-stakes
              { provider: provider, access-point-id: access-point-id }
              (merge stake-info { active: false })
            )
            (map-set provider-stakes
              { provider: provider, access-point-id: access-point-id }
              (merge stake-info { stake-amount: remaining-stake })
            )
        )
      )
      (var-set total-claims-paid (+ (var-get total-claims-paid) compensation))
      (ok true)
    )
  )
)

(define-private (get-next-claim-id)
  (let ((current-id (default-to u0 (get value (map-get? claim-counter { counter: "claims" })))))
    (let ((new-id (+ current-id u1)))
      (map-set claim-counter { counter: "claims" } { value: new-id })
      new-id
    )
  )
)

(define-read-only (get-provider-stake (provider principal) (access-point-id uint))
  (map-get? provider-stakes { provider: provider, access-point-id: access-point-id })
)

(define-read-only (get-claim-details (claim-id uint))
  (map-get? insurance-claims { claim-id: claim-id })
)

(define-read-only (get-pool-stats)
  {
    total-pool-value: (var-get total-pool-value),
    total-claims-paid: (var-get total-claims-paid),
    min-stake-amount: (var-get min-stake-amount),
    claim-window-blocks: (var-get claim-window)
  }
)
