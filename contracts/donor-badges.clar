(define-data-var admin principal tx-sender)
(define-data-var authorized-issuer (optional principal) none)
(define-data-var threshold uint u1000000)
(define-map contributions { donor: principal } { total: uint })
(define-map badges { owner: principal } { minted: bool })

(define-read-only (get-admin)
    (var-get admin)
)

(define-read-only (get-issuer)
    (var-get authorized-issuer)
)

(define-read-only (get-threshold)
    (var-get threshold)
)

(define-read-only (get-contribution (donor principal))
    (default-to u0 (get total (map-get? contributions { donor: donor })))
)

(define-read-only (has-badge (owner principal))
    (default-to false (get minted (map-get? badges { owner: owner })))
)

(define-public (set-threshold (new uint))
    (begin
        (asserts! (is-eq tx-sender (var-get admin)) (err u100))
        (var-set threshold new)
        (ok new)
    )
)

(define-public (set-issuer (issuer principal))
    (begin
        (asserts! (is-eq tx-sender (var-get admin)) (err u100))
        (var-set authorized-issuer (some issuer))
        (ok true)
    )
)

(define-private (enforce-issuer)
    (match (var-get authorized-issuer)
        issuer (if (is-eq tx-sender issuer)
            (ok true)
            (err u101)
        )
        (ok true)
    )
)

(define-public (record-contribution (donor principal) (amount uint))
    (begin
        (try! (enforce-issuer))
        (let (
                (prev (default-to u0 (get total (map-get? contributions { donor: donor }))))
                (new (+ prev amount))
                (already (default-to false (get minted (map-get? badges { owner: donor }))))
            )
            (map-set contributions { donor: donor } { total: new })
            (if (and (>= new (var-get threshold)) (not already))
                (begin
                    (map-set badges { owner: donor } { minted: true })
                    (ok true)
                )
                (ok false)
            )
        )
    )
)