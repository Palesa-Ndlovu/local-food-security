;; Resource Coordination Contract
;; Manages community food resources, volunteer coordination, and food rescue operations

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-quantity (err u103))
(define-constant err-insufficient-inventory (err u104))
(define-constant err-unauthorized (err u105))
(define-constant err-invalid-status (err u106))
(define-constant err-task-already-assigned (err u107))
(define-constant err-volunteer-not-available (err u108))

;; Data Variables
(define-data-var next-garden-id uint u1)
(define-data-var next-food-bank-id uint u1)
(define-data-var next-volunteer-id uint u1)
(define-data-var next-task-id uint u1)
(define-data-var next-rescue-op-id uint u1)
(define-data-var total-food-distributed uint u0)
(define-data-var active-volunteers uint u0)

;; Data Maps

;; Community Gardens
(define-map community-gardens
    uint
    {
        name: (string-ascii 64),
        location: (string-ascii 128),
        manager: principal,
        crop-types: (list 10 (string-ascii 32)),
        harvest-schedule: (string-ascii 128),
        current-yield: uint,
        is-active: bool,
        volunteers-needed: uint
    }
)

;; Food Banks
(define-map food-banks
    uint
    {
        name: (string-ascii 64),
        location: (string-ascii 128),
        coordinator: principal,
        storage-capacity: uint,
        current-inventory: uint,
        distribution-days: (list 7 (string-ascii 10)),
        is-operational: bool,
        volunteer-count: uint
    }
)

;; Food Inventory
(define-map food-inventory
    { bank-id: uint, food-type: (string-ascii 32) }
    {
        quantity: uint,
        expiry-date: uint,
        source: (string-ascii 64),
        nutritional-value: uint
    }
)

;; Volunteers
(define-map volunteers
    uint
    {
        address: principal,
        name: (string-ascii 64),
        skills: (list 5 (string-ascii 32)),
        availability: (string-ascii 64),
        hours-contributed: uint,
        is-active: bool,
        preferred-tasks: (list 5 (string-ascii 32))
    }
)

;; Tasks
(define-map tasks
    uint
    {
        title: (string-ascii 64),
        description: (string-ascii 256),
        location-id: uint,
        required-skills: (list 3 (string-ascii 32)),
        assigned-volunteer: (optional uint),
        status: (string-ascii 16),
        hours-required: uint,
        deadline: uint,
        priority: uint
    }
)

;; Food Rescue Operations
(define-map rescue-operations
    uint
    {
        source: (string-ascii 64),
        food-type: (string-ascii 32),
        estimated-quantity: uint,
        pickup-location: (string-ascii 128),
        destination-bank: uint,
        coordinator: principal,
        status: (string-ascii 16),
        pickup-time: uint,
        actual-quantity: uint
    }
)

;; Meal Programs
(define-map meal-programs
    uint
    {
        name: (string-ascii 64),
        location: (string-ascii 128),
        organizer: principal,
        meal-times: (list 3 (string-ascii 16)),
        capacity: uint,
        current-enrollment: uint,
        volunteers-assigned: uint,
        is-active: bool
    }
)

;; Public Functions

;; Register a new community garden
(define-public (register-garden 
    (name (string-ascii 64))
    (location (string-ascii 128))
    (crop-types (list 10 (string-ascii 32)))
    (harvest-schedule (string-ascii 128))
    (volunteers-needed uint))
    (let
        ((garden-id (var-get next-garden-id)))
        (map-set community-gardens
            garden-id
            {
                name: name,
                location: location,
                manager: tx-sender,
                crop-types: crop-types,
                harvest-schedule: harvest-schedule,
                current-yield: u0,
                is-active: true,
                volunteers-needed: volunteers-needed
            }
        )
        (var-set next-garden-id (+ garden-id u1))
        (ok garden-id)
    )
)

