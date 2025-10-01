;; Meme Fitness Oracle
;; Measures memetic fitness and cultural impact through multi-dimensional analysis
;; This contract serves as the core intelligence for evaluating and scoring cultural content

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-INVALID-INPUT (err u102))
(define-constant ERR-INSUFFICIENT-BALANCE (err u103))
(define-constant ERR-ALREADY-EXISTS (err u104))

;; Fitness scoring constants
(define-constant MAX-FITNESS-SCORE u10000)
(define-constant MIN-FITNESS-SCORE u0)
(define-constant DECAY-FACTOR u50) ;; 0.5% decay per block
(define-constant VALIDATION-THRESHOLD u3)
(define-constant SCORE-PRECISION u100)

;; Data Variables
(define-data-var oracle-admin principal CONTRACT-OWNER)
(define-data-var total-memes-evaluated uint u0)
(define-data-var evaluation-fee uint u1000000) ;; 1 STX in microSTX
(define-data-var next-meme-id uint u1)
(define-data-var contract-active bool true)

;; Data Maps

;; Core meme data structure
(define-map memes
    { meme-id: uint }
    {
        creator: principal,
        content-hash: (buff 32),
        timestamp: uint,
        viral-potential: uint,
        cultural-alignment: uint,
        positive-impact: uint,
        longevity-index: uint,
        diversity-contribution: uint,
        fitness-score: uint,
        validation-count: uint,
        active: bool
    }
)

;; Historical fitness evolution tracking
(define-map fitness-evolution
    { meme-id: uint, block-height: uint }
    {
        fitness-score: uint,
        viral-momentum: uint,
        cultural-penetration: uint,
        impact-multiplier: uint
    }
)

;; Validator reputation and stakes
(define-map validators
    { validator: principal }
    {
        reputation-score: uint,
        total-validations: uint,
        accurate-predictions: uint,
        stake-amount: uint,
        last-validation: uint
    }
)

;; Meme validation records
(define-map meme-validations
    { meme-id: uint, validator: principal }
    {
        fitness-prediction: uint,
        viral-prediction: uint,
        cultural-score: uint,
        validation-timestamp: uint,
        confidence-level: uint
    }
)

;; Cultural trend tracking
(define-map cultural-trends
    { trend-category: (string-ascii 50), time-period: uint }
    {
        trend-strength: uint,
        meme-count: uint,
        average-fitness: uint,
        momentum-score: uint
    }
)

;; Predictive model parameters
(define-map prediction-models
    { model-id: uint }
    {
        model-name: (string-ascii 100),
        accuracy-rate: uint,
        weight-viral: uint,
        weight-cultural: uint,
        weight-impact: uint,
        weight-longevity: uint,
        active: bool
    }
)

;; Private Functions

;; Calculate weighted fitness score using multiple dimensions
(define-private (calculate-fitness-score 
    (viral uint) 
    (cultural uint) 
    (impact uint) 
    (longevity uint) 
    (diversity uint)
    )
    (let
        (
            (weighted-viral (* viral u25))
            (weighted-cultural (* cultural u20))
            (weighted-impact (* impact u30))
            (weighted-longevity (* longevity u15))
            (weighted-diversity (* diversity u10))
            (total-score (+ weighted-viral (+ weighted-cultural (+ weighted-impact (+ weighted-longevity weighted-diversity)))))
        )
        (if (<= total-score MAX-FITNESS-SCORE)
            total-score
            MAX-FITNESS-SCORE
        )
    )
)

;; Apply time decay to fitness scores
(define-private (apply-time-decay (original-score uint) (blocks-passed uint))
    (let
        (
            (decay-amount (* blocks-passed DECAY-FACTOR))
            (decayed-score (if (> decay-amount original-score) u0 (- original-score decay-amount)))
        )
        decayed-score
    )
)

;; Validate fitness score ranges
(define-private (validate-score (score uint))
    (and (>= score MIN-FITNESS-SCORE) (<= score MAX-FITNESS-SCORE))
)

;; Calculate viral potential based on engagement metrics
(define-private (calculate-viral-potential (engagement uint) (velocity uint) (reach uint))
    (let
        (
            (base-viral (* engagement u40))
            (velocity-boost (* velocity u35))
            (reach-multiplier (* reach u25))
            (total-viral (+ base-viral (+ velocity-boost reach-multiplier)))
        )
        (if (<= total-viral MAX-FITNESS-SCORE)
            total-viral
            MAX-FITNESS-SCORE
        )
    )
)

;; Update validator reputation based on prediction accuracy
(define-private (update-validator-reputation (validator principal) (accurate bool))
    (match (map-get? validators { validator: validator })
        validator-data
        (let
            (
                (new-total (+ (get total-validations validator-data) u1))
                (new-accurate (if accurate (+ (get accurate-predictions validator-data) u1) (get accurate-predictions validator-data)))
                (new-reputation (/ (* new-accurate u10000) new-total))
            )
            (map-set validators
                { validator: validator }
                (merge validator-data {
                    total-validations: new-total,
                    accurate-predictions: new-accurate,
                    reputation-score: new-reputation,
                    last-validation: stacks-block-height
                })
            )
        )
        ;; Create new validator entry
        (map-set validators
            { validator: validator }
            {
                reputation-score: (if accurate u10000 u0),
                total-validations: u1,
                accurate-predictions: (if accurate u1 u0),
                stake-amount: u0,
                last-validation: stacks-block-height
            }
        )
    )
)

