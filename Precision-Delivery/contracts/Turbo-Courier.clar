;; Autonomous Fleet Delivery System Smart Contract
;; A decentralized logistics platform that coordinates autonomous vehicle deliveries
;; with smart escrow, real-time tracking, and trustless payment settlement

;; Error constants for operation failures
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-PACKAGE-NOT-FOUND (err u101))
(define-constant ERR-INVALID-STATUS-TRANSITION (err u102))
(define-constant ERR-INSUFFICIENT-PAYMENT-FUNDS (err u103))
(define-constant ERR-DUPLICATE-TRANSACTION (err u104))
(define-constant ERR-INVALID-COORDINATES (err u105))
(define-constant ERR-VEHICLE-UNAVAILABLE (err u106))
(define-constant ERR-VEHICLE-NOT-REGISTERED (err u107))
(define-constant ERR-ROUTE-NOT-FOUND (err u108))
(define-constant ERR-INVALID-CAPACITY (err u109))
(define-constant ERR-DEADLINE-EXPIRED (err u110))
(define-constant ERR-INVALID-PARAMETERS (err u111))
(define-constant ERR-AMOUNT-TOO-LARGE (err u112))
(define-constant ERR-INVALID-DIMENSIONS (err u113))

;; Package delivery lifecycle stages
(define-constant package-status-pending u0)
(define-constant package-status-collected u1)
(define-constant package-status-in-transit u2)
(define-constant package-status-delivering u3)
(define-constant package-status-delivered u4)
(define-constant package-status-failed u5)
(define-constant package-status-cancelled u6)

;; Autonomous delivery vehicle categories
(define-constant vehicle-type-drone u0)
(define-constant vehicle-type-truck u1)
(define-constant vehicle-type-robot u2)

;; System configuration limits
(define-constant max-insured-value u1000000000)
(define-constant max-weight-capacity u100000)
(define-constant max-dimension-size u10000)
(define-constant max-transaction-amount u1000000000)
(define-constant max-analytics-value u1000000000)

;; Platform administration
(define-data-var contract-owner principal tx-sender)
(define-data-var next-package-id uint u1)
(define-data-var next-vehicle-id uint u1)
(define-data-var next-route-id uint u1)
(define-data-var total-packages-created uint u0)
(define-data-var total-deliveries-completed uint u0)
(define-data-var platform-fee-percentage uint u250)

;; Package tracking and details
(define-map packages
  { package-id: uint }
  {
    sender: principal,
    recipient: principal,
    pickup-location: { lat: int, lon: int },
    dropoff-location: { lat: int, lon: int },
    weight-grams: uint,
    dimensions: { length: uint, width: uint, height: uint },
    declared-value: uint,
    delivery-fee: uint,
    insurance-fee: uint,
    current-status: uint,
    assigned-vehicle: (optional uint),
    assigned-route: (optional uint),
    created-at: uint,
    pickup-deadline: uint,
    delivery-deadline: uint,
    completed-at: (optional uint),
    special-instructions: (string-ascii 256)
  }
)

;; Fleet vehicle registry
(define-map vehicles
  { vehicle-id: uint }
  {
    vehicle-type: uint,
    current-location: { lat: int, lon: int },
    max-capacity-grams: uint,
    current-load-grams: uint,
    battery-level: uint,
    status: uint,
    operator: principal,
    last-maintenance: uint,
    total-deliveries: uint,
    performance-score: uint
  }
)

;; Delivery route planning
(define-map routes
  { route-id: uint }
  {
    vehicle-id: uint,
    package-list: (list 50 uint),
    waypoints: (list 50 { lat: int, lon: int }),
    total-distance: uint,
    estimated-duration: uint,
    actual-duration: (optional uint),
    route-cost: uint,
    route-status: uint,
    planned-at: uint,
    started-at: (optional uint),
    completed-at: (optional uint)
  }
)

;; Payment escrow management
(define-map payment-escrow
  { package-id: uint }
  { escrowed-amount: uint, released: bool }
)

;; Customer account profiles
(define-map customer-accounts
  { customer: principal }
  {
    packages-sent: uint,
    packages-received: uint,
    reputation-score: uint,
    delivery-window: { start-hour: uint, end-hour: uint },
    notification-preferences: uint
  }
)

