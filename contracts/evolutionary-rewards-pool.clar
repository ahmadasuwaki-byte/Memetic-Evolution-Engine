;; Evolutionary Rewards Pool
;; Rewards content creators whose memes demonstrate positive cultural evolutionary pressure
;; This contract manages the distribution of rewards based on memetic fitness scores

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u200))
(define-constant ERR-NOT-FOUND (err u201))
(define-constant ERR-INVALID-INPUT (err u202))
(define-constant ERR-INSUFFICIENT-BALANCE (err u203))
(define-constant ERR-ALREADY-CLAIMED (err u204))
(define-constant ERR-REWARD-PERIOD-ACTIVE (err u205))
(define-constant ERR-INSUFFICIENT-STAKE (err u206))
(define-constant ERR-COOLING-DOWN (err u207))

;; Reward calculation constants
(define-constant BASE-REWARD-RATE u100) ;; Base rate: 1%
(define-constant MAX-REWARD-MULTIPLIER u500) ;; Max 5x multiplier
(define-constant MIN-FITNESS-THRESHOLD u1000) ;; Minimum fitness to qualify
(define-constant REWARD-PERIOD-BLOCKS u1008) ;; ~1 week (10 min blocks)
(define-constant TIER-THRESHOLD-BRONZE u5000)
(define-constant TIER-THRESHOLD-SILVER u15000)
(define-constant TIER-THRESHOLD-GOLD u50000)
(define-constant TIER-THRESHOLD-PLATINUM u150000)
(define-constant GOVERNANCE-QUORUM u51) ;; 51% for governance
(define-constant COOLING-PERIOD u144) ;; ~1 day cooldown
(define-constant STAKE-SLASH-RATE u10) ;; 10% slash for bad behavior

;; Data Variables
(define-data-var pool-admin principal CONTRACT-OWNER)
(define-data-var total-pool-balance uint u0)
(define-data-var current-reward-period uint u1)
(define-data-var rewards-distributed-this-period uint u0)
(define-data-var next-creator-id uint u1)
(define-data-var governance-proposal-id uint u1)
(define-data-var minimum-stake-amount uint u10000000) ;; 10 STX minimum stake
(define-data-var reward-pool-active bool true)
(define-data-var base-reward-amount uint u5000000) ;; 5 STX base reward

;; Creator tier enumeration
(define-constant TIER-BRONZE u1)
(define-constant TIER-SILVER u2)
(define-constant TIER-GOLD u3)
(define-constant TIER-PLATINUM u4)
(define-constant TIER-DIAMOND u5)

;; Data Maps

;; Creator reputation and performance tracking
(define-map creators
    { creator: principal }
    {
        creator-id: uint,
        total-fitness-score: uint,
        memes-created: uint,
        rewards-earned: uint,
        current-tier: uint,
        stake-amount: uint,
        reputation-score: uint,
        last-reward-claim: uint,
        governance-power: uint,
        slashed-amount: uint
    }
)

;; Reward distribution records per period
(define-map period-rewards
    { period: uint, creator: principal }
    {
        fitness-contribution: uint,
        base-reward: uint,
        tier-bonus: uint,
        performance-multiplier: uint,
        total-reward: uint,
        claimed: bool,
        claim-timestamp: uint
    }
)

;; Governance proposals for reward parameters
(define-map governance-proposals
    { proposal-id: uint }
    {
        proposer: principal,
        title: (string-ascii 100),
        description: (string-ascii 500),
        parameter-name: (string-ascii 50),
        new-value: uint,
        votes-for: uint,
        votes-against: uint,
        total-voting-power: uint,
        proposal-block: uint,
        executed: bool,
        active: bool
    }
)

;; Governance voting records
(define-map governance-votes
    { proposal-id: uint, voter: principal }
    {
        vote: bool, ;; true for yes, false for no
        voting-power: uint,
        vote-timestamp: uint
    }
)

;; Staking records for governance participation
(define-map stakes
    { staker: principal }
    {
        amount: uint,
        stake-timestamp: uint,
        last-reward-claim: uint,
        cooling-down: bool,
        cooldown-end: uint
    }
)

