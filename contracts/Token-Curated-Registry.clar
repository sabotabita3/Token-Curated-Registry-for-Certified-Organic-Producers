(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_ALREADY_EXISTS (err u101))
(define-constant ERR_NOT_FOUND (err u102))
(define-constant ERR_INSUFFICIENT_STAKE (err u103))
(define-constant ERR_CHALLENGE_EXPIRED (err u104))
(define-constant ERR_ALREADY_VOTED (err u105))

(define-data-var minimum-stake uint u1000)
(define-data-var challenge-period uint u144)
(define-data-var voting-period uint u144)

(define-map registry 
    {producer: principal} 
    {
        status: (string-ascii 20),
        stake-amount: uint,
        application-block: uint,
        challenger: (optional principal)
    }
)

(define-map challenges
    {producer: principal, challenge-id: uint}
    {
        challenger: principal,
        challenge-stake: uint,
        votes-for: uint,
        votes-against: uint,
        challenge-block: uint,
        resolved: bool
    }
)

(define-map votes
    {voter: principal, producer: principal, challenge-id: uint}
    {vote: bool, stake: uint}
)

(define-data-var next-challenge-id uint u1)

(define-public (apply-to-registry (stake-amount uint))
    (let (
        (current-block (get-stacks-block-info? time (- stacks-block-height u1)))
        (min-stake (var-get minimum-stake))
    )
    (asserts! (>= stake-amount min-stake) ERR_INSUFFICIENT_STAKE)
    (asserts! (is-none (map-get? registry {producer: tx-sender})) ERR_ALREADY_EXISTS)
    
    (try! (stx-transfer? stake-amount tx-sender (as-contract tx-sender)))
    
    (map-set registry 
        {producer: tx-sender}
        {
            status: "pending",
            stake-amount: stake-amount,
            application-block: stacks-block-height,
            challenger: none
        }
    )
    (ok true)))

(define-public (challenge-listing (producer principal) (stake-amount uint))
    (let (
        (listing (unwrap! (map-get? registry {producer: producer}) ERR_NOT_FOUND))
        (challenge-id (var-get next-challenge-id))
        (min-stake (var-get minimum-stake))
    )
    (asserts! (>= stake-amount min-stake) ERR_INSUFFICIENT_STAKE)
    (asserts! (or (is-eq (get status listing) "pending") 
                  (is-eq (get status listing) "approved")) 
              ERR_NOT_FOUND)
    
    (try! (stx-transfer? stake-amount tx-sender (as-contract tx-sender)))
    
    (map-set challenges
        {producer: producer, challenge-id: challenge-id}
        {
            challenger: tx-sender,
            challenge-stake: stake-amount,
            votes-for: u0,
            votes-against: u0,
            challenge-block: stacks-block-height,
            resolved: false
        }
    )
    
    (map-set registry 
        {producer: producer}
        (merge listing {status: "challenged", challenger: (some tx-sender)})
    )
    
    (var-set next-challenge-id (+ challenge-id u1))
    (ok challenge-id)))

(define-public (vote-on-challenge (producer principal) (challenge-id uint) (vote-for bool) (stake-amount uint))
    (let (
        (challenge (unwrap! (map-get? challenges {producer: producer, challenge-id: challenge-id}) ERR_NOT_FOUND))
        (voting-deadline (+ (get challenge-block challenge) (var-get voting-period)))
    )
    (asserts! (<= stacks-block-height voting-deadline) ERR_CHALLENGE_EXPIRED)
    (asserts! (is-none (map-get? votes {voter: tx-sender, producer: producer, challenge-id: challenge-id})) ERR_ALREADY_VOTED)
    (asserts! (> stake-amount u0) ERR_INSUFFICIENT_STAKE)
    
    (try! (stx-transfer? stake-amount tx-sender (as-contract tx-sender)))
    
    (map-set votes
        {voter: tx-sender, producer: producer, challenge-id: challenge-id}
        {vote: vote-for, stake: stake-amount}
    )
    
    (if vote-for
        (map-set challenges
            {producer: producer, challenge-id: challenge-id}
            (merge challenge {votes-for: (+ (get votes-for challenge) stake-amount)})
        )
        (map-set challenges
            {producer: producer, challenge-id: challenge-id}
            (merge challenge {votes-against: (+ (get votes-against challenge) stake-amount)})
        )
    )
    (ok true)))

(define-public (resolve-challenge (producer principal) (challenge-id uint))
    (let (
        (challenge (unwrap! (map-get? challenges {producer: producer, challenge-id: challenge-id}) ERR_NOT_FOUND))
        (listing (unwrap! (map-get? registry {producer: producer}) ERR_NOT_FOUND))
        (resolution-deadline (+ (get challenge-block challenge) (var-get voting-period)))
        (votes-for (get votes-for challenge))
        (votes-against (get votes-against challenge))
        (challenger-wins (> votes-for votes-against))
    )
    (asserts! (> stacks-block-height resolution-deadline) ERR_CHALLENGE_EXPIRED)
    (asserts! (not (get resolved challenge)) ERR_ALREADY_EXISTS)
    
    (map-set challenges
        {producer: producer, challenge-id: challenge-id}
        (merge challenge {resolved: true})
    )
    
    (if challenger-wins
        (begin
            (map-set registry 
                {producer: producer}
                (merge listing {status: "rejected", challenger: none})
            )
            (try! (as-contract (stx-transfer? (get challenge-stake challenge) tx-sender (get challenger challenge))))
        )
        (begin
            (map-set registry 
                {producer: producer}
                (merge listing {status: "approved", challenger: none})
            )
            (try! (as-contract (stx-transfer? (get stake-amount listing) tx-sender producer)))
        )
    )
    (ok challenger-wins)))