;; Vehicle operator accounts
(define-map operator-accounts
  { operator: principal }
  {
    vehicle-fleet: (list 10 uint),
    completed-deliveries: uint,
    success-rate: uint,
    total-earnings: uint,
    active-status: bool
  }
)

;; Daily analytics tracking
(define-map daily-analytics
  { date: uint }
  {
    packages-created: uint,
    packages-delivered: uint,
    revenue-generated: uint,
    avg-delivery-time: uint,
    success-rate: uint
  }
)

;; Check if caller is contract administrator
(define-private (is-contract-admin)
  (is-eq tx-sender (var-get contract-owner))
)

;; Verify caller has access rights to package
(define-private (has-package-access (pkg-id uint))
  (match (map-get? packages { package-id: pkg-id })
    pkg (or 
      (is-eq tx-sender (get sender pkg))
      (is-eq tx-sender (get recipient pkg))
      (is-contract-admin)
    )
    false
  )
)

;; Verify caller operates the specified vehicle
(define-private (operates-vehicle (veh-id uint))
  (match (map-get? vehicles { vehicle-id: veh-id })
    veh (or
      (is-eq tx-sender (get operator veh))
      (is-contract-admin)
    )
    false
  )
)

;; Validate package value is within limits
(define-private (is-valid-value (value uint))
  (and (> value u0) (<= value max-insured-value))
)

;; Validate package weight
(define-private (is-valid-weight (weight uint))
  (and (> weight u0) (<= weight max-weight-capacity))
)

;; Validate package dimensions
(define-private (are-valid-dimensions (dims { length: uint, width: uint, height: uint }))
  (and 
    (> (get length dims) u0)
    (> (get width dims) u0)
    (> (get height dims) u0)
    (<= (get length dims) max-dimension-size)
    (<= (get width dims) max-dimension-size)
    (<= (get height dims) max-dimension-size)
  )
)

;; Validate transaction amount
(define-private (is-valid-transaction (amount uint))
  (and (> amount u0) (<= amount max-transaction-amount))
)

;; Validate analytics metric value
(define-private (is-valid-metric (value uint))
  (<= value max-analytics-value)
)

;; Check package exists in system
(define-private (package-exists (pkg-id uint))
  (and (> pkg-id u0) (< pkg-id (var-get next-package-id)))
)

;; Check vehicle is registered
(define-private (vehicle-exists (veh-id uint))
  (and (> veh-id u0) (< veh-id (var-get next-vehicle-id)))
)

;; Check route exists
(define-private (route-exists (rt-id uint))
  (and (> rt-id u0) (< rt-id (var-get next-route-id)))
)

;; Validate status code
(define-private (is-valid-status (status uint))
  (<= status package-status-cancelled)
)

;; Ensure recipient is not sender
(define-private (is-different-recipient (recipient principal))
  (not (is-eq recipient tx-sender))
)