;; Register a new food bank
(define-public (register-food-bank
    (name (string-ascii 64))
    (location (string-ascii 128))
    (storage-capacity uint)
    (distribution-days (list 7 (string-ascii 10))))
    (let
        ((bank-id (var-get next-food-bank-id)))
        (map-set food-banks
            bank-id
            {
                name: name,
                location: location,
                coordinator: tx-sender,
                storage-capacity: storage-capacity,
                current-inventory: u0,
                distribution-days: distribution-days,
                is-operational: true,
                volunteer-count: u0
            }
        )
        (var-set next-food-bank-id (+ bank-id u1))
        (ok bank-id)
    )
)

;; Register a volunteer
(define-public (register-volunteer
    (name (string-ascii 64))
    (skills (list 5 (string-ascii 32)))
    (availability (string-ascii 64))
    (preferred-tasks (list 5 (string-ascii 32))))
    (let
        ((volunteer-id (var-get next-volunteer-id)))
        (map-set volunteers
            volunteer-id
            {
                address: tx-sender,
                name: name,
                skills: skills,
                availability: availability,
                hours-contributed: u0,
                is-active: true,
                preferred-tasks: preferred-tasks
            }
        )
        (var-set next-volunteer-id (+ volunteer-id u1))
        (var-set active-volunteers (+ (var-get active-volunteers) u1))
        (ok volunteer-id)
    )
)

;; Create a new task
(define-public (create-task
    (title (string-ascii 64))
    (description (string-ascii 256))
    (location-id uint)
    (required-skills (list 3 (string-ascii 32)))
    (hours-required uint)
    (deadline uint)
    (priority uint))
    (let
        ((task-id (var-get next-task-id)))
        (map-set tasks
            task-id
            {
                title: title,
                description: description,
                location-id: location-id,
                required-skills: required-skills,
                assigned-volunteer: none,
                status: "open",
                hours-required: hours-required,
                deadline: deadline,
                priority: priority
            }
        )
        (var-set next-task-id (+ task-id u1))
        (ok task-id)
    )
)

;; Assign volunteer to task
(define-public (assign-volunteer-to-task (task-id uint) (volunteer-id uint))
    (let
        ((task (unwrap! (map-get? tasks task-id) err-not-found))
         (volunteer (unwrap! (map-get? volunteers volunteer-id) err-not-found)))
        (asserts! (is-eq (get status task) "open") err-task-already-assigned)
        (asserts! (get is-active volunteer) err-volunteer-not-available)
        (map-set tasks
            task-id
            (merge task {
                assigned-volunteer: (some volunteer-id),
                status: "assigned"
            })
        )
        (ok true)
    )
)

;; Add food to inventory
(define-public (add-food-to-inventory
    (bank-id uint)
    (food-type (string-ascii 32))
    (quantity uint)
    (expiry-date uint)
    (source (string-ascii 64))
    (nutritional-value uint))
    (let
        ((bank (unwrap! (map-get? food-banks bank-id) err-not-found)))
        (asserts! (or (is-eq (get coordinator bank) tx-sender) (is-eq tx-sender contract-owner)) err-unauthorized)
        (asserts! (> quantity u0) err-invalid-quantity)
        (map-set food-inventory
            { bank-id: bank-id, food-type: food-type }
            {
                quantity: quantity,
                expiry-date: expiry-date,
                source: source,
                nutritional-value: nutritional-value
            }
        )
        (map-set food-banks
            bank-id
            (merge bank {
                current-inventory: (+ (get current-inventory bank) quantity)
            })
        )
        (ok true)
    )
)

;; Distribute food
(define-public (distribute-food
    (bank-id uint)
    (food-type (string-ascii 32))
    (quantity uint)
    (recipient (string-ascii 64)))
    (let
        ((bank (unwrap! (map-get? food-banks bank-id) err-not-found))
         (inventory (unwrap! (map-get? food-inventory { bank-id: bank-id, food-type: food-type }) err-not-found)))
        (asserts! (or (is-eq (get coordinator bank) tx-sender) (is-eq tx-sender contract-owner)) err-unauthorized)
        (asserts! (>= (get quantity inventory) quantity) err-insufficient-inventory)
        (map-set food-inventory
            { bank-id: bank-id, food-type: food-type }
            (merge inventory {
                quantity: (- (get quantity inventory) quantity)
            })
        )
        (map-set food-banks
            bank-id
            (merge bank {
                current-inventory: (- (get current-inventory bank) quantity)
            })
        )
        (var-set total-food-distributed (+ (var-get total-food-distributed) quantity))
        (ok true)
    )
)

