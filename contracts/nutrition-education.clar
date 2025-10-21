;; Nutrition Education Contract
;; Manages nutrition programs, meal sharing, food assistance applications, and community metrics

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-exists (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-program-full (err u204))
(define-constant err-invalid-status (err u205))
(define-constant err-application-exists (err u206))
(define-constant err-invalid-data (err u207))
(define-constant err-not-eligible (err u208))
(define-constant err-program-inactive (err u209))

;; Data Variables
(define-data-var next-program-id uint u1)
(define-data-var next-application-id uint u1)
(define-data-var next-meal-sharing-id uint u1)
(define-data-var next-course-id uint u1)
(define-data-var total-participants uint u0)
(define-data-var assistance-applications-processed uint u0)
(define-data-var community-food-security-score uint u50)

;; Data Maps

;; Nutrition Programs
(define-map nutrition-programs
    uint
    {
        name: (string-ascii 64),
        description: (string-ascii 256),
        instructor: principal,
        location: (string-ascii 128),
        max-participants: uint,
        current-participants: uint,
        duration-weeks: uint,
        schedule: (string-ascii 128),
        is-active: bool,
        completion-rate: uint,
        skill-level: (string-ascii 16)
    }
)

;; Course Enrollment
(define-map course-enrollment
    { program-id: uint, participant: principal }
    {
        enrollment-date: uint,
        completion-status: (string-ascii 16),
        attendance-count: uint,
        final-score: uint,
        certificate-earned: bool,
        feedback: (string-ascii 256)
    }
)

;; Meal Sharing Programs
(define-map meal-sharing
    uint
    {
        host: principal,
        meal-type: (string-ascii 32),
        location: (string-ascii 128),
        max-guests: uint,
        current-guests: uint,
        meal-time: uint,
        dietary-requirements: (list 5 (string-ascii 32)),
        is-active: bool,
        cost-per-person: uint,
        description: (string-ascii 256)
    }
)

;; Meal Sharing Participation
(define-map meal-participants
    { meal-id: uint, participant: principal }
    {
        registration-date: uint,
        dietary-needs: (list 3 (string-ascii 32)),
        payment-status: (string-ascii 16),
        attendance-status: (string-ascii 16),
        rating-given: uint
    }
)

;; Food Assistance Applications
(define-map assistance-applications
    uint
    {
        applicant: principal,
        household-size: uint,
        income-level: (string-ascii 16),
        dietary-restrictions: (list 5 (string-ascii 32)),
        application-date: uint,
        status: (string-ascii 16),
        reviewer: (optional principal),
        approval-date: (optional uint),
        assistance-type: (string-ascii 32),
        priority-score: uint
    }
)

;; Community Food Security Metrics
(define-map community-metrics
    uint ;; month-year as uint (YYYYMM)
    {
        food-secure-households: uint,
        total-households: uint,
        nutrition-program-graduates: uint,
        meals-shared: uint,
        assistance-provided: uint,
        volunteer-hours: uint,
        food-waste-reduction: uint,
        health-improvement-score: uint
    }
)

;; Nutrition Education Resources
(define-map nutrition-resources
    uint
    {
        title: (string-ascii 64),
        category: (string-ascii 32),
        content-hash: (string-ascii 64),
        author: principal,
        publication-date: uint,
        access-level: (string-ascii 16),
        download-count: uint,
        rating: uint
    }
)

;; Cooking Classes
(define-map cooking-classes
    uint
    {
        class-name: (string-ascii 64),
        chef-instructor: principal,
        cuisine-type: (string-ascii 32),
        skill-level: (string-ascii 16),
        max-students: uint,
        current-students: uint,
        class-date: uint,
        duration-hours: uint,
        materials-fee: uint,
        is-active: bool
    }
)

;; Healthy Meal Planning
(define-map meal-plans
    uint
    {
        creator: principal,
        plan-name: (string-ascii 64),
        target-demographics: (string-ascii 64),
        duration-days: uint,
        nutritional-goals: (list 5 (string-ascii 32)),
        estimated-cost: uint,
        difficulty-level: (string-ascii 16),
        is-public: bool,
        usage-count: uint
    }
)

;; Public Functions

;; Create a new nutrition program
(define-public (create-nutrition-program
    (name (string-ascii 64))
    (description (string-ascii 256))
    (location (string-ascii 128))
    (max-participants uint)
    (duration-weeks uint)
    (schedule (string-ascii 128))
    (skill-level (string-ascii 16)))
    (let
        ((program-id (var-get next-program-id)))
        (map-set nutrition-programs
            program-id
            {
                name: name,
                description: description,
                instructor: tx-sender,
                location: location,
                max-participants: max-participants,
                current-participants: u0,
                duration-weeks: duration-weeks,
                schedule: schedule,
                is-active: true,
                completion-rate: u0,
                skill-level: skill-level
            }
        )
        (var-set next-program-id (+ program-id u1))
        (ok program-id)
    )
)