;; Validate operator address
(define-private (is-valid-operator (operator principal))
  (not (is-eq operator 'SP000000000000000000002Q6VF78))
)

;; Validate instruction text length
(define-private (is-valid-instruction (text (string-ascii 256)))
  (<= (len text) u256)
)

;; Calculate distance between two coordinates
(define-private (calculate-distance (start { lat: int, lon: int }) (end { lat: int, lon: int }))
  (let (
    (lat-diff (- (get lat end) (get lat start)))
    (lon-diff (- (get lon end) (get lon start)))
  )
    (+ (if (>= lat-diff 0) (to-uint lat-diff) (to-uint (- lat-diff)))
       (if (>= lon-diff 0) (to-uint lon-diff) (to-uint (- lon-diff))))
  )
)

;; Calculate delivery fee based on distance and weight
(define-private (calculate-delivery-fee (distance uint) (weight uint) (priority uint))
  (let (
    (base-distance-cost (* distance u10))
    (base-weight-cost (* weight u5))
    (priority-multiplier (if (> priority u0) (+ u100 (* priority u50)) u100))
  )
    (/ (* (+ base-distance-cost base-weight-cost) priority-multiplier) u100)
  )
)

;; Calculate insurance premium
(define-private (calculate-insurance-premium (insured-value uint))
  (/ (* insured-value u200) u10000)
)

;; Validate coordinate bounds
(define-private (are-valid-coordinates (coords { lat: int, lon: int }))
  (and 
    (>= (get lat coords) -1000000)
    (<= (get lat coords) 1000000)
    (>= (get lon coords) -1000000)
    (<= (get lon coords) 1000000)
  )
)

;; Get current block height for timestamps
(define-private (get-current-block)
  block-height
)

;; Create new package delivery order
(define-public (create-package 
  (recipient principal)
  (pickup-coords { lat: int, lon: int })
  (dropoff-coords { lat: int, lon: int })
  (weight uint)
  (dims { length: uint, width: uint, height: uint })
  (value uint)
  (pickup-by uint)
  (deliver-by uint)
  (instructions (string-ascii 256))
)
  (let (
    (pkg-id (var-get next-package-id))
    (distance (calculate-distance pickup-coords dropoff-coords))
    (fee (calculate-delivery-fee distance weight u0))
    (now (get-current-block))
  )
    ;; Input validation
    (asserts! (is-different-recipient recipient) ERR-INVALID-PARAMETERS)
    (asserts! (are-valid-coordinates pickup-coords) ERR-INVALID-COORDINATES)
    (asserts! (are-valid-coordinates dropoff-coords) ERR-INVALID-COORDINATES)
    (asserts! (> pickup-by now) ERR-DEADLINE-EXPIRED)
    (asserts! (> deliver-by pickup-by) ERR-DEADLINE-EXPIRED)
    (asserts! (is-valid-weight weight) ERR-INVALID-CAPACITY)
    (asserts! (are-valid-dimensions dims) ERR-INVALID-DIMENSIONS)
    (asserts! (is-valid-value value) ERR-AMOUNT-TOO-LARGE)
    (asserts! (is-valid-instruction instructions) ERR-INVALID-PARAMETERS)
    
    (let (
      (insurance (calculate-insurance-premium value))
      (total-payment (+ fee insurance))
    )
      ;; Transfer payment to contract escrow
      (try! (stx-transfer? total-payment tx-sender (as-contract tx-sender)))
      
      ;; Store package details
      (map-set packages
        { package-id: pkg-id }
        {
          sender: tx-sender,
          recipient: recipient,
          pickup-location: pickup-coords,
          dropoff-location: dropoff-coords,
          weight-grams: weight,
          dimensions: dims,
          declared-value: value,
          delivery-fee: fee,
          insurance-fee: insurance,
          current-status: package-status-pending,
          assigned-vehicle: none,
          assigned-route: none,
          created-at: now,
          pickup-deadline: pickup-by,
          delivery-deadline: deliver-by,
          completed-at: none,
          special-instructions: instructions
        }
      )
      
      ;; Initialize escrow record
      (map-set payment-escrow
        { package-id: pkg-id }
        { escrowed-amount: total-payment, released: false }
      )
      
      ;; Update counters
      (var-set next-package-id (+ pkg-id u1))
      (var-set total-packages-created (+ (var-get total-packages-created) u1))
      
      ;; Update sender statistics
      (update-sender-stats tx-sender)
      
      (ok pkg-id)
    )
  )
)

;; Update package delivery status
(define-public (update-package-status (pkg-id uint) (new-status uint))
  (let (
    (now (get-current-block))
  )
    ;; Validate inputs
    (asserts! (package-exists pkg-id) ERR-INVALID-PARAMETERS)
    (asserts! (is-valid-status new-status) ERR-INVALID-STATUS-TRANSITION)
    
    (let (
      (pkg (unwrap! (map-get? packages { package-id: pkg-id }) ERR-PACKAGE-NOT-FOUND))
    )
      ;; Authorization check
      (asserts! (or (is-contract-admin) 
                    (has-package-access pkg-id)
                    (match (get assigned-vehicle pkg)
                      veh-id (operates-vehicle veh-id)
                      false
                    )) ERR-UNAUTHORIZED-ACCESS)
      
      ;; Update status
      (map-set packages
        { package-id: pkg-id }
        (merge pkg {
          current-status: new-status,
          completed-at: (if (is-eq new-status package-status-delivered) 
                          (some now) 
                          (get completed-at pkg))
        })
      )
      
      ;; Handle delivery completion
      (if (is-eq new-status package-status-delivered)
        (begin
          (try! (complete-delivery pkg-id))
          (var-set total-deliveries-completed (+ (var-get total-deliveries-completed) u1))
        )
        true
      )
      
      (ok true)
    )
  )
)

;; Process payment upon delivery completion
(define-private (complete-delivery (pkg-id uint))
  (let (
    (pkg (unwrap! (map-get? packages { package-id: pkg-id }) ERR-PACKAGE-NOT-FOUND))
    (escrow (unwrap! (map-get? payment-escrow { package-id: pkg-id }) ERR-PACKAGE-NOT-FOUND))
    (operator-payment (get delivery-fee pkg))
    (platform-cut (/ (* operator-payment (var-get platform-fee-percentage)) u10000))
    (operator-net (- operator-payment platform-cut))
  )
    (asserts! (not (get released escrow)) ERR-DUPLICATE-TRANSACTION)
    
    ;; Pay vehicle operator
    (match (get assigned-vehicle pkg)
      veh-id 
        (match (map-get? vehicles { vehicle-id: veh-id })
          veh
            (try! (as-contract (stx-transfer? operator-net tx-sender (get operator veh))))
          false
        )
      false
    )
    
    ;; Mark escrow released
    (map-set payment-escrow
      { package-id: pkg-id }
      (merge escrow { released: true })
    )
    
    ;; Update recipient stats
    (update-recipient-stats (get recipient pkg))
    
    (ok true)
  )
)

;; Register new autonomous vehicle
(define-public (register-vehicle 
  (veh-type uint)
  (location { lat: int, lon: int })
  (capacity uint)
  (operator principal)
)
  (let (
    (veh-id (var-get next-vehicle-id))
    (now (get-current-block))
  )
    ;; Validate inputs
    (asserts! (is-contract-admin) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (are-valid-coordinates location) ERR-INVALID-COORDINATES)
    (asserts! (<= veh-type vehicle-type-robot) ERR-INVALID-STATUS-TRANSITION)
    (asserts! (> capacity u0) ERR-INVALID-CAPACITY)
    (asserts! (is-valid-operator operator) ERR-INVALID-PARAMETERS)
    
    ;; Create vehicle record
    (map-set vehicles
      { vehicle-id: veh-id }
      {
        vehicle-type: veh-type,
        current-location: location,
        max-capacity-grams: capacity,
        current-load-grams: u0,
        battery-level: u100,
        status: u0,
        operator: operator,
        last-maintenance: now,
        total-deliveries: u0,
        performance-score: u100
      }
    )
    
    ;; Link vehicle to operator
    (add-vehicle-to-operator operator veh-id)
    
    (var-set next-vehicle-id (+ veh-id u1))
    (ok veh-id)
  )
)

;; Update vehicle location
(define-public (update-vehicle-location (veh-id uint) (new-location { lat: int, lon: int }))
  (begin
    ;; Validate inputs
    (asserts! (vehicle-exists veh-id) ERR-INVALID-PARAMETERS)
    (asserts! (operates-vehicle veh-id) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (are-valid-coordinates new-location) ERR-INVALID-COORDINATES)
    
    (let (
      (veh (unwrap! (map-get? vehicles { vehicle-id: veh-id }) ERR-VEHICLE-NOT-REGISTERED))
    )
      (map-set vehicles
        { vehicle-id: veh-id }
        (merge veh { current-location: new-location })
      )
      
      (ok true)
    )
  )
)

;; Update vehicle status and battery
(define-public (update-vehicle-state (veh-id uint) (new-status uint) (battery uint))
  (begin
    ;; Validate inputs
    (asserts! (vehicle-exists veh-id) ERR-INVALID-PARAMETERS)
    (asserts! (operates-vehicle veh-id) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (<= new-status u3) ERR-INVALID-STATUS-TRANSITION)
    (asserts! (<= battery u100) ERR-INVALID-STATUS-TRANSITION)
    
    (let (
      (veh (unwrap! (map-get? vehicles { vehicle-id: veh-id }) ERR-VEHICLE-NOT-REGISTERED))
    )
      (map-set vehicles
        { vehicle-id: veh-id }
        (merge veh { 
          status: new-status,
          battery-level: battery
        })
      )
      
      (ok true)
    )
  )
)

;; Link package to route
(define-private (assign-package-to-route (pkg-id uint))
  (match (map-get? packages { package-id: pkg-id })
    pkg
      (map-set packages
        { package-id: pkg-id }
        (merge pkg { assigned-route: (some (- (var-get next-route-id) u1)) })
      )
    false
  )
)

;; Create delivery route
(define-public (create-route 
  (veh-id uint)
  (pkg-list (list 50 uint))
  (waypoint-list (list 50 { lat: int, lon: int }))
)
  (let (
    (route-id (var-get next-route-id))
    (now (get-current-block))
  )
    ;; Validate inputs
    (asserts! (vehicle-exists veh-id) ERR-INVALID-PARAMETERS)
    (asserts! (operates-vehicle veh-id) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> (len pkg-list) u0) ERR-INVALID-STATUS-TRANSITION)
    (asserts! (fold check-waypoint-validity waypoint-list true) ERR-INVALID-COORDINATES)
    
    (let (
      (veh (unwrap! (map-get? vehicles { vehicle-id: veh-id }) ERR-VEHICLE-NOT-REGISTERED))
      (distance (calculate-route-distance waypoint-list))
      (duration (/ distance u50))
      (cost (* distance u5))
    )
      (asserts! (is-eq (get status veh) u0) ERR-VEHICLE-UNAVAILABLE)
      
      ;; Create route
      (map-set routes
        { route-id: route-id }
        {
          vehicle-id: veh-id,
          package-list: pkg-list,
          waypoints: waypoint-list,
          total-distance: distance,
          estimated-duration: duration,
          actual-duration: none,
          route-cost: cost,
          route-status: u0,
          planned-at: now,
          started-at: none,
          completed-at: none
        }
      )
      
      ;; Update counter
      (var-set next-route-id (+ route-id u1))
      
      ;; Assign packages
      (map assign-package-to-route pkg-list)
      
      ;; Mark vehicle busy
      (map-set vehicles
        { vehicle-id: veh-id }
        (merge veh { status: u1 })
      )
      
      (ok route-id)
    )
  )
)

;; Validate waypoint coordinates
(define-private (check-waypoint-validity (waypoint { lat: int, lon: int }) (valid bool))
  (and valid (are-valid-coordinates waypoint))
)

;; Calculate total route distance
(define-private (calculate-route-distance (waypoints (list 50 { lat: int, lon: int })))
  (get total (fold sum-waypoint-distances waypoints { prev: none, total: u0 }))
)

;; Sum distances between waypoints
(define-private (sum-waypoint-distances 
  (waypoint { lat: int, lon: int }) 
  (state { prev: (optional { lat: int, lon: int }), total: uint })
)
  (match (get prev state)
    prev-point {
      prev: (some waypoint),
      total: (+ (get total state) (calculate-distance prev-point waypoint))
    }
    {
      prev: (some waypoint),
      total: (get total state)
    }
  )
)

;; Start route execution
(define-public (start-route (route-id uint))
  (let (
    (now (get-current-block))
  )
    ;; Validate inputs
    (asserts! (route-exists route-id) ERR-INVALID-PARAMETERS)
    
    (let (
      (route (unwrap! (map-get? routes { route-id: route-id }) ERR-ROUTE-NOT-FOUND))
    )
      (asserts! (operates-vehicle (get vehicle-id route)) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (is-eq (get route-status route) u0) ERR-INVALID-STATUS-TRANSITION)
      
      ;; Start route
      (map-set routes
        { route-id: route-id }
        (merge route {
          route-status: u1,
          started-at: (some now)
        })
      )
      
      ;; Mark packages as collected
      (map mark-package-collected (get package-list route))
      
      (ok true)
    )
  )
)

;; Mark package as collected
(define-private (mark-package-collected (pkg-id uint))
  (match (map-get? packages { package-id: pkg-id })
    pkg
      (map-set packages
        { package-id: pkg-id }
        (merge pkg { current-status: package-status-collected })
      )
    false
  )
)

;; Update sender statistics
(define-private (update-sender-stats (customer principal))
  (let (
    (profile (default-to 
      { packages-sent: u0, packages-received: u0, reputation-score: u100, 
        delivery-window: { start-hour: u9, end-hour: u17 }, notification-preferences: u7 }
      (map-get? customer-accounts { customer: customer })
    ))
  )
    (map-set customer-accounts
      { customer: customer }
      (merge profile { 
        packages-sent: (+ (get packages-sent profile) u1)
      })
    )
  )
)

;; Update recipient statistics
(define-private (update-recipient-stats (customer principal))
  (let (
    (profile (default-to 
      { packages-sent: u0, packages-received: u0, reputation-score: u100, 
        delivery-window: { start-hour: u9, end-hour: u17 }, notification-preferences: u7 }
      (map-get? customer-accounts { customer: customer })
    ))
  )
    (map-set customer-accounts
      { customer: customer }
      (merge profile { 
        packages-received: (+ (get packages-received profile) u1)
      })
    )
  )
)

;; Add vehicle to operator fleet
(define-private (add-vehicle-to-operator (operator principal) (veh-id uint))
  (let (
    (profile (default-to 
      { vehicle-fleet: (list), completed-deliveries: u0, success-rate: u100, total-earnings: u0, active-status: true }
      (map-get? operator-accounts { operator: operator })
    ))
  )
    (match (as-max-len? (append (get vehicle-fleet profile) veh-id) u10)
      updated-fleet
        (begin
          (map-set operator-accounts
            { operator: operator }
            (merge profile { vehicle-fleet: updated-fleet })
          )
          true
        )
      false
    )
  )
)

;; Get package details
(define-read-only (get-package (pkg-id uint))
  (map-get? packages { package-id: pkg-id })
)

;; Get vehicle details
(define-read-only (get-vehicle (veh-id uint))
  (map-get? vehicles { vehicle-id: veh-id })
)

;; Get route details
(define-read-only (get-route (route-id uint))
  (map-get? routes { route-id: route-id })
)

;; Get customer profile
(define-read-only (get-customer-profile (customer principal))
  (map-get? customer-accounts { customer: customer })
)

;; Get operator profile
(define-read-only (get-operator-profile (operator principal))
  (map-get? operator-accounts { operator: operator })
)

;; Get escrow status
(define-read-only (get-escrow-status (pkg-id uint))
  (map-get? payment-escrow { package-id: pkg-id })
)

;; Get platform statistics
(define-read-only (get-platform-stats)
  {
    total-packages: (var-get total-packages-created),
    total-deliveries: (var-get total-deliveries-completed),
    success-rate: (if (> (var-get total-packages-created) u0)
                    (/ (* (var-get total-deliveries-completed) u100) (var-get total-packages-created))
                    u0),
    next-package-id: (var-get next-package-id),
    next-vehicle-id: (var-get next-vehicle-id),
    next-route-id: (var-get next-route-id)
  }
)

;; Estimate delivery cost
(define-read-only (estimate-delivery 
  (pickup { lat: int, lon: int })
  (dropoff { lat: int, lon: int })
  (weight uint)
  (priority uint)
)
  (let (
    (distance (calculate-distance pickup dropoff))
  )
    (calculate-delivery-fee distance weight priority)
  )
)

;; Update platform fee
(define-public (set-platform-fee (new-fee uint))
  (begin
    (asserts! (is-contract-admin) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (<= new-fee u1000) ERR-INVALID-STATUS-TRANSITION)
    (var-set platform-fee-percentage new-fee)
    (ok true)
  )
)

;; Cancel route
(define-public (cancel-route (route-id uint))
  (begin
    ;; Validate inputs
    (asserts! (route-exists route-id) ERR-INVALID-PARAMETERS)
    (asserts! (is-contract-admin) ERR-UNAUTHORIZED-ACCESS)
    
    (let (
      (route (unwrap! (map-get? routes { route-id: route-id }) ERR-ROUTE-NOT-FOUND))
    )
      ;; Mark route cancelled
      (map-set routes
        { route-id: route-id }
        (merge route { route-status: u3 })
      )
      
      ;; Free vehicle
      (match (map-get? vehicles { vehicle-id: (get vehicle-id route) })
        veh
          (map-set vehicles
            { vehicle-id: (get vehicle-id route) }
            (merge veh { status: u0 })
          )
        false
      )
      
      (ok true)
    )
  )
)

;; Withdraw platform earnings
(define-public (withdraw-earnings (amount uint))
  (begin
    ;; Validate inputs
    (asserts! (is-contract-admin) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-transaction amount) ERR-INVALID-PARAMETERS)
    
    (try! (as-contract (stx-transfer? amount tx-sender (var-get contract-owner))))
    (ok true)
  )
)