;; Performance analytics per period
(define-map period-analytics
    { period: uint }
    {
        total-participants: uint,
        total-fitness-contributed: uint,
        total-rewards-distributed: uint,
        average-fitness: uint,
        top-performer: principal,
        innovation-bonus-pool: uint
    }
)

;; Creator tier benefits and multipliers
(define-map tier-benefits
    { tier: uint }
    {
        reward-multiplier: uint,
        governance-weight: uint,
        stake-discount: uint,
        priority-features: bool,
        max-proposals: uint
    }
)

;; Private Functions

;; Calculate creator tier based on cumulative fitness score
(define-private (calculate-creator-tier (total-fitness uint))
    (if (>= total-fitness TIER-THRESHOLD-PLATINUM)
        TIER-DIAMOND
        (if (>= total-fitness TIER-THRESHOLD-GOLD)
            TIER-PLATINUM
            (if (>= total-fitness TIER-THRESHOLD-SILVER)
                TIER-GOLD
                (if (>= total-fitness TIER-THRESHOLD-BRONZE)
                    TIER-SILVER
                    TIER-BRONZE
                )
            )
        )
    )
)

;; Calculate tier-based reward multiplier
(define-private (get-tier-multiplier (tier uint))
    (if (is-eq tier TIER-DIAMOND) u500
        (if (is-eq tier TIER-PLATINUM) u400
            (if (is-eq tier TIER-GOLD) u300
                (if (is-eq tier TIER-SILVER) u200
                    u100 ;; Bronze tier
                )
            )
        )
    )
)

;; Calculate performance multiplier based on recent fitness trends
(define-private (calculate-performance-multiplier (current-fitness uint) (historical-average uint))
    (if (is-eq historical-average u0)
        u100 ;; No history, base multiplier
        (let
            (
                (performance-ratio (/ (* current-fitness u100) historical-average))
            )
            (if (> performance-ratio u200) u200 ;; Cap at 2x
                (if (< performance-ratio u50) u50 ;; Floor at 0.5x
                    performance-ratio
                )
            )
        )
    )
)

;; Validate governance proposal parameters
(define-private (validate-proposal-params (parameter-name (string-ascii 50)) (new-value uint))
    (or
        (and (is-eq parameter-name "base-reward-amount") (> new-value u0))
        (and (is-eq parameter-name "minimum-stake-amount") (> new-value u0))
        (and (is-eq parameter-name "reward-period-blocks") (>= new-value u144))
        (and (is-eq parameter-name "min-fitness-threshold") (> new-value u0))
    )
)

;; Calculate total voting power for governance
(define-private (get-voting-power (voter principal))
    (let
        (
            (creator-data (map-get? creators { creator: voter }))
            (stake-data (map-get? stakes { staker: voter }))
        )
        (+ 
            (match creator-data creator-info (get governance-power creator-info) u0)
            (match stake-data stake-info (/ (get amount stake-info) u1000000) u0) ;; 1 power per STX staked
        )
    )
)

;; Apply stake slashing for bad behavior
(define-private (slash-stake (staker principal) (slash-percentage uint))
    (match (map-get? stakes { staker: staker })
        stake-data
        (let
            (
                (slash-amount (/ (* (get amount stake-data) slash-percentage) u100))
                (new-amount (- (get amount stake-data) slash-amount))
            )
            (map-set stakes
                { staker: staker }
                (merge stake-data { amount: new-amount })
            )
            ;; Update creator slashed amount if they exist
            (match (map-get? creators { creator: staker })
                creator-data
                (map-set creators
                    { creator: staker }
                    (merge creator-data {
                        slashed-amount: (+ (get slashed-amount creator-data) slash-amount)
                    })
                )
                true
            )
            slash-amount
        )
        u0
    )
)

;; Public Functions

