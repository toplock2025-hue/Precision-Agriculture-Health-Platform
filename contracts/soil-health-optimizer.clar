;; Soil Health Optimizer Contract
;; Smart contract for IoT sensors and AI analysis to optimize soil conditions and reduce chemical inputs

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u1))
(define-constant ERR-SENSOR-NOT-FOUND (err u2))
(define-constant ERR-INVALID-READING (err u3))
(define-constant ERR-INVALID-SENSOR (err u4))
(define-constant ERR-SENSOR-EXISTS (err u5))
(define-constant ERR-INVALID-THRESHOLD (err u6))
(define-constant ERR-NO-RECOMMENDATIONS (err u7))
(define-constant ERR-TREATMENT-NOT-FOUND (err u8))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Sensor types
(define-constant MOISTURE-SENSOR u1)
(define-constant PH-SENSOR u2)
(define-constant NUTRIENT-SENSOR u3)
(define-constant TEMPERATURE-SENSOR u4)

;; Data structures
(define-map sensors 
  { sensor-id: uint }
  {
    owner: principal,
    sensor-type: uint,
    location: { x: int, y: int },
    active: bool,
    last-reading: uint,
    installation-date: uint
  }
)

(define-map sensor-readings
  { sensor-id: uint, reading-id: uint }
  {
    value: int,
    timestamp: uint,
    quality-score: uint,
    weather-condition: (string-ascii 20)
  }
)

(define-map soil-recommendations
  { field-id: uint }
  {
    moisture-target: int,
    ph-target: int,
    nutrient-target: int,
    temperature-target: int,
    irrigation-schedule: uint,
    fertilizer-amount: uint,
    last-updated: uint
  }
)

(define-map treatments
  { treatment-id: uint }
  {
    field-id: uint,
    treatment-type: (string-ascii 50),
    amount: uint,
    application-date: uint,
    effectiveness-score: uint,
    cost: uint,
    applied-by: principal
  }
)

(define-map field-analytics
  { field-id: uint }
  {
    avg-moisture: int,
    avg-ph: int,
    avg-nutrients: int,
    avg-temperature: int,
    health-score: uint,
    yield-prediction: uint,
    risk-level: uint
  }
)

;; Data variables
(define-data-var next-sensor-id uint u1)
(define-data-var next-reading-id uint u1)
(define-data-var next-treatment-id uint u1)
(define-data-var total-sensors uint u0)
(define-data-var total-readings uint u0)

;; Private functions
(define-private (is-authorized (caller principal))
  (or (is-eq caller CONTRACT-OWNER)
      (is-some (map-get? sensors { sensor-id: u1 }))) ;; Simplified authorization
)

(define-private (validate-sensor-type (sensor-type uint))
  (or (is-eq sensor-type MOISTURE-SENSOR)
      (is-eq sensor-type PH-SENSOR)
      (is-eq sensor-type NUTRIENT-SENSOR)
      (is-eq sensor-type TEMPERATURE-SENSOR))
)

(define-private (calculate-health-score (moisture int) (ph int) (nutrients int) (temperature int))
  (let
    (
      (moisture-score (if (and (>= moisture 300) (<= moisture 700)) u25 u0))
      (ph-score (if (and (>= ph 60) (<= ph 75)) u25 u0))
      (nutrient-score (if (and (>= nutrients 200) (<= nutrients 800)) u25 u0))
      (temp-score (if (and (>= temperature 150) (<= temperature 300)) u25 u0))
    )
    (+ moisture-score (+ ph-score (+ nutrient-score temp-score)))
  )
)

(define-private (generate-recommendations (field-id uint) (current-moisture int) (current-ph int) (current-nutrients int) (current-temp int))
  (let
    (
      (optimal-moisture (if (< current-moisture 400) 450 current-moisture))
      (optimal-ph (if (< current-ph 65) 68 current-ph))
      (optimal-nutrients (if (< current-nutrients 300) 400 current-nutrients))
      (optimal-temp current-temp)
      (irrigation-needed (if (< current-moisture 300) u1 u0))
      (fertilizer-needed (if (< current-nutrients 200) u50 u0))
    )
    (map-set soil-recommendations
      { field-id: field-id }
      {
        moisture-target: optimal-moisture,
        ph-target: optimal-ph,
        nutrient-target: optimal-nutrients,
        temperature-target: optimal-temp,
        irrigation-schedule: irrigation-needed,
        fertilizer-amount: fertilizer-needed,
        last-updated: stacks-block-height
      }
    )
  )
)