;; Refund package payment
(define-public (refund-package (pkg-id uint))
  (begin
    ;; Validate inputs
    (asserts! (package-exists pkg-id) ERR-INVALID-PARAMETERS)
    (asserts! (is-contract-admin) ERR-UNAUTHORIZED-ACCESS)
    
    (let (
      (pkg (unwrap! (map-get? packages { package-id: pkg-id }) ERR-PACKAGE-NOT-FOUND))
      (escrow (unwrap! (map-get? payment-escrow { package-id: pkg-id }) ERR-PACKAGE-NOT-FOUND))
    )
      (asserts! (not (get released escrow)) ERR-DUPLICATE-TRANSACTION)
      
      ;; Return funds to sender
      (try! (as-contract (stx-transfer? (get escrowed-amount escrow) tx-sender (get sender pkg))))
      
      ;; Mark escrow released
      (map-set payment-escrow
        { package-id: pkg-id }
        (merge escrow { released: true })
      )
      
      ;; Cancel package
      (map-set packages
        { package-id: pkg-id }
        (merge pkg { current-status: package-status-cancelled })
      )
      
      (ok true)
    )
  )
)

;; Schedule vehicle maintenance
(define-public (schedule-maintenance (veh-id uint))
  (let (
    (now (get-current-block))
  )
    ;; Validate inputs
    (asserts! (vehicle-exists veh-id) ERR-INVALID-PARAMETERS)
    (asserts! (operates-vehicle veh-id) ERR-UNAUTHORIZED-ACCESS)
    
    (let (
      (veh (unwrap! (map-get? vehicles { vehicle-id: veh-id }) ERR-VEHICLE-NOT-REGISTERED))
    )
      ;; Set maintenance status
      (map-set vehicles
        { vehicle-id: veh-id }
        (merge veh { 
          status: u2,
          last-maintenance: now
        })
      )
      
      (ok true)
    )
  )
)