;; Stake tokens for governance participation
(define-public (stake-for-governance (amount uint))
    (let
        (
            (existing-stake (map-get? stakes { staker: tx-sender }))
        )
        (asserts! (>= amount (var-get minimum-stake-amount)) ERR-INSUFFICIENT-STAKE)
        (asserts! (var-get reward-pool-active) ERR-UNAUTHORIZED)
        
        ;; Transfer tokens to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        
        (match existing-stake
            stake-data
            ;; Update existing stake
            (map-set stakes
                { staker: tx-sender }
                (merge stake-data {
                    amount: (+ (get amount stake-data) amount),
                    stake-timestamp: stacks-block-height
                })
            )
            ;; Create new stake
            (map-set stakes
                { staker: tx-sender }
                {
                    amount: amount,
                    stake-timestamp: stacks-block-height,
                    last-reward-claim: stacks-block-height,
                    cooling-down: false,
                    cooldown-end: u0
                }
            )
        )
        
        ;; Update total pool balance
        (var-set total-pool-balance (+ (var-get total-pool-balance) amount))
        
        (ok amount)
    )
)

;; Distribute evolutionary rewards based on fitness scores
(define-public (distribute-evolutionary-rewards 
    (creator principal)
    (fitness-contribution uint)
    (meme-count uint)
    )
    (let
        (
            (period (var-get current-reward-period))
            (existing-creator (map-get? creators { creator: creator }))
            (base-reward (var-get base-reward-amount))
        )
        ;; Only pool admin can distribute rewards initially (can be changed via governance)
        (asserts! (is-eq tx-sender (var-get pool-admin)) ERR-UNAUTHORIZED)
        (asserts! (>= fitness-contribution MIN-FITNESS-THRESHOLD) ERR-INVALID-INPUT)
        (asserts! (> meme-count u0) ERR-INVALID-INPUT)
        
        (match existing-creator
            creator-data
            ;; Update existing creator
            (let
                (
                    (new-total-fitness (+ (get total-fitness-score creator-data) fitness-contribution))
                    (new-tier (calculate-creator-tier new-total-fitness))
                    (tier-multiplier (get-tier-multiplier new-tier))
                    (performance-mult (calculate-performance-multiplier 
                        fitness-contribution 
                        (/ (get total-fitness-score creator-data) (get memes-created creator-data))
                    ))
                    (tier-bonus (/ (* base-reward tier-multiplier) u100))
                    (performance-bonus (/ (* tier-bonus performance-mult) u100))
                    (total-reward (+ base-reward (+ tier-bonus performance-bonus)))
                )
                ;; Update creator data
                (map-set creators
                    { creator: creator }
                    (merge creator-data {
                        total-fitness-score: new-total-fitness,
                        memes-created: (+ (get memes-created creator-data) meme-count),
                        rewards-earned: (+ (get rewards-earned creator-data) total-reward),
                        current-tier: new-tier,
                        reputation-score: (+ (get reputation-score creator-data) (/ fitness-contribution u100)),
                        governance-power: (/ new-total-fitness u1000)
                    })
                )
                
                ;; Record period reward
                (map-set period-rewards
                    { period: period, creator: creator }
                    {
                        fitness-contribution: fitness-contribution,
                        base-reward: base-reward,
                        tier-bonus: tier-bonus,
                        performance-multiplier: performance-mult,
                        total-reward: total-reward,
                        claimed: false,
                        claim-timestamp: u0
                    }
                )
                
                (ok total-reward)
            )
            ;; Create new creator
            (let
                (
                    (creator-id (var-get next-creator-id))
                    (initial-tier (calculate-creator-tier fitness-contribution))
                    (tier-multiplier (get-tier-multiplier initial-tier))
                    (tier-bonus (/ (* base-reward tier-multiplier) u100))
                    (total-reward (+ base-reward tier-bonus))
                )
                ;; Create creator record
                (map-set creators
                    { creator: creator }
                    {
                        creator-id: creator-id,
                        total-fitness-score: fitness-contribution,
                        memes-created: meme-count,
                        rewards-earned: total-reward,
                        current-tier: initial-tier,
                        stake-amount: u0,
                        reputation-score: (/ fitness-contribution u100),
                        last-reward-claim: u0,
                        governance-power: (/ fitness-contribution u1000),
                        slashed-amount: u0
                    }
                )
                
                ;; Record period reward
                (map-set period-rewards
                    { period: period, creator: creator }
                    {
                        fitness-contribution: fitness-contribution,
                        base-reward: base-reward,
                        tier-bonus: tier-bonus,
                        performance-multiplier: u100,
                        total-reward: total-reward,
                        claimed: false,
                        claim-timestamp: u0
                    }
                )
                
                ;; Update counter
                (var-set next-creator-id (+ creator-id u1))
                
                (ok total-reward)
            )
        )
    )
)

