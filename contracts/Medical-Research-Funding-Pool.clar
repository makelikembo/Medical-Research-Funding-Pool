(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-insufficient-funds (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-proposal-ended (err u104))
(define-constant err-proposal-active (err u105))
(define-constant err-already-voted (err u106))
(define-constant err-invalid-amount (err u107))
(define-constant err-not-researcher (err u108))
(define-constant err-funding-goal-not-met (err u109))
(define-constant err-milestone-not-found (err u110))
(define-constant err-milestone-already-completed (err u111))
(define-constant err-no-milestones-defined (err u112))

(define-data-var total-pool-funds uint u0)
(define-data-var next-proposal-id uint u1)
(define-data-var next-researcher-id uint u1)
(define-data-var next-milestone-id uint u1)

(define-map researchers
    { researcher-id: uint }
    {
        wallet: principal,
        name: (string-ascii 100),
        institution: (string-ascii 100),
        reputation-score: uint,
        total-funded: uint,
        active: bool,
    }
)

(define-map researcher-by-wallet
    { wallet: principal }
    { researcher-id: uint }
)

(define-map proposals
    { proposal-id: uint }
    {
        researcher-id: uint,
        title: (string-ascii 200),
        description: (string-ascii 1000),
        funding-goal: uint,
        current-funding: uint,
        start-block: uint,
        end-block: uint,
        approved: bool,
        completed: bool,
        votes-for: uint,
        votes-against: uint,
    }
)

(define-map votes
    {
        proposal-id: uint,
        voter: principal,
    }
    {
        vote: bool,
        amount: uint,
    }
)

(define-map contributions
    {
        proposal-id: uint,
        contributor: principal,
    }
    {
        amount: uint,
        block-height: uint,
    }
)

(define-map donor-contributions
    { donor: principal }
    {
        total-contributed: uint,
        proposals-supported: uint,
    }
)

(define-map milestones
    { milestone-id: uint }
    {
        proposal-id: uint,
        title: (string-ascii 100),
        description: (string-ascii 500),
        funding-amount: uint,
        target-block: uint,
        completed: bool,
        completion-block: uint,
        verified-by: (optional principal),
    }
)

(define-map proposal-milestones
    { proposal-id: uint }
    {
        milestone-ids: (list 10 uint),
        total-milestones: uint,
        completed-milestones: uint,
    }
)

(define-private (record-donor-badge
        (donor principal)
        (amount uint)
    )
    (match (contract-call? .donor-badges record-contribution donor amount)
        result
        true
        error-value
        true
    )
)

(define-public (register-researcher
        (name (string-ascii 100))
        (institution (string-ascii 100))
    )
    (let (
            (researcher-id (var-get next-researcher-id))
            (existing-researcher (map-get? researcher-by-wallet { wallet: tx-sender }))
        )
        (asserts! (is-none existing-researcher) err-already-exists)
        (map-set researchers { researcher-id: researcher-id } {
            wallet: tx-sender,
            name: name,
            institution: institution,
            reputation-score: u0,
            total-funded: u0,
            active: true,
        })
        (map-set researcher-by-wallet { wallet: tx-sender } { researcher-id: researcher-id })
        (var-set next-researcher-id (+ researcher-id u1))
        (ok researcher-id)
    )
)

(define-public (submit-proposal
        (title (string-ascii 200))
        (description (string-ascii 1000))
        (funding-goal uint)
        (duration-blocks uint)
    )
    (let (
            (researcher-data (unwrap! (map-get? researcher-by-wallet { wallet: tx-sender })
                err-not-researcher
            ))
            (researcher-id (get researcher-id researcher-data))
            (proposal-id (var-get next-proposal-id))
            (current-block burn-block-height)
        )
        (asserts! (> funding-goal u0) err-invalid-amount)
        (asserts! (> duration-blocks u0) err-invalid-amount)
        (map-set proposals { proposal-id: proposal-id } {
            researcher-id: researcher-id,
            title: title,
            description: description,
            funding-goal: funding-goal,
            current-funding: u0,
            start-block: current-block,
            end-block: (+ current-block duration-blocks),
            approved: false,
            completed: false,
            votes-for: u0,
            votes-against: u0,
        })
        (var-set next-proposal-id (+ proposal-id u1))
        (ok proposal-id)
    )
)

(define-public (vote-on-proposal
        (proposal-id uint)
        (vote-for bool)
    )
    (let (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id })
                err-not-found
            ))
            (existing-vote (map-get? votes {
                proposal-id: proposal-id,
                voter: tx-sender,
            }))
            (current-block burn-block-height)
        )
        (asserts! (is-none existing-vote) err-already-voted)
        (asserts! (< current-block (get end-block proposal)) err-proposal-ended)
        (map-set votes {
            proposal-id: proposal-id,
            voter: tx-sender,
        } {
            vote: vote-for,
            amount: u1,
        })
        (if vote-for
            (map-set proposals { proposal-id: proposal-id }
                (merge proposal { votes-for: (+ (get votes-for proposal) u1) })
            )
            (map-set proposals { proposal-id: proposal-id }
                (merge proposal { votes-against: (+ (get votes-against proposal) u1) })
            )
        )
        (ok true)
    )
)