;; Enroll in a nutrition program
(define-public (enroll-in-program (program-id uint))
    (let
        ((program (unwrap! (map-get? nutrition-programs program-id) err-not-found)))
        (asserts! (get is-active program) err-program-inactive)
        (asserts! (< (get current-participants program) (get max-participants program)) err-program-full)
        (asserts! (is-none (map-get? course-enrollment { program-id: program-id, participant: tx-sender })) err-already-exists)
        (map-set course-enrollment
            { program-id: program-id, participant: tx-sender }
            {
                enrollment-date: stacks-block-height,
                completion-status: "enrolled",
                attendance-count: u0,
                final-score: u0,
                certificate-earned: false,
                feedback: ""
            }
        )
        (map-set nutrition-programs
            program-id
            (merge program {
                current-participants: (+ (get current-participants program) u1)
            })
        )
        (var-set total-participants (+ (var-get total-participants) u1))
        (ok true)
    )
)

;; Complete nutrition program
(define-public (complete-program
    (program-id uint)
    (participant principal)
    (final-score uint)
    (feedback (string-ascii 256)))
    (let
        ((program (unwrap! (map-get? nutrition-programs program-id) err-not-found))
         (enrollment (unwrap! (map-get? course-enrollment { program-id: program-id, participant: participant }) err-not-found)))
        (asserts! (is-eq (get instructor program) tx-sender) err-unauthorized)
        (asserts! (is-eq (get completion-status enrollment) "enrolled") err-invalid-status)
        (map-set course-enrollment
            { program-id: program-id, participant: participant }
            (merge enrollment {
                completion-status: "completed",
                final-score: final-score,
                certificate-earned: (>= final-score u70),
                feedback: feedback
            })
        )
        (ok true)
    )
)

;; Create meal sharing opportunity
(define-public (create-meal-sharing
    (meal-type (string-ascii 32))
    (location (string-ascii 128))
    (max-guests uint)
    (meal-time uint)
    (dietary-requirements (list 5 (string-ascii 32)))
    (cost-per-person uint)
    (description (string-ascii 256)))
    (let
        ((meal-id (var-get next-meal-sharing-id)))
        (map-set meal-sharing
            meal-id
            {
                host: tx-sender,
                meal-type: meal-type,
                location: location,
                max-guests: max-guests,
                current-guests: u0,
                meal-time: meal-time,
                dietary-requirements: dietary-requirements,
                is-active: true,
                cost-per-person: cost-per-person,
                description: description
            }
        )
        (var-set next-meal-sharing-id (+ meal-id u1))
        (ok meal-id)
    )
)

;; Join meal sharing
(define-public (join-meal-sharing
    (meal-id uint)
    (dietary-needs (list 3 (string-ascii 32))))
    (let
        ((meal (unwrap! (map-get? meal-sharing meal-id) err-not-found)))
        (asserts! (get is-active meal) err-invalid-status)
        (asserts! (< (get current-guests meal) (get max-guests meal)) err-program-full)
        (asserts! (is-none (map-get? meal-participants { meal-id: meal-id, participant: tx-sender })) err-already-exists)
        (map-set meal-participants
            { meal-id: meal-id, participant: tx-sender }
            {
                registration-date: stacks-block-height,
                dietary-needs: dietary-needs,
                payment-status: "pending",
                attendance-status: "registered",
                rating-given: u0
            }
        )
        (map-set meal-sharing
            meal-id
            (merge meal {
                current-guests: (+ (get current-guests meal) u1)
            })
        )
        (ok true)
    )
)

;; Submit food assistance application
(define-public (submit-assistance-application
    (household-size uint)
    (income-level (string-ascii 16))
    (dietary-restrictions (list 5 (string-ascii 32)))
    (assistance-type (string-ascii 32)))
    (let
        ((application-id (var-get next-application-id))
         (priority-score (calculate-priority-score household-size income-level)))
        (map-set assistance-applications
            application-id
            {
                applicant: tx-sender,
                household-size: household-size,
                income-level: income-level,
                dietary-restrictions: dietary-restrictions,
                application-date: stacks-block-height,
                status: "submitted",
                reviewer: none,
                approval-date: none,
                assistance-type: assistance-type,
                priority-score: priority-score
            }
        )
        (var-set next-application-id (+ application-id u1))
        (ok application-id)
    )
)

;; Review assistance application
(define-public (review-assistance-application
    (application-id uint)
    (status (string-ascii 16)))
    (let
        ((application (unwrap! (map-get? assistance-applications application-id) err-not-found)))
        (asserts! (is-eq (get status application) "submitted") err-invalid-status)
        (map-set assistance-applications
            application-id
            (merge application {
                status: status,
                reviewer: (some tx-sender),
                approval-date: (some stacks-block-height)
            })
        )
        (var-set assistance-applications-processed (+ (var-get assistance-applications-processed) u1))
        (ok true)
    )
)

;; Update community metrics
(define-public (update-community-metrics
    (month-year uint)
    (food-secure-households uint)
    (total-households uint)
    (nutrition-program-graduates uint)
    (meals-shared uint)
    (assistance-provided uint)
    (volunteer-hours uint)
    (food-waste-reduction uint)
    (health-improvement-score uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set community-metrics
            month-year
            {
                food-secure-households: food-secure-households,
                total-households: total-households,
                nutrition-program-graduates: nutrition-program-graduates,
                meals-shared: meals-shared,
                assistance-provided: assistance-provided,
                volunteer-hours: volunteer-hours,
                food-waste-reduction: food-waste-reduction,
                health-improvement-score: health-improvement-score
            }
        )
        ;; Update community food security score
        (var-set community-food-security-score
            (calculate-food-security-score food-secure-households total-households)
        )
        (ok true)
    )
)

