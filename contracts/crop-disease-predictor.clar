;; Crop Disease Predictor Contract
;; Computer vision and weather data analysis for early disease detection and targeted treatment

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u1))
(define-constant ERR-INVALID-IMAGE (err u2))
(define-constant ERR-DISEASE-NOT-FOUND (err u3))
(define-constant ERR-INVALID-ANALYSIS (err u4))
(define-constant ERR-TREATMENT-NOT-FOUND (err u5))
(define-constant ERR-INVALID-RISK-LEVEL (err u6))
(define-constant ERR-FIELD-NOT-FOUND (err u7))
(define-constant ERR-WEATHER-DATA-INVALID (err u8))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Disease types
(define-constant FUNGAL-DISEASE u1)
(define-constant BACTERIAL-DISEASE u2)
(define-constant VIRAL-DISEASE u3)
(define-constant PEST-INFESTATION u4)
(define-constant NUTRIENT-DEFICIENCY u5)

;; Risk levels
(define-constant LOW-RISK u1)
(define-constant MEDIUM-RISK u2)
(define-constant HIGH-RISK u3)
(define-constant CRITICAL-RISK u4)

;; Weather conditions
(define-constant SUNNY u1)
(define-constant RAINY u2)
(define-constant CLOUDY u3)
(define-constant HUMID u4)

;; Data structures
(define-map crop-images
  { image-id: uint }
  {
    field-id: uint,
    image-hash: (string-ascii 64),
    timestamp: uint,
    location: { x: int, y: int },
    analysis-status: uint, ;; 0=pending, 1=analyzed, 2=verified
    uploaded-by: principal
  }
)

(define-map disease-analysis
  { analysis-id: uint }
  {
    image-id: uint,
    disease-type: uint,
    confidence-score: uint,
    affected-area: uint,
    severity-level: uint,
    analysis-timestamp: uint,
    verified: bool
  }
)

(define-map weather-data
  { field-id: uint, date: uint }
  {
    temperature: int,
    humidity: uint,
    rainfall: uint,
    wind-speed: uint,
    weather-condition: uint,
    uv-index: uint
  }
)

(define-map disease-predictions
  { prediction-id: uint }
  {
    field-id: uint,
    disease-type: uint,
    risk-level: uint,
    probability: uint,
    factors: (list 5 uint),
    prediction-date: uint,
    valid-until: uint
  }
)

(define-map treatment-recommendations
  { recommendation-id: uint }
  {
    analysis-id: uint,
    treatment-type: (string-ascii 50),
    application-method: (string-ascii 30),
    dosage: uint,
    frequency: uint,
    duration: uint,
    cost-estimate: uint,
    urgency-level: uint
  }
)

(define-map treatment-results
  { result-id: uint }
  {
    recommendation-id: uint,
    field-id: uint,
    applied-treatment: (string-ascii 50),
    application-date: uint,
    effectiveness-score: uint,
    cost-actual: uint,
    side-effects: (string-ascii 100),
    applied-by: principal
  }
)

(define-map field-health-status
  { field-id: uint }
  {
    overall-health: uint,
    disease-count: uint,
    last-inspection: uint,
    risk-score: uint,
    treatment-history: uint,
    yield-impact: int
  }
)

;; Data variables
(define-data-var next-image-id uint u1)
(define-data-var next-analysis-id uint u1)
(define-data-var next-prediction-id uint u1)
(define-data-var next-recommendation-id uint u1)
(define-data-var next-result-id uint u1)
(define-data-var total-analyses uint u0)
(define-data-var total-predictions uint u0)

;; Private functions
(define-private (is-valid-disease-type (disease-type uint))
  (or (is-eq disease-type FUNGAL-DISEASE)
      (is-eq disease-type BACTERIAL-DISEASE)
      (is-eq disease-type VIRAL-DISEASE)
      (is-eq disease-type PEST-INFESTATION)
      (is-eq disease-type NUTRIENT-DEFICIENCY))
)

(define-private (is-valid-risk-level (risk-level uint))
  (or (is-eq risk-level LOW-RISK)
      (is-eq risk-level MEDIUM-RISK)
      (is-eq risk-level HIGH-RISK)
      (is-eq risk-level CRITICAL-RISK))
)

(define-private (calculate-disease-risk (temperature int) (humidity uint) (rainfall uint) (disease-history uint))
  (let
    (
      (temp-risk (if (and (>= temperature 200) (<= temperature 300)) u2 u1))
      (humidity-risk (if (> humidity u70) u3 u1))
      (rain-risk (if (> rainfall u50) u2 u1))
      (history-risk (if (> disease-history u3) u3 u1))
    )
    (+ temp-risk (+ humidity-risk (+ rain-risk history-risk)))
  )
)