(define-public (contribute-to-proposal (proposal-id uint))
    (let (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id })
                err-not-found
            ))
            (amount (stx-get-balance tx-sender))
            (current-funding (get current-funding proposal))
            (funding-goal (get funding-goal proposal))
            (current-block burn-block-height)
            (existing-contribution (default-to {
                amount: u0,
                block-height: u0,
            }
                (map-get? contributions {
                    proposal-id: proposal-id,
                    contributor: tx-sender,
                })
            ))
            (donor-data (default-to {
                total-contributed: u0,
                proposals-supported: u0,
            }
                (map-get? donor-contributions { donor: tx-sender })
            ))
        )
        (asserts! (< current-block (get end-block proposal)) err-proposal-ended)
        (asserts! (get approved proposal) err-proposal-active)
        (asserts! (> amount u0) err-invalid-amount)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (var-set total-pool-funds (+ (var-get total-pool-funds) amount))
        (map-set proposals { proposal-id: proposal-id }
            (merge proposal { current-funding: (+ current-funding amount) })
        )
        (map-set contributions {
            proposal-id: proposal-id,
            contributor: tx-sender,
        } {
            amount: (+ (get amount existing-contribution) amount),
            block-height: current-block,
        })
        (map-set donor-contributions { donor: tx-sender } {
            total-contributed: (+ (get total-contributed donor-data) amount),
            proposals-supported: (if (is-eq (get amount existing-contribution) u0)
                (+ (get proposals-supported donor-data) u1)
                (get proposals-supported donor-data)
            ),
        })
        (record-donor-badge tx-sender amount)
        (ok amount)
    )
)