;; Claim fitness rewards for a specific period
(define-public (claim-fitness-rewards (period uint))
    (let
        (
            (reward-data (unwrap! (map-get? period-rewards { period: period, creator: tx-sender }) ERR-NOT-FOUND))
            (creator-data (unwrap! (map-get? creators { creator: tx-sender }) ERR-NOT-FOUND))
        )
        (asserts! (not (get claimed reward-data)) ERR-ALREADY-CLAIMED)
        (asserts! (>= (var-get total-pool-balance) (get total-reward reward-data)) ERR-INSUFFICIENT-BALANCE)
        
        ;; Mark as claimed
        (map-set period-rewards
            { period: period, creator: tx-sender }
            (merge reward-data {
                claimed: true,
                claim-timestamp: stacks-block-height
            })
        )
        
        ;; Update creator last claim timestamp
        (map-set creators
            { creator: tx-sender }
            (merge creator-data {
                last-reward-claim: stacks-block-height
            })
        )
        
        ;; Transfer reward to creator
        (try! (as-contract (stx-transfer? (get total-reward reward-data) tx-sender tx-sender)))
        
        ;; Update pool balance
        (var-set total-pool-balance (- (var-get total-pool-balance) (get total-reward reward-data)))
        (var-set rewards-distributed-this-period (+ (var-get rewards-distributed-this-period) (get total-reward reward-data)))
        
        (ok (get total-reward reward-data))
    )
)

;; Create governance proposal
(define-public (create-governance-proposal
    (title (string-ascii 100))
    (description (string-ascii 500))
    (parameter-name (string-ascii 50))
    (new-value uint)
    )
    (let
        (
            (proposal-id (var-get governance-proposal-id))
            (voting-power (get-voting-power tx-sender))
        )
        (asserts! (> voting-power u0) ERR-INSUFFICIENT-STAKE)
        (asserts! (validate-proposal-params parameter-name new-value) ERR-INVALID-INPUT)
        
        ;; Create proposal
        (map-set governance-proposals
            { proposal-id: proposal-id }
            {
                proposer: tx-sender,
                title: title,
                description: description,
                parameter-name: parameter-name,
                new-value: new-value,
                votes-for: u0,
                votes-against: u0,
                total-voting-power: u0,
                proposal-block: stacks-block-height,
                executed: false,
                active: true
            }
        )
        
        (var-set governance-proposal-id (+ proposal-id u1))
        
        (ok proposal-id)
    )
)

;; Vote on governance proposal
(define-public (vote-on-proposal (proposal-id uint) (vote bool))
    (let
        (
            (proposal-data (unwrap! (map-get? governance-proposals { proposal-id: proposal-id }) ERR-NOT-FOUND))
            (voting-power (get-voting-power tx-sender))
            (existing-vote (map-get? governance-votes { proposal-id: proposal-id, voter: tx-sender }))
        )
        (asserts! (> voting-power u0) ERR-INSUFFICIENT-STAKE)
        (asserts! (get active proposal-data) ERR-NOT-FOUND)
        (asserts! (is-none existing-vote) ERR-ALREADY-CLAIMED) ;; Can't vote twice
        
        ;; Record vote
        (map-set governance-votes
            { proposal-id: proposal-id, voter: tx-sender }
            {
                vote: vote,
                voting-power: voting-power,
                vote-timestamp: stacks-block-height
            }
        )
        
        ;; Update proposal vote counts
        (map-set governance-proposals
            { proposal-id: proposal-id }
            (merge proposal-data {
                votes-for: (if vote (+ (get votes-for proposal-data) voting-power) (get votes-for proposal-data)),
                votes-against: (if vote (get votes-against proposal-data) (+ (get votes-against proposal-data) voting-power)),
                total-voting-power: (+ (get total-voting-power proposal-data) voting-power)
            })
        )
        
        (ok true)
    )
)