;; Complete vehicle maintenance
(define-public (complete-maintenance (veh-id uint))
  (begin
    ;; Validate inputs
    (asserts! (vehicle-exists veh-id) ERR-INVALID-PARAMETERS)
    (asserts! (operates-vehicle veh-id) ERR-UNAUTHORIZED-ACCESS)
    
    (let (
      (veh (unwrap! (map-get? vehicles { vehicle-id: veh-id }) ERR-VEHICLE-NOT-REGISTERED))
    )
      (asserts! (is-eq (get status veh) u2) ERR-INVALID-STATUS-TRANSITION)
      
      ;; Return to available status
      (map-set vehicles
        { vehicle-id: veh-id }
        (merge veh { 
          status: u0,
          battery-level: u100
        })
      )
      
      (ok true)
    )
  )
)

;; Batch update vehicle locations
(define-public (batch-update-locations 
  (updates (list 10 { vehicle-id: uint, location: { lat: int, lon: int } }))
)
  (begin
    (asserts! (> (len updates) u0) ERR-INVALID-PARAMETERS)
    (fold apply-location-update updates (ok true))
  )
)

;; Apply single location update
(define-private (apply-location-update 
  (update { vehicle-id: uint, location: { lat: int, lon: int } })
  (result (response bool uint))
)
  (match result
    success (update-vehicle-location (get vehicle-id update) (get location update))
    error result
  )
)