(define-public (contribute-fixed-amount
        (proposal-id uint)
        (amount uint)
    )
    (let (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id })
                err-not-found
            ))
            (current-funding (get current-funding proposal))
            (funding-goal (get funding-goal proposal))
            (current-block burn-block-height)
            (existing-contribution (default-to {
                amount: u0,
                block-height: u0,
            }
                (map-get? contributions {
                    proposal-id: proposal-id,
                    contributor: tx-sender,
                })
            ))
            (donor-data (default-to {
                total-contributed: u0,
                proposals-supported: u0,
            }
                (map-get? donor-contributions { donor: tx-sender })
            ))
            (remaining (if (> funding-goal current-funding)
                (- funding-goal current-funding)
                u0
            ))
        )
        (asserts! (< current-block (get end-block proposal)) err-proposal-ended)
        (asserts! (get approved proposal) err-proposal-active)
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (> remaining u0) err-funding-goal-not-met)
        (asserts! (<= amount remaining) err-invalid-amount)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (var-set total-pool-funds (+ (var-get total-pool-funds) amount))
        (map-set proposals { proposal-id: proposal-id }
            (merge proposal { current-funding: (+ current-funding amount) })
        )
        (map-set contributions {
            proposal-id: proposal-id,
            contributor: tx-sender,
        } {
            amount: (+ (get amount existing-contribution) amount),
            block-height: current-block,
        })
        (map-set donor-contributions { donor: tx-sender } {
            total-contributed: (+ (get total-contributed donor-data) amount),
            proposals-supported: (if (is-eq (get amount existing-contribution) u0)
                (+ (get proposals-supported donor-data) u1)
                (get proposals-supported donor-data)
            ),
        })
        (record-donor-badge tx-sender amount)
        (ok amount)
    )
)
(define-public (approve-proposal (proposal-id uint))
    (let (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id })
                err-not-found
            ))
            (votes-for (get votes-for proposal))
            (votes-against (get votes-against proposal))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> votes-for votes-against) err-proposal-active)
        (map-set proposals { proposal-id: proposal-id }
            (merge proposal { approved: true })
        )
        (ok true)
    )
)

(define-public (release-funds (proposal-id uint))
    (let (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id })
                err-not-found
            ))
            (researcher-id (get researcher-id proposal))
            (researcher (unwrap! (map-get? researchers { researcher-id: researcher-id })
                err-not-found
            ))
            (funding-amount (get current-funding proposal))
            (funding-goal (get funding-goal proposal))
            (current-block burn-block-height)
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (get approved proposal) err-proposal-active)
        (asserts! (>= current-block (get end-block proposal)) err-proposal-active)
        (asserts! (>= funding-amount funding-goal) err-funding-goal-not-met)
        (asserts! (not (get completed proposal)) err-already-exists)
        (try! (as-contract (stx-transfer? funding-amount tx-sender (get wallet researcher))))
        (var-set total-pool-funds (- (var-get total-pool-funds) funding-amount))
        (map-set proposals { proposal-id: proposal-id }
            (merge proposal { completed: true })
        )
        (map-set researchers { researcher-id: researcher-id }
            (merge researcher {
                total-funded: (+ (get total-funded researcher) funding-amount),
                reputation-score: (+ (get reputation-score researcher) u10),
            })
        )
        (ok funding-amount)
    )
)

(define-public (withdraw-unused-funds (proposal-id uint))
    (let (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id })
                err-not-found
            ))
            (current-block burn-block-height)
            (funding-amount (get current-funding proposal))
            (funding-goal (get funding-goal proposal))
        )
        (asserts! (>= current-block (get end-block proposal)) err-proposal-active)
        (asserts! (< funding-amount funding-goal) err-funding-goal-not-met)
        (asserts! (not (get completed proposal)) err-already-exists)
        (map-set proposals { proposal-id: proposal-id }
            (merge proposal { completed: true })
        )
        (ok true)
    )
)

(define-public (refund-contributor (proposal-id uint))
    (let (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id })
                err-not-found
            ))
            (contribution (unwrap!
                (map-get? contributions {
                    proposal-id: proposal-id,
                    contributor: tx-sender,
                })
                err-not-found
            ))
            (refund-amount (get amount contribution))
            (current-block burn-block-height)
            (funding-goal (get funding-goal proposal))
            (current-funding (get current-funding proposal))
        )
        (asserts! (>= current-block (get end-block proposal)) err-proposal-active)
        (asserts! (< current-funding funding-goal) err-funding-goal-not-met)
        (asserts! (> refund-amount u0) err-invalid-amount)
        (try! (as-contract (stx-transfer? refund-amount tx-sender tx-sender)))
        (var-set total-pool-funds (- (var-get total-pool-funds) refund-amount))
        (map-delete contributions {
            proposal-id: proposal-id,
            contributor: tx-sender,
        })
        (ok refund-amount)
    )
)