(define-private (generate-treatment-recommendation (disease-type uint) (severity uint) (affected-area uint))
  (let
    (
      (base-dosage (if (is-eq disease-type FUNGAL-DISEASE) u100 u80))
      (severity-multiplier (if (> severity u7) u2 u1))
      (area-multiplier (/ affected-area u10))
      (final-dosage (* base-dosage (* severity-multiplier area-multiplier)))
    )
    final-dosage
  )
)

(define-private (update-field-health (field-id uint) (disease-detected bool) (severity uint))
  (let
    (
      (current-health (default-to { overall-health: u100, disease-count: u0, last-inspection: u0, risk-score: u1, treatment-history: u0, yield-impact: 0 }
                                 (map-get? field-health-status { field-id: field-id })))
      (new-disease-count (if disease-detected (+ (get disease-count current-health) u1) (get disease-count current-health)))
      (health-impact (if disease-detected (* severity u5) u0))
      (new-health (if (> health-impact (get overall-health current-health)) u0 (- (get overall-health current-health) health-impact)))
    )
    (map-set field-health-status
      { field-id: field-id }
      {
        overall-health: new-health,
        disease-count: new-disease-count,
        last-inspection: stacks-block-height,
        risk-score: (calculate-disease-risk 250 u80 u30 new-disease-count),
        treatment-history: (get treatment-history current-health),
        yield-impact: (if disease-detected (- 0 (to-int (* severity u2))) 0)
      }
    )
  )
)

;; Public functions
(define-public (upload-crop-image (field-id uint) (image-hash (string-ascii 64)) (location-x int) (location-y int))
  (let
    (
      (new-image-id (var-get next-image-id))
    )
    (map-set crop-images
      { image-id: new-image-id }
      {
        field-id: field-id,
        image-hash: image-hash,
        timestamp: stacks-block-height,
        location: { x: location-x, y: location-y },
        analysis-status: u0,
        uploaded-by: tx-sender
      }
    )
    
    (var-set next-image-id (+ new-image-id u1))
    (ok new-image-id)
  )
)

(define-public (analyze-crop-image (image-id uint) (disease-type uint) (confidence-score uint) (affected-area uint) (severity-level uint))
  (let
    (
      (image (unwrap! (map-get? crop-images { image-id: image-id }) ERR-INVALID-IMAGE))
      (new-analysis-id (var-get next-analysis-id))
    )
    (asserts! (is-valid-disease-type disease-type) ERR-INVALID-ANALYSIS)
    (asserts! (>= confidence-score u1) ERR-INVALID-ANALYSIS)
    (asserts! (<= confidence-score u10) ERR-INVALID-ANALYSIS)
    (asserts! (<= severity-level u10) ERR-INVALID-ANALYSIS)
    
    (map-set disease-analysis
      { analysis-id: new-analysis-id }
      {
        image-id: image-id,
        disease-type: disease-type,
        confidence-score: confidence-score,
        affected-area: affected-area,
        severity-level: severity-level,
        analysis-timestamp: stacks-block-height,
        verified: false
      }
    )
    
    ;; Update image status
    (map-set crop-images
      { image-id: image-id }
      (merge image { analysis-status: u1 })
    )
    
    ;; Update field health
    (update-field-health (get field-id image) true severity-level)
    
    (var-set next-analysis-id (+ new-analysis-id u1))
    (var-set total-analyses (+ (var-get total-analyses) u1))
    (ok new-analysis-id)
  )
)

(define-public (record-weather-data (field-id uint) (date uint) (temperature int) (humidity uint) (rainfall uint) (wind-speed uint) (weather-condition uint) (uv-index uint))
  (begin
    (asserts! (> humidity u0) ERR-WEATHER-DATA-INVALID)
    (asserts! (<= humidity u100) ERR-WEATHER-DATA-INVALID)
    (asserts! (<= uv-index u15) ERR-WEATHER-DATA-INVALID)
    
    (map-set weather-data
      { field-id: field-id, date: date }
      {
        temperature: temperature,
        humidity: humidity,
        rainfall: rainfall,
        wind-speed: wind-speed,
        weather-condition: weather-condition,
        uv-index: uv-index
      }
    )
    (ok true)
  )
)

(define-public (predict-disease-risk (field-id uint) (disease-type uint) (weather-factors (list 5 uint)))
  (let
    (
      (prediction-id (var-get next-prediction-id))
      (base-probability u30)
      (weather-impact (fold + weather-factors u0))
      (final-probability (+ base-probability (/ weather-impact u5)))
      (risk-level (if (> final-probability u80) CRITICAL-RISK
                     (if (> final-probability u60) HIGH-RISK
                        (if (> final-probability u40) MEDIUM-RISK LOW-RISK))))
    )
    (asserts! (is-valid-disease-type disease-type) ERR-INVALID-ANALYSIS)
    
    (map-set disease-predictions
      { prediction-id: prediction-id }
      {
        field-id: field-id,
        disease-type: disease-type,
        risk-level: risk-level,
        probability: final-probability,
        factors: weather-factors,
        prediction-date: stacks-block-height,
        valid-until: (+ stacks-block-height u144) ;; Valid for ~1 day
      }
    )
    
    (var-set next-prediction-id (+ prediction-id u1))
    (var-set total-predictions (+ (var-get total-predictions) u1))
    (ok prediction-id)
  )
)