;; Record daily metrics
(define-public (record-daily-metrics 
  (date uint)
  (created uint)
  (delivered uint)
  (revenue uint)
  (avg-time uint)
)
  (begin
    ;; Validate inputs
    (asserts! (is-contract-admin) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> date u0) ERR-INVALID-PARAMETERS)
    (asserts! (is-valid-metric created) ERR-AMOUNT-TOO-LARGE)
    (asserts! (is-valid-metric delivered) ERR-AMOUNT-TOO-LARGE)
    (asserts! (is-valid-metric revenue) ERR-AMOUNT-TOO-LARGE)
    (asserts! (is-valid-metric avg-time) ERR-AMOUNT-TOO-LARGE)
    
    (let (
      (rate (if (> created u0) (/ (* delivered u100) created) u0))
    )
      ;; Store analytics
      (map-set daily-analytics
        { date: date }
        {
          packages-created: created,
          packages-delivered: delivered,
          revenue-generated: revenue,
          avg-delivery-time: avg-time,
          success-rate: rate
        }
      )
      
      (ok true)
    )
  )
)

;; Get daily metrics
(define-read-only (get-daily-metrics (date uint))
  (map-get? daily-analytics { date: date })
)

;; Get aggregate statistics
(define-read-only (get-aggregate-stats)
  (let (
    (total-pkgs (var-get total-packages-created))
    (total-dels (var-get total-deliveries-completed))
  )
    {
      total-packages: total-pkgs,
      total-deliveries: total-dels,
      overall-success-rate: (if (> total-pkgs u0)
                           (/ (* total-dels u100) total-pkgs)
                           u0),
      platform-fee: (var-get platform-fee-percentage),
      total-vehicles: (- (var-get next-vehicle-id) u1),
      total-routes: (- (var-get next-route-id) u1)
    }
  )
)