;; Create food rescue operation
(define-public (create-rescue-operation
    (source (string-ascii 64))
    (food-type (string-ascii 32))
    (estimated-quantity uint)
    (pickup-location (string-ascii 128))
    (destination-bank uint)
    (pickup-time uint))
    (let
        ((rescue-id (var-get next-rescue-op-id)))
        (asserts! (is-some (map-get? food-banks destination-bank)) err-not-found)
        (map-set rescue-operations
            rescue-id
            {
                source: source,
                food-type: food-type,
                estimated-quantity: estimated-quantity,
                pickup-location: pickup-location,
                destination-bank: destination-bank,
                coordinator: tx-sender,
                status: "scheduled",
                pickup-time: pickup-time,
                actual-quantity: u0
            }
        )
        (var-set next-rescue-op-id (+ rescue-id u1))
        (ok rescue-id)
    )
)

;; Complete rescue operation
(define-public (complete-rescue-operation (rescue-id uint) (actual-quantity uint))
    (let
        ((rescue-op (unwrap! (map-get? rescue-operations rescue-id) err-not-found)))
        (asserts! (is-eq (get coordinator rescue-op) tx-sender) err-unauthorized)
        (asserts! (is-eq (get status rescue-op) "scheduled") err-invalid-status)
        (map-set rescue-operations
            rescue-id
            (merge rescue-op {
                status: "completed",
                actual-quantity: actual-quantity
            })
        )
        ;; Add rescued food to destination bank inventory
        (try! (add-food-to-inventory
            (get destination-bank rescue-op)
            (get food-type rescue-op)
            actual-quantity
            (+ stacks-block-height u144000) ;; Default 30-day expiry
            (get source rescue-op)
            u100
        ))
        (ok true)
    )
)

;; Read-only Functions

;; Get garden details
(define-read-only (get-garden (garden-id uint))
    (map-get? community-gardens garden-id)
)

;; Get food bank details
(define-read-only (get-food-bank (bank-id uint))
    (map-get? food-banks bank-id)
)

;; Get volunteer details
(define-read-only (get-volunteer (volunteer-id uint))
    (map-get? volunteers volunteer-id)
)

;; Get task details
(define-read-only (get-task (task-id uint))
    (map-get? tasks task-id)
)

;; Get food inventory
(define-read-only (get-food-inventory (bank-id uint) (food-type (string-ascii 32)))
    (map-get? food-inventory { bank-id: bank-id, food-type: food-type })
)

;; Get rescue operation details
(define-read-only (get-rescue-operation (rescue-id uint))
    (map-get? rescue-operations rescue-id)
)

;; Get total food distributed
(define-read-only (get-total-food-distributed)
    (var-get total-food-distributed)
)

;; Get active volunteer count
(define-read-only (get-active-volunteer-count)
    (var-get active-volunteers)
)

;; Get next IDs for reference
(define-read-only (get-next-garden-id)
    (var-get next-garden-id)
)

(define-read-only (get-next-food-bank-id)
    (var-get next-food-bank-id)
)

(define-read-only (get-next-volunteer-id)
    (var-get next-volunteer-id)
)

(define-read-only (get-next-task-id)
    (var-get next-task-id)
)

;; Private Functions

;; Check if user is authorized for resource management
(define-private (is-resource-manager (resource-coordinator principal))
    (or (is-eq tx-sender resource-coordinator) (is-eq tx-sender contract-owner))
)

;; Calculate resource utilization efficiency
(define-private (calculate-efficiency (total-capacity uint) (current-usage uint))
    (if (is-eq total-capacity u0)
        u0
        (/ (* current-usage u100) total-capacity)
    )
)