;; Public Functions

;; Submit meme for fitness evaluation
(define-public (submit-meme-for-evaluation
    (content-hash (buff 32))
    (initial-viral uint)
    (initial-cultural uint)
    (initial-impact uint)
    (initial-longevity uint)
    (initial-diversity uint)
    )
    (let
        (
            (meme-id (var-get next-meme-id))
            (fitness-score (calculate-fitness-score initial-viral initial-cultural initial-impact initial-longevity initial-diversity))
        )
        (asserts! (var-get contract-active) ERR-UNAUTHORIZED)
        (asserts! (validate-score initial-viral) ERR-INVALID-INPUT)
        (asserts! (validate-score initial-cultural) ERR-INVALID-INPUT)
        (asserts! (validate-score initial-impact) ERR-INVALID-INPUT)
        (asserts! (validate-score initial-longevity) ERR-INVALID-INPUT)
        (asserts! (validate-score initial-diversity) ERR-INVALID-INPUT)
        
        ;; Pay evaluation fee
        (try! (stx-transfer? (var-get evaluation-fee) tx-sender (var-get oracle-admin)))
        
        ;; Store meme data
        (map-set memes
            { meme-id: meme-id }
            {
                creator: tx-sender,
                content-hash: content-hash,
                timestamp: stacks-block-height,
                viral-potential: initial-viral,
                cultural-alignment: initial-cultural,
                positive-impact: initial-impact,
                longevity-index: initial-longevity,
                diversity-contribution: initial-diversity,
                fitness-score: fitness-score,
                validation-count: u0,
                active: true
            }
        )
        
        ;; Store initial fitness evolution
        (map-set fitness-evolution
            { meme-id: meme-id, block-height: stacks-block-height }
            {
                fitness-score: fitness-score,
                viral-momentum: initial-viral,
                cultural-penetration: initial-cultural,
                impact-multiplier: initial-impact
            }
        )
        
        ;; Update counters
        (var-set next-meme-id (+ meme-id u1))
        (var-set total-memes-evaluated (+ (var-get total-memes-evaluated) u1))
        
        (ok meme-id)
    )
)

;; Validate meme fitness with community consensus
(define-public (validate-meme-fitness
    (meme-id uint)
    (fitness-prediction uint)
    (viral-prediction uint)
    (cultural-score uint)
    (confidence-level uint)
    )
    (let
        (
            (meme-data (unwrap! (map-get? memes { meme-id: meme-id }) ERR-NOT-FOUND))
        )
        (asserts! (validate-score fitness-prediction) ERR-INVALID-INPUT)
        (asserts! (validate-score viral-prediction) ERR-INVALID-INPUT)
        (asserts! (validate-score cultural-score) ERR-INVALID-INPUT)
        (asserts! (<= confidence-level u100) ERR-INVALID-INPUT)
        (asserts! (get active meme-data) ERR-NOT-FOUND)
        
        ;; Store validation
        (map-set meme-validations
            { meme-id: meme-id, validator: tx-sender }
            {
                fitness-prediction: fitness-prediction,
                viral-prediction: viral-prediction,
                cultural-score: cultural-score,
                validation-timestamp: stacks-block-height,
                confidence-level: confidence-level
            }
        )
        
        ;; Update meme validation count
        (map-set memes
            { meme-id: meme-id }
            (merge meme-data {
                validation-count: (+ (get validation-count meme-data) u1)
            })
        )
        
        ;; Update validator reputation
        (update-validator-reputation tx-sender true)
        
        (ok true)
    )
)

;; Update meme fitness based on real-world performance
(define-public (update-meme-fitness
    (meme-id uint)
    (new-viral uint)
    (new-cultural uint)
    (new-impact uint)
    (performance-multiplier uint)
    )
    (let
        (
            (meme-data (unwrap! (map-get? memes { meme-id: meme-id }) ERR-NOT-FOUND))
            (blocks-passed (- stacks-block-height (get timestamp meme-data)))
            (decayed-score (apply-time-decay (get fitness-score meme-data) blocks-passed))
            (new-fitness (calculate-fitness-score new-viral new-cultural new-impact (get longevity-index meme-data) (get diversity-contribution meme-data)))
            (performance-adjusted (/ (* new-fitness performance-multiplier) u100))
        )
        (asserts! (validate-score new-viral) ERR-INVALID-INPUT)
        (asserts! (validate-score new-cultural) ERR-INVALID-INPUT)
        (asserts! (validate-score new-impact) ERR-INVALID-INPUT)
        (asserts! (get active meme-data) ERR-NOT-FOUND)
        
        ;; Only meme creator or oracle admin can update
        (asserts! (or (is-eq tx-sender (get creator meme-data)) (is-eq tx-sender (var-get oracle-admin))) ERR-UNAUTHORIZED)
        
        ;; Update meme fitness
        (map-set memes
            { meme-id: meme-id }
            (merge meme-data {
                viral-potential: new-viral,
                cultural-alignment: new-cultural,
                positive-impact: new-impact,
                fitness-score: performance-adjusted
            })
        )
        
        ;; Record fitness evolution
        (map-set fitness-evolution
            { meme-id: meme-id, block-height: stacks-block-height }
            {
                fitness-score: performance-adjusted,
                viral-momentum: new-viral,
                cultural-penetration: new-cultural,
                impact-multiplier: performance-multiplier
            }
        )
        
        (ok performance-adjusted)
    )
)