;; Set delivery preferences
(define-public (set-delivery-preferences 
  (window { start-hour: uint, end-hour: uint })
  (notifications uint)
)
  (let (
    (profile (default-to 
      { packages-sent: u0, packages-received: u0, reputation-score: u100, 
        delivery-window: { start-hour: u9, end-hour: u17 }, notification-preferences: u7 }
      (map-get? customer-accounts { customer: tx-sender })
    ))
  )
    ;; Validate time window
    (asserts! (<= (get start-hour window) u23) ERR-INVALID-PARAMETERS)
    (asserts! (<= (get end-hour window) u23) ERR-INVALID-PARAMETERS)
    (asserts! (< (get start-hour window) (get end-hour window)) ERR-INVALID-PARAMETERS)
    
    ;; Update preferences
    (map-set customer-accounts
      { customer: tx-sender }
      (merge profile {
        delivery-window: window,
        notification-preferences: notifications
      })
    )
    
    (ok true)
  )
)

;; Complete route
(define-public (complete-route (route-id uint))
  (let (
    (now (get-current-block))
  )
    ;; Validate inputs
    (asserts! (route-exists route-id) ERR-INVALID-PARAMETERS)
    
    (let (
      (route (unwrap! (map-get? routes { route-id: route-id }) ERR-ROUTE-NOT-FOUND))
    )
      (asserts! (operates-vehicle (get vehicle-id route)) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (is-eq (get route-status route) u1) ERR-INVALID-STATUS-TRANSITION)
      
      ;; Calculate duration
      (let (
        (duration (match (get started-at route)
          start (- now start)
          u0
        ))
      )
        ;; Mark complete
        (map-set routes
          { route-id: route-id }
          (merge route {
            route-status: u2,
            completed-at: (some now),
            actual-duration: (some duration)
          })
        )
        
        ;; Update vehicle
        (match (map-get? vehicles { vehicle-id: (get vehicle-id route) })
          veh
            (map-set vehicles
              { vehicle-id: (get vehicle-id route) }
              (merge veh { 
                status: u0,
                total-deliveries: (+ (get total-deliveries veh) (len (get package-list route)))
              })
            )
          false
        )
        
        (ok true)
      )
    )
  )
)