(define-public (update-researcher-status
        (researcher-id uint)
        (active bool)
    )
    (let ((researcher (unwrap! (map-get? researchers { researcher-id: researcher-id })
            err-not-found
        )))
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set researchers { researcher-id: researcher-id }
            (merge researcher { active: active })
        )
        (ok true)
    )
)

(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals { proposal-id: proposal-id })
)

(define-read-only (get-researcher (researcher-id uint))
    (map-get? researchers { researcher-id: researcher-id })
)

(define-read-only (get-researcher-by-wallet (wallet principal))
    (map-get? researcher-by-wallet { wallet: wallet })
)

(define-read-only (get-vote
        (proposal-id uint)
        (voter principal)
    )
    (map-get? votes {
        proposal-id: proposal-id,
        voter: voter,
    })
)

(define-read-only (get-contribution
        (proposal-id uint)
        (contributor principal)
    )
    (map-get? contributions {
        proposal-id: proposal-id,
        contributor: contributor,
    })
)

(define-read-only (get-donor-stats (donor principal))
    (map-get? donor-contributions { donor: donor })
)

(define-read-only (get-total-pool-funds)
    (var-get total-pool-funds)
)

(define-read-only (get-next-proposal-id)
    (var-get next-proposal-id)
)

(define-read-only (get-next-researcher-id)
    (var-get next-researcher-id)
)

(define-read-only (is-proposal-active (proposal-id uint))
    (match (map-get? proposals { proposal-id: proposal-id })
        proposal (and
            (< burn-block-height (get end-block proposal))
            (not (get completed proposal))
        )
        false
    )
)

(define-read-only (calculate-funding-progress (proposal-id uint))
    (match (map-get? proposals { proposal-id: proposal-id })
        proposal (let (
                (current (get current-funding proposal))
                (goal (get funding-goal proposal))
            )
            (if (is-eq goal u0)
                u0
                (* (/ current goal) u100)
            )
        )
        u0
    )
)

(define-read-only (get-proposal-voting-results (proposal-id uint))
    (match (map-get? proposals { proposal-id: proposal-id })
        proposal
        {
            votes-for: (get votes-for proposal),
            votes-against: (get votes-against proposal),
            total-votes: (+ (get votes-for proposal) (get votes-against proposal)),
        }
        {
            votes-for: u0,
            votes-against: u0,
            total-votes: u0,
        }
    )
)

(define-read-only (get-top-researchers (limit uint))
    (ok limit)
)

(define-public (emergency-pause-proposal (proposal-id uint))
    (let ((proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) err-not-found)))
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set proposals { proposal-id: proposal-id }
            (merge proposal { end-block: burn-block-height })
        )
        (ok true)
    )
)

(define-public (extend-proposal-deadline
        (proposal-id uint)
        (additional-blocks uint)
    )
    (let (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id })
                err-not-found
            ))
            (researcher-id (get researcher-id proposal))
            (researcher (unwrap! (map-get? researchers { researcher-id: researcher-id })
                err-not-found
            ))
        )
        (asserts! (is-eq tx-sender (get wallet researcher)) err-not-researcher)
        (asserts! (< burn-block-height (get end-block proposal))
            err-proposal-ended
        )
        (asserts! (> additional-blocks u0) err-invalid-amount)
        (map-set proposals { proposal-id: proposal-id }
            (merge proposal { end-block: (+ (get end-block proposal) additional-blocks) })
        )
        (ok true)
    )
)

(define-public (donate-to-pool)
    (let ((amount (stx-get-balance tx-sender)))
        (asserts! (> amount u0) err-insufficient-funds)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (var-set total-pool-funds (+ (var-get total-pool-funds) amount))
        (record-donor-badge tx-sender amount)
        (ok amount)
    )
)