(define-public (recommend-treatment (analysis-id uint) (treatment-type (string-ascii 50)) (application-method (string-ascii 30)) (urgency-level uint))
  (let
    (
      (analysis (unwrap! (map-get? disease-analysis { analysis-id: analysis-id }) ERR-INVALID-ANALYSIS))
      (recommendation-id (var-get next-recommendation-id))
      (dosage (generate-treatment-recommendation (get disease-type analysis) (get severity-level analysis) (get affected-area analysis)))
    )
    (asserts! (<= urgency-level u4) ERR-INVALID-ANALYSIS)
    
    (map-set treatment-recommendations
      { recommendation-id: recommendation-id }
      {
        analysis-id: analysis-id,
        treatment-type: treatment-type,
        application-method: application-method,
        dosage: dosage,
        frequency: (if (> (get severity-level analysis) u7) u3 u1),
        duration: (if (> (get severity-level analysis) u5) u14 u7),
        cost-estimate: (* dosage u5),
        urgency-level: urgency-level
      }
    )
    
    (var-set next-recommendation-id (+ recommendation-id u1))
    (ok recommendation-id)
  )
)

(define-public (log-treatment-result (recommendation-id uint) (field-id uint) (applied-treatment (string-ascii 50)) (effectiveness-score uint) (cost-actual uint) (side-effects (string-ascii 100)))
  (let
    (
      (result-id (var-get next-result-id))
    )
    (asserts! (is-some (map-get? treatment-recommendations { recommendation-id: recommendation-id })) ERR-TREATMENT-NOT-FOUND)
    (asserts! (<= effectiveness-score u10) ERR-INVALID-ANALYSIS)
    
    (map-set treatment-results
      { result-id: result-id }
      {
        recommendation-id: recommendation-id,
        field-id: field-id,
        applied-treatment: applied-treatment,
        application-date: stacks-block-height,
        effectiveness-score: effectiveness-score,
        cost-actual: cost-actual,
        side-effects: side-effects,
        applied-by: tx-sender
      }
    )
    
    ;; Update field health based on treatment effectiveness
    (let
      (
        (current-health (default-to { overall-health: u50, disease-count: u1, last-inspection: stacks-block-height, risk-score: u2, treatment-history: u0, yield-impact: -10 }
                                   (map-get? field-health-status { field-id: field-id })))
        (health-improvement (* effectiveness-score u3))
        (new-treatment-count (+ (get treatment-history current-health) u1))
      )
      (map-set field-health-status
        { field-id: field-id }
        (merge current-health {
          overall-health: (+ (get overall-health current-health) health-improvement),
          treatment-history: new-treatment-count,
          yield-impact: (+ (get yield-impact current-health) (to-int effectiveness-score))
        })
      )
    )
    
    (var-set next-result-id (+ result-id u1))
    (ok result-id)
  )
)

;; Read-only functions
(define-read-only (get-crop-image (image-id uint))
  (map-get? crop-images { image-id: image-id })
)

(define-read-only (get-disease-analysis (analysis-id uint))
  (map-get? disease-analysis { analysis-id: analysis-id })
)

(define-read-only (get-weather-data (field-id uint) (date uint))
  (map-get? weather-data { field-id: field-id, date: date })
)

(define-read-only (get-disease-prediction (prediction-id uint))
  (map-get? disease-predictions { prediction-id: prediction-id })
)

(define-read-only (get-treatment-recommendation (recommendation-id uint))
  (map-get? treatment-recommendations { recommendation-id: recommendation-id })
)

(define-read-only (get-treatment-result (result-id uint))
  (map-get? treatment-results { result-id: result-id })
)

(define-read-only (get-field-health-status (field-id uint))
  (map-get? field-health-status { field-id: field-id })
)

(define-read-only (get-total-analyses)
  (var-get total-analyses)
)

(define-read-only (get-total-predictions)
  (var-get total-predictions)
)

(define-read-only (get-contract-stats)
  {
    total-images: (- (var-get next-image-id) u1),
    total-analyses: (var-get total-analyses),
    total-predictions: (var-get total-predictions),
    total-recommendations: (- (var-get next-recommendation-id) u1),
    total-results: (- (var-get next-result-id) u1),
    contract-owner: CONTRACT-OWNER
  }
)