;; Find vehicles in area
(define-read-only (find-vehicles-near 
  (center { lat: int, lon: int })
  (radius uint)
)
  {
    center: center,
    radius: radius,
    total-vehicles: (- (var-get next-vehicle-id) u1)
  }
)

;; Check vehicle availability
(define-read-only (check-vehicle-available 
  (veh-id uint)
  (center { lat: int, lon: int })
  (radius uint)
)
  (match (map-get? vehicles { vehicle-id: veh-id })
    veh
      (and 
        (is-eq (get status veh) u0)
        (<= (calculate-distance (get current-location veh) center) radius)
      )
    false
  )
)

;; Get packages by status
(define-read-only (get-packages-by-status (status uint))
  {
    status: status,
    total-packages: (- (var-get next-package-id) u1)
  }
)

;; Check package status
(define-read-only (check-package-status (pkg-id uint) (status uint))
  (match (map-get? packages { package-id: pkg-id })
    pkg (is-eq (get current-status pkg) status)
    false
  )
)

;; Get customer activity
(define-read-only (get-customer-activity (customer principal))
  {
    customer: customer,
    total-packages: (- (var-get next-package-id) u1)
  }
)

;; Check if sender
(define-read-only (is-package-sender (pkg-id uint) (customer principal))
  (match (map-get? packages { package-id: pkg-id })
    pkg (is-eq (get sender pkg) customer)
    false
  )
)

;; Check if recipient
(define-read-only (is-package-recipient (pkg-id uint) (customer principal))
  (match (map-get? packages { package-id: pkg-id })
    pkg (is-eq (get recipient pkg) customer)
    false
  )
)