(define-public (batch-approve-proposals (proposal-ids (list 10 uint)))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map approve-single-proposal proposal-ids))
    )
)

(define-private (approve-single-proposal (proposal-id uint))
    (match (map-get? proposals { proposal-id: proposal-id })
        proposal (begin
            (map-set proposals { proposal-id: proposal-id }
                (merge proposal { approved: true })
            )
            true
        )
        false
    )
)

(define-read-only (get-active-proposals)
    (let ((current-block burn-block-height))
        (ok current-block)
    )
)

(define-read-only (get-funding-statistics)
    {
        total-pool: (var-get total-pool-funds),
        total-proposals: (- (var-get next-proposal-id) u1),
        total-researchers: (- (var-get next-researcher-id) u1),
        contract-balance: (stx-get-balance (as-contract tx-sender)),
    }
)

(define-public (update-researcher-reputation
        (researcher-id uint)
        (score-change int)
    )
    (let (
            (researcher (unwrap! (map-get? researchers { researcher-id: researcher-id })
                err-not-found
            ))
            (current-score (get reputation-score researcher))
            (new-score (if (< score-change 0)
                (if (> (to-uint (- 0 score-change)) current-score)
                    u0
                    (- current-score (to-uint (- 0 score-change)))
                )
                (+ current-score (to-uint score-change))
            ))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set researchers { researcher-id: researcher-id }
            (merge researcher { reputation-score: new-score })
        )
        (ok new-score)
    )
)

(define-public (create-milestone
        (proposal-id uint)
        (title (string-ascii 100))
        (description (string-ascii 500))
        (funding-amount uint)
        (target-blocks uint)
    )
    (let (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id })
                err-not-found
            ))
            (researcher-id (get researcher-id proposal))
            (researcher (unwrap! (map-get? researchers { researcher-id: researcher-id })
                err-not-found
            ))
            (milestone-id (var-get next-milestone-id))
            (current-milestones (default-to {
                milestone-ids: (list),
                total-milestones: u0,
                completed-milestones: u0,
            }
                (map-get? proposal-milestones { proposal-id: proposal-id })
            ))
        )
        (asserts! (is-eq tx-sender (get wallet researcher)) err-not-researcher)
        (asserts! (> funding-amount u0) err-invalid-amount)
        (asserts! (> target-blocks u0) err-invalid-amount)
        (asserts! (< (len (get milestone-ids current-milestones)) u10)
            err-invalid-amount
        )
        (map-set milestones { milestone-id: milestone-id } {
            proposal-id: proposal-id,
            title: title,
            description: description,
            funding-amount: funding-amount,
            target-block: (+ burn-block-height target-blocks),
            completed: false,
            completion-block: u0,
            verified-by: none,
        })
        (map-set proposal-milestones { proposal-id: proposal-id } {
            milestone-ids: (unwrap!
                (as-max-len?
                    (append (get milestone-ids current-milestones) milestone-id)
                    u10
                )
                err-invalid-amount
            ),
            total-milestones: (+ (get total-milestones current-milestones) u1),
            completed-milestones: (get completed-milestones current-milestones),
        })
        (var-set next-milestone-id (+ milestone-id u1))
        (ok milestone-id)
    )
)

(define-public (complete-milestone (milestone-id uint))
    (let (
            (milestone (unwrap! (map-get? milestones { milestone-id: milestone-id })
                err-milestone-not-found
            ))
            (proposal-id (get proposal-id milestone))
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id })
                err-not-found
            ))
            (researcher-id (get researcher-id proposal))
            (researcher (unwrap! (map-get? researchers { researcher-id: researcher-id })
                err-not-found
            ))
        )
        (asserts! (is-eq tx-sender (get wallet researcher)) err-not-researcher)
        (asserts! (not (get completed milestone)) err-milestone-already-completed)
        (map-set milestones { milestone-id: milestone-id }
            (merge milestone {
                completed: true,
                completion-block: burn-block-height,
            })
        )
        (ok true)
    )
)