(define-public (finalize-application (producer principal))
    (let (
        (listing (unwrap! (map-get? registry {producer: producer}) ERR_NOT_FOUND))
        (application-deadline (+ (get application-block listing) (var-get challenge-period)))
    )
    (asserts! (is-eq (get status listing) "pending") ERR_NOT_FOUND)
    (asserts! (> stacks-block-height application-deadline) ERR_CHALLENGE_EXPIRED)
    
    (map-set registry 
        {producer: producer}
        (merge listing {status: "approved"})
    )
    
    (try! (as-contract (stx-transfer? (get stake-amount listing) tx-sender producer)))
    (ok true)))

(define-read-only (get-listing (producer principal))
    (map-get? registry {producer: producer}))

(define-read-only (get-challenge (producer principal) (challenge-id uint))
    (map-get? challenges {producer: producer, challenge-id: challenge-id}))

(define-read-only (get-vote (voter principal) (producer principal) (challenge-id uint))
    (map-get? votes {voter: voter, producer: producer, challenge-id: challenge-id}))

(define-read-only (is-approved (producer principal))
    (match (map-get? registry {producer: producer})
        listing (is-eq (get status listing) "approved")
        false
    ))

(define-public (set-minimum-stake (new-stake uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (var-set minimum-stake new-stake)
        (ok true)
    ))

(define-public (set-challenge-period (new-period uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (var-set challenge-period new-period)
        (ok true)
    ))

(define-public (set-voting-period (new-period uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (var-set voting-period new-period)
        (ok true)
    ))


(define-map reputations 
    {user: principal} 
    {score: uint}
)

(define-map reputation-claims 
    {voter: principal, producer: principal, challenge-id: uint} 
    {claimed: bool}
)

(define-read-only (get-reputation (user principal))
    (match (map-get? reputations {user: user})
        reputation-entry (get score reputation-entry)
        u0
    )
)

(define-public (claim-voter-reputation (producer principal) (challenge-id uint))
    (let (
        (challenge (unwrap! (map-get? challenges {producer: producer, challenge-id: challenge-id}) ERR_NOT_FOUND))
        (voter-vote (unwrap! (map-get? votes {voter: tx-sender, producer: producer, challenge-id: challenge-id}) ERR_NOT_FOUND))
        (already-claimed (map-get? reputation-claims {voter: tx-sender, producer: producer, challenge-id: challenge-id}))
        (challenger-won (> (get votes-for challenge) (get votes-against challenge)))
        (voter-on-winning-side (if challenger-won 
                                    (get vote voter-vote) 
                                    (not (get vote voter-vote))))
    )
    (asserts! (get resolved challenge) ERR_CHALLENGE_EXPIRED)
    (asserts! (is-none already-claimed) ERR_ALREADY_EXISTS)
    
    (if voter-on-winning-side
        (let (
            (voter-stake (get stake voter-vote))
            (min-stake (var-get minimum-stake))
            (reputation-base (/ voter-stake min-stake))
            (reputation-earned (+ reputation-base u1))
            (current-reputation (match (map-get? reputations {user: tx-sender}) 
                                    existing-rep (get score existing-rep) 
                                    u0))
        )
            (map-set reputations 
                {user: tx-sender} 
                {score: (+ current-reputation reputation-earned)}
            )
            (map-set reputation-claims 
                {voter: tx-sender, producer: producer, challenge-id: challenge-id} 
                {claimed: true}
            )
            (ok reputation-earned)
        )
        (begin
            (map-set reputation-claims 
                {voter: tx-sender, producer: producer, challenge-id: challenge-id} 
                {claimed: true}
            )
            (ok u0)
        )
    )))


(define-public (record-weighted-vote (voter principal) (producer principal) (challenge-id uint) (vote-for bool) (stake-amount uint) (weighted-power uint))
    (let (
        (challenge (unwrap! (map-get? challenges {producer: producer, challenge-id: challenge-id}) ERR_NOT_FOUND))
    )
    (asserts! (is-none (map-get? votes {voter: voter, producer: producer, challenge-id: challenge-id})) ERR_ALREADY_VOTED)
    
    (map-set votes
        {voter: voter, producer: producer, challenge-id: challenge-id}
        {vote: vote-for, stake: stake-amount}
    )
    
    (if vote-for
        (map-set challenges
            {producer: producer, challenge-id: challenge-id}
            (merge challenge {votes-for: (+ (get votes-for challenge) weighted-power)})
        )
        (map-set challenges
            {producer: producer, challenge-id: challenge-id}
            (merge challenge {votes-against: (+ (get votes-against challenge) weighted-power)})
        )
    )
    (ok true)))
