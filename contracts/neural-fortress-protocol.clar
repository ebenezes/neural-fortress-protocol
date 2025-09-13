;; Neural Fortress System - encrypted storage management with selective access control
;; for digital asset protection and temporal data governance

;; Error Response Definitions

(define-constant ERR_INVALID_METADATA (err u104))
(define-constant ERR_INSUFFICIENT_PRIVILEGES (err u105))
(define-constant ERR_TIME_LIMIT_EXCEEDED (err u106))
(define-constant ERR_ACCESS_FORBIDDEN (err u100))
(define-constant ERR_DATA_INTEGRITY_FAILURE (err u101))
(define-constant ERR_CONTAINER_NOT_FOUND (err u102))
(define-constant ERR_CONTAINER_EXISTS (err u103))
(define-constant ERR_PERMISSION_LEVEL_INVALID (err u107))
(define-constant ERR_CATEGORY_INVALID (err u108))
(define-constant SYSTEM_ADMINISTRATOR tx-sender)

;; Access Permission Levels
(define-constant ACCESS_VIEW_ONLY "read")
(define-constant ACCESS_MODIFY "write")
(define-constant ACCESS_FULL_CONTROL "admin")

;; Global container counter for unique identification
(define-data-var container-sequence-number uint u0)

;; Primary data storage structure for encrypted containers
(define-map encrypted-storage-containers
    { container-id: uint }
    {
        container-name: (string-ascii 50),
        owner-address: principal,
        security-hash: (string-ascii 64),
        content-description: (string-ascii 200),
        creation-timestamp: uint,
        last-update-timestamp: uint,
        content-category: (string-ascii 20),
        metadata-tags: (list 5 (string-ascii 30))
    }
)

;; Access control mapping for container permissions
(define-map container-access-registry
    { container-id: uint, authorized-user: principal }
    {
        permission-level: (string-ascii 10),
        grant-timestamp: uint,
        expiry-timestamp: uint,
        can-delegate: bool
    }
)

;; Duplicate storage matrix for enhanced query performance
(define-map secondary-storage-index
    { container-id: uint }
    {
        container-name: (string-ascii 50),
        owner-address: principal,
        security-hash: (string-ascii 64),
        content-description: (string-ascii 200),
        creation-timestamp: uint,
        last-update-timestamp: uint,
        content-category: (string-ascii 20),
        metadata-tags: (list 5 (string-ascii 30))
    }
)

;; Data validation helper functions
(define-private (is-valid-container-name (name (string-ascii 50)))
    (and
        (> (len name) u0)
        (<= (len name) u50)
    )
)

(define-private (is-valid-security-hash (hash-value (string-ascii 64)))
    (and
        (is-eq (len hash-value) u64)
        (> (len hash-value) u0)
    )
)

(define-private (is-valid-content-description (description (string-ascii 200)))
    (and
        (>= (len description) u1)
        (<= (len description) u200)
    )
)

(define-private (is-valid-content-category (category (string-ascii 20)))
    (and
        (>= (len category) u1)
        (<= (len category) u20)
    )
)

(define-private (is-valid-metadata-tags (tags (list 5 (string-ascii 30))))
    (and
        (>= (len tags) u1)
        (<= (len tags) u5)
        (is-eq (len (filter is-valid-single-tag tags)) (len tags))
    )
)

(define-private (is-valid-single-tag (tag (string-ascii 30)))
    (and
        (> (len tag) u0)
        (<= (len tag) u30)
    )
)

(define-private (is-valid-permission-level (level (string-ascii 10)))
    (or
        (is-eq level ACCESS_VIEW_ONLY)
        (is-eq level ACCESS_MODIFY)
        (is-eq level ACCESS_FULL_CONTROL)
    )
)

(define-private (is-valid-time-duration (duration uint))
    (and
        (> duration u0)
        (<= duration u52560)
    )
)

(define-private (is-valid-authorized-user (user principal))
    (not (is-eq user tx-sender))
)

(define-private (is-valid-delegation-flag (can-delegate bool))
    (or (is-eq can-delegate true) (is-eq can-delegate false))
)

;; Ownership and access verification functions
(define-private (is-container-owner (container-id uint) (user-address principal))
    (match (map-get? encrypted-storage-containers { container-id: container-id })
        container-data (is-eq (get owner-address container-data) user-address)
        false
    )
)

(define-private (container-exists (container-id uint))
    (is-some (map-get? encrypted-storage-containers { container-id: container-id }))
)

