(define-constant err-unauthorized (err u500))
(define-constant err-not-found (err u501))
(define-constant err-invalid-params (err u502))

(define-data-var base-multiplier uint u100)
(define-data-var surge-threshold uint u80)
(define-data-var max-surge-multiplier uint u300)

(define-map access-point-pricing
  { access-point-id: uint }
  {
    base-rate: uint,
    current-multiplier: uint,
    peak-hours-start: uint,
    peak-hours-end: uint,
    peak-multiplier: uint,
    last-updated: uint
  }
)

(define-map demand-tracking
  { access-point-id: uint, hour-block: uint }
  {
    active-sessions: uint,
    total-capacity: uint,
    utilization-percentage: uint
  }
)

(define-public (register-pricing-strategy
  (access-point-id uint)
  (base-rate uint)
  (peak-start uint)
  (peak-end uint)
  (peak-multiplier uint))
  (begin
    (asserts! (and (< peak-start u24) (< peak-end u24)) err-invalid-params)
    (asserts! (<= peak-multiplier (var-get max-surge-multiplier)) err-invalid-params)
    (map-set access-point-pricing
      { access-point-id: access-point-id }
      {
        base-rate: base-rate,
        current-multiplier: (var-get base-multiplier),
        peak-hours-start: peak-start,
        peak-hours-end: peak-end,
        peak-multiplier: peak-multiplier,
        last-updated: stacks-block-height
      }
    )
    (ok true)
  )
)

(define-public (update-demand-metrics
  (access-point-id uint)
  (active-sessions uint)
  (total-capacity uint))
  (let ((hour-block (/ stacks-block-height u144))
        (utilization (/ (* active-sessions u100) total-capacity))
        (pricing (unwrap! (map-get? access-point-pricing { access-point-id: access-point-id }) err-not-found)))
    (map-set demand-tracking
      { access-point-id: access-point-id, hour-block: hour-block }
      {
        active-sessions: active-sessions,
        total-capacity: total-capacity,
        utilization-percentage: utilization
      }
    )
    (let ((new-multiplier (calculate-dynamic-multiplier utilization (get peak-multiplier pricing))))
      (map-set access-point-pricing
        { access-point-id: access-point-id }
        (merge pricing { 
          current-multiplier: new-multiplier,
          last-updated: stacks-block-height
        })
      )
      (ok new-multiplier)
    )
  )
)

(define-private (calculate-dynamic-multiplier (utilization uint) (peak-multiplier uint))
  (if (>= utilization (var-get surge-threshold))
      (let ((surge-factor (/ (* utilization peak-multiplier) u100)))
        (if (> surge-factor (var-get max-surge-multiplier))
            (var-get max-surge-multiplier)
            surge-factor))
      (var-get base-multiplier))
)

(define-read-only (get-current-price (access-point-id uint))
  (match (map-get? access-point-pricing { access-point-id: access-point-id })
    pricing (ok (/ (* (get base-rate pricing) (get current-multiplier pricing)) u100))
    err-not-found
  )
)

(define-read-only (get-pricing-strategy (access-point-id uint))
  (map-get? access-point-pricing { access-point-id: access-point-id })
)

(define-read-only (get-demand-stats (access-point-id uint) (hour-block uint))
  (map-get? demand-tracking { access-point-id: access-point-id, hour-block: hour-block })
)
