(define-constant err-unauthorized (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-metrics (err u202))
(define-constant err-too-frequent (err u203))

(define-data-var min-report-interval uint u10)
(define-data-var total-reports uint u0)

(define-map quality-reports
  { access-point-id: uint, reporter: principal, report-id: uint }
  {
    latency: uint,
    packet-loss: uint,
    uptime-percentage: uint,
    reported-at: uint,
    session-duration: uint
  }
)

(define-map access-point-qos
  { access-point-id: uint }
  {
    average-latency: uint,
    average-packet-loss: uint,
    average-uptime: uint,
    quality-score: uint,
    total-reports: uint,
    last-updated: uint
  }
)

(define-map user-report-history
  { user: principal, access-point-id: uint }
  { last-report-height: uint, total-reports: uint }
)

(define-public (submit-quality-report 
  (access-point-id uint) 
  (latency uint) 
  (packet-loss uint) 
  (uptime-percentage uint) 
  (session-duration uint))
  (let ((report-id (+ (var-get total-reports) u1))
        (current-height stacks-block-height)
        (user-history (map-get? user-report-history { user: tx-sender, access-point-id: access-point-id }))
        (last-report (default-to u0 (get last-report-height user-history))))
    (asserts! (> session-duration u5) err-invalid-metrics)
    (asserts! (<= latency u5000) err-invalid-metrics)
    (asserts! (<= packet-loss u100) err-invalid-metrics)
    (asserts! (<= uptime-percentage u100) err-invalid-metrics)
    (asserts! (>= (- current-height last-report) (var-get min-report-interval)) err-too-frequent)
    
    (map-set quality-reports
      { access-point-id: access-point-id, reporter: tx-sender, report-id: report-id }
      {
        latency: latency,
        packet-loss: packet-loss,
        uptime-percentage: uptime-percentage,
        reported-at: current-height,
        session-duration: session-duration
      }
    )
    
    (map-set user-report-history
      { user: tx-sender, access-point-id: access-point-id }
      { 
        last-report-height: current-height, 
        total-reports: (+ (default-to u0 (get total-reports user-history)) u1) 
      }
    )
    
    (unwrap! (update-access-point-qos access-point-id latency packet-loss uptime-percentage) err-invalid-metrics)
    (var-set total-reports report-id)
    (ok report-id)
  )
)

(define-private (update-access-point-qos (access-point-id uint) (new-latency uint) (new-packet-loss uint) (new-uptime uint))
  (let ((current-qos (map-get? access-point-qos { access-point-id: access-point-id }))
        (report-count (default-to u0 (get total-reports current-qos)))
        (avg-latency (default-to u0 (get average-latency current-qos)))
        (avg-packet-loss (default-to u0 (get average-packet-loss current-qos)))
        (avg-uptime (default-to u100 (get average-uptime current-qos))))
    (let ((new-count (+ report-count u1))
          (updated-latency (/ (+ (* avg-latency report-count) new-latency) new-count))
          (updated-packet-loss (/ (+ (* avg-packet-loss report-count) new-packet-loss) new-count))
          (updated-uptime (/ (+ (* avg-uptime report-count) new-uptime) new-count)))
      (let ((quality-score (calculate-quality-score updated-latency updated-packet-loss updated-uptime)))
        (map-set access-point-qos
          { access-point-id: access-point-id }
          {
            average-latency: updated-latency,
            average-packet-loss: updated-packet-loss,
            average-uptime: updated-uptime,
            quality-score: quality-score,
            total-reports: new-count,
            last-updated: stacks-block-height
          }
        )
        (ok true)
      )
    )
  )
)

(define-private (calculate-quality-score (latency uint) (packet-loss uint) (uptime uint))
  (let ((latency-score (if (<= latency u50) u100 (if (<= latency u200) u75 u25)))
        (packet-loss-score (if (<= packet-loss u1) u100 (if (<= packet-loss u5) u75 u25)))
        (uptime-score (if (>= uptime u95) u100 (if (>= uptime u85) u75 u25))))
    (/ (+ latency-score packet-loss-score uptime-score) u3)
  )
)

(define-read-only (get-access-point-qos (access-point-id uint))
  (map-get? access-point-qos { access-point-id: access-point-id })
)

(define-read-only (get-quality-report (access-point-id uint) (reporter principal) (report-id uint))
  (map-get? quality-reports { access-point-id: access-point-id, reporter: reporter, report-id: report-id })
)

(define-read-only (get-user-report-history (user principal) (access-point-id uint))
  (map-get? user-report-history { user: user, access-point-id: access-point-id })
)

(define-read-only (get-network-quality-stats)
  { total-reports: (var-get total-reports), min-report-interval: (var-get min-report-interval) }
)