;; Primary container creation function
(define-public (create-storage-container 
    (container-name (string-ascii 50))
    (security-hash (string-ascii 64))
    (content-description (string-ascii 200))
    (content-category (string-ascii 20))
    (metadata-tags (list 5 (string-ascii 30)))
)
    (let
        (
            (next-container-id (+ (var-get container-sequence-number) u1))
            (current-block-height block-height)
        )
        ;; Input validation sequence
        (asserts! (is-valid-container-name container-name) ERR_DATA_INTEGRITY_FAILURE)
        (asserts! (is-valid-security-hash security-hash) ERR_DATA_INTEGRITY_FAILURE)
        (asserts! (is-valid-content-description content-description) ERR_INVALID_METADATA)
        (asserts! (is-valid-content-category content-category) ERR_CATEGORY_INVALID)
        (asserts! (is-valid-metadata-tags metadata-tags) ERR_INVALID_METADATA)

        ;; Store container in primary storage
        (map-set encrypted-storage-containers
            { container-id: next-container-id }
            {
                container-name: container-name,
                owner-address: tx-sender,
                security-hash: security-hash,
                content-description: content-description,
                creation-timestamp: current-block-height,
                last-update-timestamp: current-block-height,
                content-category: content-category,
                metadata-tags: metadata-tags
            }
        )

        ;; Increment sequence counter
        (var-set container-sequence-number next-container-id)
        (ok next-container-id)
    )
)

;; Container modification function with enhanced security
(define-public (modify-storage-container
    (container-id uint)
    (new-container-name (string-ascii 50))
    (new-security-hash (string-ascii 64))
    (new-content-description (string-ascii 200))
    (new-metadata-tags (list 5 (string-ascii 30)))
)
    (let
        (
            (existing-container (unwrap! (map-get? encrypted-storage-containers { container-id: container-id }) ERR_CONTAINER_NOT_FOUND))
        )
        ;; Access control verification
        (asserts! (is-container-owner container-id tx-sender) ERR_ACCESS_FORBIDDEN)

        ;; Data integrity validation
        (asserts! (is-valid-container-name new-container-name) ERR_DATA_INTEGRITY_FAILURE)
        (asserts! (is-valid-security-hash new-security-hash) ERR_DATA_INTEGRITY_FAILURE)
        (asserts! (is-valid-content-description new-content-description) ERR_INVALID_METADATA)
        (asserts! (is-valid-metadata-tags new-metadata-tags) ERR_INVALID_METADATA)

        ;; Apply modifications to container
        (map-set encrypted-storage-containers
            { container-id: container-id }
            (merge existing-container {
                container-name: new-container-name,
                security-hash: new-security-hash,
                content-description: new-content-description,
                last-update-timestamp: block-height,
                metadata-tags: new-metadata-tags
            })
        )
        (ok true)
    )
)

;; Access permission granting function
(define-public (grant-container-access
    (container-id uint)
    (authorized-user principal)
    (permission-level (string-ascii 10))
    (access-duration uint)
    (can-delegate bool)
)
    (let
        (
            (current-block-height block-height)
            (access-expiry-time (+ current-block-height access-duration))
        )
        ;; Security and validation checks
        (asserts! (container-exists container-id) ERR_CONTAINER_NOT_FOUND)
        (asserts! (is-container-owner container-id tx-sender) ERR_ACCESS_FORBIDDEN)
        (asserts! (is-valid-authorized-user authorized-user) ERR_DATA_INTEGRITY_FAILURE)
        (asserts! (is-valid-permission-level permission-level) ERR_PERMISSION_LEVEL_INVALID)
        (asserts! (is-valid-time-duration access-duration) ERR_TIME_LIMIT_EXCEEDED)
        (asserts! (is-valid-delegation-flag can-delegate) ERR_DATA_INTEGRITY_FAILURE)

        ;; Record access permission
        (map-set container-access-registry
            { container-id: container-id, authorized-user: authorized-user }
            {
                permission-level: permission-level,
                grant-timestamp: current-block-height,
                expiry-timestamp: access-expiry-time,
                can-delegate: can-delegate
            }
        )
        (ok true)
    )
)

;; Enhanced container creation with optimized structure
(define-public (create-enhanced-storage-container
    (container-name (string-ascii 50))
    (security-hash (string-ascii 64))
    (content-description (string-ascii 200))
    (content-category (string-ascii 20))
    (metadata-tags (list 5 (string-ascii 30)))
)
    (let
        (
            (next-container-id (+ (var-get container-sequence-number) u1))
            (current-block-height block-height)
            (container-owner tx-sender)
        )
        ;; Comprehensive validation process
        (asserts! (is-valid-container-name container-name) ERR_DATA_INTEGRITY_FAILURE)
        (asserts! (is-valid-security-hash security-hash) ERR_DATA_INTEGRITY_FAILURE)
        (asserts! (is-valid-content-description content-description) ERR_INVALID_METADATA)
        (asserts! (is-valid-content-category content-category) ERR_CATEGORY_INVALID)
        (asserts! (is-valid-metadata-tags metadata-tags) ERR_INVALID_METADATA)

        ;; Store in secondary index for performance optimization
        (map-set secondary-storage-index
            { container-id: next-container-id }
            {
                container-name: container-name,
                owner-address: container-owner,
                security-hash: security-hash,
                content-description: content-description,
                creation-timestamp: current-block-height,
                last-update-timestamp: current-block-height,
                content-category: content-category,
                metadata-tags: metadata-tags
            }
        )

        ;; Update global counter and return container identifier
        (var-set container-sequence-number next-container-id)
        (ok next-container-id)
    )
)