;; Public functions
(define-public (register-sensor (sensor-type uint) (location-x int) (location-y int))
  (let
    (
      (new-sensor-id (var-get next-sensor-id))
    )
    (asserts! (validate-sensor-type sensor-type) ERR-INVALID-SENSOR)
    (asserts! (is-none (map-get? sensors { sensor-id: new-sensor-id })) ERR-SENSOR-EXISTS)
    
    (map-set sensors
      { sensor-id: new-sensor-id }
      {
        owner: tx-sender,
        sensor-type: sensor-type,
        location: { x: location-x, y: location-y },
        active: true,
        last-reading: u0,
        installation-date: stacks-block-height
      }
    )
    
    (var-set next-sensor-id (+ new-sensor-id u1))
    (var-set total-sensors (+ (var-get total-sensors) u1))
    (ok new-sensor-id)
  )
)

(define-public (record-reading (sensor-id uint) (value int) (quality-score uint) (weather (string-ascii 20)))
  (let
    (
      (sensor (unwrap! (map-get? sensors { sensor-id: sensor-id }) ERR-SENSOR-NOT-FOUND))
      (new-reading-id (var-get next-reading-id))
    )
    (asserts! (get active sensor) ERR-SENSOR-NOT-FOUND)
    (asserts! (>= quality-score u1) ERR-INVALID-READING)
    (asserts! (<= quality-score u10) ERR-INVALID-READING)
    
    (map-set sensor-readings
      { sensor-id: sensor-id, reading-id: new-reading-id }
      {
        value: value,
        timestamp: stacks-block-height,
        quality-score: quality-score,
        weather-condition: weather
      }
    )
    
    ;; Update sensor last reading
    (map-set sensors
      { sensor-id: sensor-id }
      (merge sensor { last-reading: stacks-block-height })
    )
    
    (var-set next-reading-id (+ new-reading-id u1))
    (var-set total-readings (+ (var-get total-readings) u1))
    (ok new-reading-id)
  )
)

(define-public (get-recommendations (field-id uint) (moisture int) (ph int) (nutrients int) (temperature int))
  (begin
    (generate-recommendations field-id moisture ph nutrients temperature)
    (ok (unwrap! (map-get? soil-recommendations { field-id: field-id }) ERR-NO-RECOMMENDATIONS))
  )
)

(define-public (update-treatment (field-id uint) (treatment-type (string-ascii 50)) (amount uint) (cost uint))
  (let
    (
      (treatment-id (var-get next-treatment-id))
    )
    (map-set treatments
      { treatment-id: treatment-id }
      {
        field-id: field-id,
        treatment-type: treatment-type,
        amount: amount,
        application-date: stacks-block-height,
        effectiveness-score: u0, ;; To be updated later
        cost: cost,
        applied-by: tx-sender
      }
    )
    
    (var-set next-treatment-id (+ treatment-id u1))
    (ok treatment-id)
  )
)

(define-public (update-field-analytics (field-id uint) (moisture int) (ph int) (nutrients int) (temperature int))
  (let
    (
      (health-score (calculate-health-score moisture ph nutrients temperature))
      (yield-prediction (/ (* health-score u20) u1)) ;; Simplified yield prediction
      (risk-level (if (< health-score u50) u3 (if (< health-score u75) u2 u1)))
    )
    (map-set field-analytics
      { field-id: field-id }
      {
        avg-moisture: moisture,
        avg-ph: ph,
        avg-nutrients: nutrients,
        avg-temperature: temperature,
        health-score: health-score,
        yield-prediction: yield-prediction,
        risk-level: risk-level
      }
    )
    (ok health-score)
  )
)

(define-public (deactivate-sensor (sensor-id uint))
  (let
    (
      (sensor (unwrap! (map-get? sensors { sensor-id: sensor-id }) ERR-SENSOR-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get owner sensor)) ERR-NOT-AUTHORIZED)
    
    (map-set sensors
      { sensor-id: sensor-id }
      (merge sensor { active: false })
    )
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-sensor (sensor-id uint))
  (map-get? sensors { sensor-id: sensor-id })
)

(define-read-only (get-sensor-reading (sensor-id uint) (reading-id uint))
  (map-get? sensor-readings { sensor-id: sensor-id, reading-id: reading-id })
)

(define-read-only (get-field-recommendations (field-id uint))
  (map-get? soil-recommendations { field-id: field-id })
)

(define-read-only (get-treatment (treatment-id uint))
  (map-get? treatments { treatment-id: treatment-id })
)

(define-read-only (get-field-analytics (field-id uint))
  (map-get? field-analytics { field-id: field-id })
)

(define-read-only (get-total-sensors)
  (var-get total-sensors)
)

(define-read-only (get-total-readings)
  (var-get total-readings)
)

(define-read-only (get-contract-info)
  {
    total-sensors: (var-get total-sensors),
    total-readings: (var-get total-readings),
    next-sensor-id: (var-get next-sensor-id),
    contract-owner: CONTRACT-OWNER
  }
)