(define-public (verify-and-release-milestone (milestone-id uint))
    (let (
            (milestone (unwrap! (map-get? milestones { milestone-id: milestone-id })
                err-milestone-not-found
            ))
            (proposal-id (get proposal-id milestone))
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id })
                err-not-found
            ))
            (researcher-id (get researcher-id proposal))
            (researcher (unwrap! (map-get? researchers { researcher-id: researcher-id })
                err-not-found
            ))
            (funding-amount (get funding-amount milestone))
            (milestone-data (get milestone-ids
                (unwrap!
                    (map-get? proposal-milestones { proposal-id: proposal-id })
                    err-not-found
                )))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (get completed milestone) err-invalid-amount)
        (asserts! (is-none (get verified-by milestone))
            err-milestone-already-completed
        )
        (asserts! (get approved proposal) err-proposal-active)
        (try! (as-contract (stx-transfer? funding-amount tx-sender (get wallet researcher))))
        (var-set total-pool-funds (- (var-get total-pool-funds) funding-amount))
        (map-set milestones { milestone-id: milestone-id }
            (merge milestone { verified-by: (some tx-sender) })
        )
        (let ((milestone-tracker (unwrap! (map-get? proposal-milestones { proposal-id: proposal-id })
                err-not-found
            )))
            (map-set proposal-milestones { proposal-id: proposal-id }
                (merge milestone-tracker { completed-milestones: (+ (get completed-milestones milestone-tracker) u1) })
            )
        )
        (map-set researchers { researcher-id: researcher-id }
            (merge researcher {
                total-funded: (+ (get total-funded researcher) funding-amount),
                reputation-score: (+ (get reputation-score researcher) u5),
            })
        )
        (ok funding-amount)
    )
)

(define-read-only (get-proposal-timeline (proposal-id uint))
    (match (map-get? proposals { proposal-id: proposal-id })
        proposal
        {
            start-block: (get start-block proposal),
            end-block: (get end-block proposal),
            current-block: burn-block-height,
            blocks-remaining: (if (> (get end-block proposal) burn-block-height)
                (- (get end-block proposal) burn-block-height)
                u0
            ),
        }
        {
            start-block: u0,
            end-block: u0,
            current-block: u0,
            blocks-remaining: u0,
        }
    )
)

(define-read-only (get-milestone (milestone-id uint))
    (map-get? milestones { milestone-id: milestone-id })
)

(define-read-only (get-proposal-milestones (proposal-id uint))
    (map-get? proposal-milestones { proposal-id: proposal-id })
)

(define-read-only (get-milestone-progress (proposal-id uint))
    (match (map-get? proposal-milestones { proposal-id: proposal-id })
        milestones-data
        {
            total-milestones: (get total-milestones milestones-data),
            completed-milestones: (get completed-milestones milestones-data),
            progress-percentage: (if (is-eq (get total-milestones milestones-data) u0)
                u0
                (*
                    (/ (get completed-milestones milestones-data)
                        (get total-milestones milestones-data)
                    )
                    u100
                )
            ),
        }
        {
            total-milestones: u0,
            completed-milestones: u0,
            progress-percentage: u0,
        }
    )
)

(define-read-only (get-next-milestone-id)
    (var-get next-milestone-id)
)

(define-read-only (calculate-total-milestone-funding (proposal-id uint))
    (match (map-get? proposal-milestones { proposal-id: proposal-id })
        milestone-data (fold calculate-milestone-funding-sum (get milestone-ids milestone-data)
            u0
        )
        u0
    )
)

(define-private (calculate-milestone-funding-sum
        (milestone-id uint)
        (acc uint)
    )
    (match (map-get? milestones { milestone-id: milestone-id })
        milestone (+ acc (get funding-amount milestone))
        acc
    )
)
