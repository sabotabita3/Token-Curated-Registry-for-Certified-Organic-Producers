(define-constant ERR_NOT_FOUND (err u102))
(define-constant ERR_ALREADY_VOTED (err u105))
(define-constant ERR_CHALLENGE_EXPIRED (err u104))
(define-constant ERR_INSUFFICIENT_STAKE (err u103))
(define-constant REPUTATION_MULTIPLIER_BASE u100)

(define-public (vote-with-reputation (producer principal) (challenge-id uint) (vote-for bool) (stake-amount uint))
    (let (
        (challenge (unwrap! (contract-call? .Token-Curated-Registry get-challenge producer challenge-id) ERR_NOT_FOUND))
        (voter-reputation (contract-call? .Token-Curated-Registry get-reputation tx-sender))
        (reputation-multiplier (calculate-multiplier voter-reputation))
        (weighted-vote-power (/ (* stake-amount reputation-multiplier) REPUTATION_MULTIPLIER_BASE))
        (voting-deadline (+ (get challenge-block challenge) u144))
    )
    (asserts! (<= stacks-block-height voting-deadline) ERR_CHALLENGE_EXPIRED)
    (asserts! (> stake-amount u0) ERR_INSUFFICIENT_STAKE)
    
    (try! (stx-transfer? stake-amount tx-sender (as-contract tx-sender)))
    
    (try! (contract-call? .Token-Curated-Registry record-weighted-vote 
        tx-sender producer challenge-id vote-for stake-amount weighted-vote-power))
    
    (ok {
        original-stake: stake-amount,
        weighted-power: weighted-vote-power,
        multiplier: reputation-multiplier
    })))

(define-private (calculate-multiplier (reputation uint))
    (if (<= reputation u0)
        REPUTATION_MULTIPLIER_BASE
        (if (<= reputation u10)
            (+ REPUTATION_MULTIPLIER_BASE (* reputation u5))
            (if (<= reputation u50)
                (+ REPUTATION_MULTIPLIER_BASE u50 (* (- reputation u10) u3))
                (+ REPUTATION_MULTIPLIER_BASE u50 u120 (* (- reputation u50) u1))
            )
        )
    ))

(define-public (preview-vote-weight (voter principal) (stake-amount uint))
    (let (
        (voter-reputation (contract-call? .Token-Curated-Registry get-reputation voter))
        (reputation-multiplier (calculate-multiplier voter-reputation))
        (weighted-vote-power (/ (* stake-amount reputation-multiplier) REPUTATION_MULTIPLIER_BASE))
    )
    (ok {
        reputation: voter-reputation,
        multiplier: reputation-multiplier,
        stake: stake-amount,
        weighted-power: weighted-vote-power
    })))

(define-read-only (get-multiplier-for-reputation (reputation uint))
    (ok (calculate-multiplier reputation)))