;; Track cultural evolution trends
(define-public (track-cultural-trend
    (category (string-ascii 50))
    (trend-strength uint)
    (momentum-score uint)
    )
    (let
        (
            (time-period (/ stacks-block-height u1000)) ;; Group by thousands of blocks
            (existing-trend (map-get? cultural-trends { trend-category: category, time-period: time-period }))
        )
        (asserts! (validate-score trend-strength) ERR-INVALID-INPUT)
        (asserts! (validate-score momentum-score) ERR-INVALID-INPUT)
        
        (match existing-trend
            trend-data
            ;; Update existing trend
            (map-set cultural-trends
                { trend-category: category, time-period: time-period }
                (merge trend-data {
                    trend-strength: (/ (+ trend-strength (get trend-strength trend-data)) u2),
                    meme-count: (+ (get meme-count trend-data) u1),
                    momentum-score: momentum-score
                })
            )
            ;; Create new trend entry
            (map-set cultural-trends
                { trend-category: category, time-period: time-period }
                {
                    trend-strength: trend-strength,
                    meme-count: u1,
                    average-fitness: u0,
                    momentum-score: momentum-score
                }
            )
        )
        
        (ok true)
    )
)

;; Predict viral potential using advanced algorithms
(define-public (predict-viral-potential
    (content-hash (buff 32))
    (engagement-rate uint)
    (velocity-score uint)
    (network-reach uint)
    (cultural-context uint)
    )
    (let
        (
            (base-viral (calculate-viral-potential engagement-rate velocity-score network-reach))
            (cultural-boost (/ (* base-viral cultural-context) u100))
            (final-prediction (+ base-viral cultural-boost))
        )
        (asserts! (validate-score engagement-rate) ERR-INVALID-INPUT)
        (asserts! (validate-score velocity-score) ERR-INVALID-INPUT)
        (asserts! (validate-score network-reach) ERR-INVALID-INPUT)
        (asserts! (<= cultural-context u200) ERR-INVALID-INPUT) ;; Allow 200% cultural boost
        
        (ok (if (<= final-prediction MAX-FITNESS-SCORE) final-prediction MAX-FITNESS-SCORE))
    )
)

;; Read-only functions

;; Get meme fitness data
(define-read-only (get-meme-fitness (meme-id uint))
    (map-get? memes { meme-id: meme-id })
)

;; Get fitness evolution history
(define-read-only (get-fitness-evolution (meme-id uint) (block-height-param uint))
    (map-get? fitness-evolution { meme-id: meme-id, block-height: block-height-param })
)

;; Get validator information
(define-read-only (get-validator-info (validator principal))
    (map-get? validators { validator: validator })
)

;; Get cultural trend data
(define-read-only (get-cultural-trend (category (string-ascii 50)) (time-period uint))
    (map-get? cultural-trends { trend-category: category, time-period: time-period })
)

;; Get total memes evaluated
(define-read-only (get-total-memes-evaluated)
    (var-get total-memes-evaluated)
)

;; Get current evaluation fee
(define-read-only (get-evaluation-fee)
    (var-get evaluation-fee)
)

;; Get contract status
(define-read-only (get-contract-status)
    (var-get contract-active)
)

;; Administrative functions

;; Set evaluation fee (admin only)
(define-public (set-evaluation-fee (new-fee uint))
    (begin
        (asserts! (is-eq tx-sender (var-get oracle-admin)) ERR-UNAUTHORIZED)
        (var-set evaluation-fee new-fee)
        (ok true)
    )
)

;; Toggle contract active status (admin only)
(define-public (toggle-contract-status)
    (begin
        (asserts! (is-eq tx-sender (var-get oracle-admin)) ERR-UNAUTHORIZED)
        (var-set contract-active (not (var-get contract-active)))
        (ok (var-get contract-active))
    )
)

;; Transfer admin rights (admin only)
(define-public (transfer-admin (new-admin principal))
    (begin
        (asserts! (is-eq tx-sender (var-get oracle-admin)) ERR-UNAUTHORIZED)
        (var-set oracle-admin new-admin)
        (ok true)
    )
)