;; Calculate and assign creator tier
(define-public (calculate-creator-tier-public (creator principal))
    (let
        (
            (creator-data (unwrap! (map-get? creators { creator: creator }) ERR-NOT-FOUND))
            (new-tier (calculate-creator-tier (get total-fitness-score creator-data)))
        )
        (map-set creators
            { creator: creator }
            (merge creator-data {
                current-tier: new-tier,
                governance-power: (/ (get total-fitness-score creator-data) u1000)
            })
        )
        
        (ok new-tier)
    )
)

;; Adjust reward parameters via governance
(define-public (adjust-reward-parameters (proposal-id uint))
    (let
        (
            (proposal-data (unwrap! (map-get? governance-proposals { proposal-id: proposal-id }) ERR-NOT-FOUND))
            (total-votes (+ (get votes-for proposal-data) (get votes-against proposal-data)))
            (approval-percentage (if (> total-votes u0) (/ (* (get votes-for proposal-data) u100) total-votes) u0))
        )
        (asserts! (not (get executed proposal-data)) ERR-ALREADY-CLAIMED)
        (asserts! (>= approval-percentage GOVERNANCE-QUORUM) ERR-UNAUTHORIZED)
        (asserts! (> total-votes u0) ERR-INVALID-INPUT)
        
        ;; Execute parameter change
        (if (is-eq (get parameter-name proposal-data) "base-reward-amount")
            (var-set base-reward-amount (get new-value proposal-data))
            (if (is-eq (get parameter-name proposal-data) "minimum-stake-amount")
                (var-set minimum-stake-amount (get new-value proposal-data))
                true ;; Add more parameters as needed
            )
        )
        
        ;; Mark as executed
        (map-set governance-proposals
            { proposal-id: proposal-id }
            (merge proposal-data {
                executed: true,
                active: false
            })
        )
        
        (ok true)
    )
)

;; Read-only Functions

;; Get creator information
(define-read-only (get-creator-info (creator principal))
    (map-get? creators { creator: creator })
)

;; Get period reward information
(define-read-only (get-period-reward (period uint) (creator principal))
    (map-get? period-rewards { period: period, creator: creator })
)

;; Get governance proposal
(define-read-only (get-governance-proposal (proposal-id uint))
    (map-get? governance-proposals { proposal-id: proposal-id })
)

;; Get stake information
(define-read-only (get-stake-info (staker principal))
    (map-get? stakes { staker: staker })
)

;; Get current reward period
(define-read-only (get-current-period)
    (var-get current-reward-period)
)

;; Get pool balance
(define-read-only (get-pool-balance)
    (var-get total-pool-balance)
)

;; Get creator tier benefits
(define-read-only (get-tier-benefits (tier uint))
    (map-get? tier-benefits { tier: tier })
)

;; Calculate potential reward for creator
(define-read-only (calculate-potential-reward (creator principal) (fitness-contribution uint))
    (match (map-get? creators { creator: creator })
        creator-data
        (let
            (
                (tier (get current-tier creator-data))
                (tier-multiplier (get-tier-multiplier tier))
                (base-reward (var-get base-reward-amount))
                (tier-bonus (/ (* base-reward tier-multiplier) u100))
            )
            (some (+ base-reward tier-bonus))
        )
        (some (var-get base-reward-amount))
    )
)

;; Administrative Functions

;; Advance reward period (admin only)
(define-public (advance-reward-period)
    (begin
        (asserts! (is-eq tx-sender (var-get pool-admin)) ERR-UNAUTHORIZED)
        (var-set current-reward-period (+ (var-get current-reward-period) u1))
        (var-set rewards-distributed-this-period u0)
        (ok (var-get current-reward-period))
    )
)

;; Add funds to reward pool (admin only)
(define-public (add-pool-funds (amount uint))
    (begin
        (asserts! (is-eq tx-sender (var-get pool-admin)) ERR-UNAUTHORIZED)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (var-set total-pool-balance (+ (var-get total-pool-balance) amount))
        (ok (var-get total-pool-balance))
    )
)

;; Transfer admin rights (admin only)
(define-public (transfer-pool-admin (new-admin principal))
    (begin
        (asserts! (is-eq tx-sender (var-get pool-admin)) ERR-UNAUTHORIZED)
        (var-set pool-admin new-admin)
        (ok true)
    )
)