;; Streamlined container update function
(define-public (update-container-efficiently
    (container-id uint)
    (new-container-name (string-ascii 50))
    (new-security-hash (string-ascii 64))
    (new-content-description (string-ascii 200))
    (new-metadata-tags (list 5 (string-ascii 30)))
)
    (let
        (
            (existing-container (unwrap! (map-get? encrypted-storage-containers { container-id: container-id }) ERR_CONTAINER_NOT_FOUND))
        )
        ;; Verify ownership rights
        (asserts! (is-container-owner container-id tx-sender) ERR_ACCESS_FORBIDDEN)

        ;; Create updated container structure
        (let
            (
                (updated-container (merge existing-container {
                    container-name: new-container-name,
                    security-hash: new-security-hash,
                    content-description: new-content-description,
                    metadata-tags: new-metadata-tags
                }))
            )
            ;; Apply container update
            (map-set encrypted-storage-containers { container-id: container-id } updated-container)
            (ok true)
        )
    )
)

;; Advanced container modification with multi-layer validation
(define-public (secure-container-reconfiguration
    (container-id uint)
    (new-container-name (string-ascii 50))
    (new-security-hash (string-ascii 64))
    (new-content-description (string-ascii 200))
    (new-metadata-tags (list 5 (string-ascii 30)))
)
    (let
        (
            (existing-container (unwrap! (map-get? encrypted-storage-containers { container-id: container-id }) ERR_CONTAINER_NOT_FOUND))
            (current-owner (get owner-address existing-container))
        )
        ;; Multi-level security verification
        (asserts! (is-eq current-owner tx-sender) ERR_ACCESS_FORBIDDEN)
        (asserts! (is-container-owner container-id tx-sender) ERR_ACCESS_FORBIDDEN)

        ;; Detailed data validation
        (asserts! (is-valid-container-name new-container-name) ERR_DATA_INTEGRITY_FAILURE)
        (asserts! (is-valid-security-hash new-security-hash) ERR_DATA_INTEGRITY_FAILURE)
        (asserts! (is-valid-content-description new-content-description) ERR_INVALID_METADATA)
        (asserts! (is-valid-metadata-tags new-metadata-tags) ERR_INVALID_METADATA)

        ;; Execute secure container reconfiguration
        (map-set encrypted-storage-containers
            { container-id: container-id }
            (merge existing-container {
                container-name: new-container-name,
                security-hash: new-security-hash,
                content-description: new-content-description,
                last-update-timestamp: block-height,
                metadata-tags: new-metadata-tags
            })
        )
        (ok true)
    )
)

;; Advanced access permission system with enhanced verification
(define-public (establish-advanced-access-bridge
    (container-id uint)
    (authorized-user principal)
    (permission-level (string-ascii 10))
    (access-duration uint)
    (can-delegate bool)
)
    (let
        (
            (current-block-height block-height)
            (access-expiry-time (+ current-block-height access-duration))
            (container-status (container-exists container-id))
        )
        ;; Complete validation sequence
        (asserts! container-status ERR_CONTAINER_NOT_FOUND)
        (asserts! (is-container-owner container-id tx-sender) ERR_ACCESS_FORBIDDEN)
        (asserts! (is-valid-authorized-user authorized-user) ERR_DATA_INTEGRITY_FAILURE)
        (asserts! (is-valid-permission-level permission-level) ERR_PERMISSION_LEVEL_INVALID)
        (asserts! (is-valid-time-duration access-duration) ERR_TIME_LIMIT_EXCEEDED)
        (asserts! (is-valid-delegation-flag can-delegate) ERR_DATA_INTEGRITY_FAILURE)

        ;; Create advanced access bridge
        (map-set container-access-registry
            { container-id: container-id, authorized-user: authorized-user }
            {
                permission-level: permission-level,
                grant-timestamp: current-block-height,
                expiry-timestamp: access-expiry-time,
                can-delegate: can-delegate
            }
        )
        (ok true)
    )
)