;; Create nutrition resource
(define-public (create-nutrition-resource
    (title (string-ascii 64))
    (category (string-ascii 32))
    (content-hash (string-ascii 64))
    (access-level (string-ascii 16)))
    (let
        ((resource-id (var-get next-course-id)))
        (map-set nutrition-resources
            resource-id
            {
                title: title,
                category: category,
                content-hash: content-hash,
                author: tx-sender,
                publication-date: stacks-block-height,
                access-level: access-level,
                download-count: u0,
                rating: u0
            }
        )
        (var-set next-course-id (+ resource-id u1))
        (ok resource-id)
    )
)

;; Schedule cooking class
(define-public (schedule-cooking-class
    (class-name (string-ascii 64))
    (cuisine-type (string-ascii 32))
    (skill-level (string-ascii 16))
    (max-students uint)
    (class-date uint)
    (duration-hours uint)
    (materials-fee uint))
    (let
        ((class-id (var-get next-course-id)))
        (map-set cooking-classes
            class-id
            {
                class-name: class-name,
                chef-instructor: tx-sender,
                cuisine-type: cuisine-type,
                skill-level: skill-level,
                max-students: max-students,
                current-students: u0,
                class-date: class-date,
                duration-hours: duration-hours,
                materials-fee: materials-fee,
                is-active: true
            }
        )
        (var-set next-course-id (+ class-id u1))
        (ok class-id)
    )
)

;; Create meal plan
(define-public (create-meal-plan
    (plan-name (string-ascii 64))
    (target-demographics (string-ascii 64))
    (duration-days uint)
    (nutritional-goals (list 5 (string-ascii 32)))
    (estimated-cost uint)
    (difficulty-level (string-ascii 16))
    (is-public bool))
    (let
        ((plan-id (var-get next-course-id)))
        (map-set meal-plans
            plan-id
            {
                creator: tx-sender,
                plan-name: plan-name,
                target-demographics: target-demographics,
                duration-days: duration-days,
                nutritional-goals: nutritional-goals,
                estimated-cost: estimated-cost,
                difficulty-level: difficulty-level,
                is-public: is-public,
                usage-count: u0
            }
        )
        (var-set next-course-id (+ plan-id u1))
        (ok plan-id)
    )
)

;; Read-only Functions

;; Get nutrition program details
(define-read-only (get-nutrition-program (program-id uint))
    (map-get? nutrition-programs program-id)
)

;; Get course enrollment details
(define-read-only (get-course-enrollment (program-id uint) (participant principal))
    (map-get? course-enrollment { program-id: program-id, participant: participant })
)

;; Get meal sharing details
(define-read-only (get-meal-sharing (meal-id uint))
    (map-get? meal-sharing meal-id)
)

;; Get assistance application details
(define-read-only (get-assistance-application (application-id uint))
    (map-get? assistance-applications application-id)
)

;; Get community metrics
(define-read-only (get-community-metrics (month-year uint))
    (map-get? community-metrics month-year)
)

;; Get community food security score
(define-read-only (get-food-security-score)
    (var-get community-food-security-score)
)

;; Get total participants
(define-read-only (get-total-participants)
    (var-get total-participants)
)

;; Get applications processed
(define-read-only (get-applications-processed)
    (var-get assistance-applications-processed)
)

;; Get nutrition resource
(define-read-only (get-nutrition-resource (resource-id uint))
    (map-get? nutrition-resources resource-id)
)

;; Get cooking class
(define-read-only (get-cooking-class (class-id uint))
    (map-get? cooking-classes class-id)
)

;; Get meal plan
(define-read-only (get-meal-plan (plan-id uint))
    (map-get? meal-plans plan-id)
)

;; Private Functions

;; Calculate priority score for assistance applications
(define-private (calculate-priority-score (household-size uint) (income-level (string-ascii 16)))
    (let
        ((base-score (if (> household-size u4) u30 (* household-size u5)))
         (income-multiplier (if (is-eq income-level "low") u3
                           (if (is-eq income-level "very-low") u5 u1))))
        (* base-score income-multiplier)
    )
)

;; Calculate food security score
(define-private (calculate-food-security-score (secure-households uint) (total-households uint))
    (if (is-eq total-households u0)
        u0
        (/ (* secure-households u100) total-households)
    )
)

;; Validate dietary requirements format
(define-private (is-valid-dietary-requirement (requirement (string-ascii 32)))
    (or (is-eq requirement "vegetarian")
        (is-eq requirement "vegan")
        (is-eq requirement "gluten-free")
        (is-eq requirement "dairy-free")
        (is-eq requirement "nut-free")
        (is-eq requirement "kosher")
        (is-eq requirement "halal")
        (is-eq requirement "none"))
)

