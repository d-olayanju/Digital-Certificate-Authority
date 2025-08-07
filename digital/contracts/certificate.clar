;; Digital Certificate Authority System
;; Manages educational credentials from institutions to students with automated verification and validation.

;; Constants
(define-constant authority-controller tx-sender) ;; The authority controller, initialized as the transaction sender.
(define-constant err-controller-only (err u100)) ;; Error thrown when a non-controller tries to perform controller-only actions.
(define-constant err-not-institution (err u101)) ;; Error thrown when a non-institution tries to issue a credential.
(define-constant err-invalid-credential (err u102)) ;; Error thrown when an invalid credential ID is referenced.
(define-constant err-invalid-status (err u103)) ;; Error thrown for invalid status updates on credentials.
(define-constant err-access-denied (err u104)) ;; Error thrown when the user lacks access for an action.
(define-constant err-institution-registered (err u105)) ;; Error thrown when an institution is already registered.

;; Data Variable
(define-data-var newest-credential-id uint u0) ;; Tracks the newest used credential ID.

;; Data Structures
(define-map educational-institutions 
    principal 
    { institution-name: (string-ascii 50), accredited: bool }) ;; Maps institution addresses to their name and accredited status.

(define-map academic-credentials 
    uint 
    { 
        issuing-institution: principal, ;; The issuing institution's principal (address).
        credential-name: (string-ascii 50), ;; Credential name (ASCII string, max length 50).
        current-status: (string-ascii 20), ;; Current status of the credential (e.g., "issued", "transferred").
        credential-holder: principal, ;; The credential holder.
        status-timestamp: uint, ;; The timestamp (block height) of the last update.
        honors-level: bool, ;; Whether the credential is marked as honors level.
        credit-hours: uint ;; The credit hours of the credential in units.
    })

(define-map verification-trail
    { credential-id: uint, verification-step: uint }
    {
        verifier: principal, ;; The address of the party verifying the credential at this step.
        verification-location: (string-ascii 50), ;; The location of verification at this step.
        verification-timestamp: uint, ;; The timestamp (block height) of this step.
        verification-complete: bool ;; Whether the step has been completed (e.g., by authorities).
    })

;; Read-Only Functions (Used to Retrieve Data)

(define-read-only (get-credential-data (credential-id uint))
    ;; Retrieves the data of a credential by its ID.
    (map-get? academic-credentials credential-id))

(define-read-only (get-institution-data (address principal))
    ;; Retrieves the institution data for a given address.
    (map-get? educational-institutions address))

(define-read-only (get-verification-step (credential-id uint) (verification-step uint))
    ;; Retrieves a specific step in the verification trail for a given credential.
    (map-get? verification-trail { credential-id: credential-id, verification-step: verification-step }))

;; Institution Management Functions

(define-public (register-institution (institution-name (string-ascii 50)))
    ;; Registers a new institution. Ensures the institution is not already registered.
    (begin
        (asserts! (is-none (get-institution-data tx-sender)) err-institution-registered)
        (map-set educational-institutions 
            tx-sender 
            { institution-name: institution-name, accredited: false }) ;; Initially, the institution is not accredited.
        (ok true)))

(define-public (accredit-institution (institution principal))
    ;; Accredits an institution, marking them as legitimate.
    (begin
        (asserts! (is-eq tx-sender authority-controller) err-controller-only) ;; Only the authority controller can accredit.
        (map-set educational-institutions 
            institution 
            (merge (unwrap! (get-institution-data institution) err-invalid-credential)
                  { accredited: true })) ;; Update the accredited status to true.
        (ok true)))

;; Credential Management Functions

(define-public (issue-credential 
    (credential-name (string-ascii 50))
    (honors-level bool)
    (credit-hours uint))
    ;; Issues a new credential associated with the institution. Only accredited institutions can issue credentials.
    (let (
        (institution-info (unwrap! (get-institution-data tx-sender) err-not-institution))
        (credential-id (+ (var-get newest-credential-id) u1)) ;; Increment the newest used credential ID.
        )
        (asserts! (get-accreditation-status institution-info) err-access-denied) ;; Ensure the institution is accredited.
        (map-set academic-credentials credential-id
            {
                issuing-institution: tx-sender,
                credential-name: credential-name,
                current-status: "issued", ;; Initial status is "issued".
                credential-holder: tx-sender,
                status-timestamp: block-height, ;; Current block height as timestamp.
                honors-level: honors-level,
                credit-hours: credit-hours
            })
        (var-set newest-credential-id credential-id) ;; Update the newest credential ID.
        (ok credential-id)))

;; Verification Tracking Functions

(define-public (add-verification-step 
    (credential-id uint)
    (verification-step uint)
    (verification-location (string-ascii 50)))
    ;; Adds a new step in the verification trail for the given credential.
    (let ((credential-data (unwrap! (get-credential-data credential-id) err-invalid-credential)))
        (asserts! (is-eq (get-credential-holder credential-data) tx-sender) err-access-denied) ;; Only the credential holder can update the credential's status.
        (map-set verification-trail
            { credential-id: credential-id, verification-step: verification-step }
            {
                verifier: tx-sender,
                verification-location: verification-location,
                verification-timestamp: block-height,
                verification-complete: false ;; Initially, the step is incomplete.
            })
        (ok true)))

;; Transfer and Payment Functions

(define-public (transfer-credential 
    (credential-id uint)
    (new-holder principal))
    ;; Transfers ownership of the credential to a new holder.
    (let ((credential-data (unwrap! (get-credential-data credential-id) err-invalid-credential)))
        (asserts! (is-eq (get-credential-holder credential-data) tx-sender) err-access-denied) ;; Only the credential holder can transfer.
        (map-set academic-credentials credential-id
            (merge credential-data {
                credential-holder: new-holder, ;; Update the credential holder to the new holder.
                current-status: "transferred", ;; Update status to "transferred".
                status-timestamp: block-height
            }))
        (ok true)))

(define-public (process-credential-fee 
    (credential-id uint))
    ;; Processes fee for the credential. The student pays the institution.
    (let ((credential-data (unwrap! (get-credential-data credential-id) err-invalid-credential)))
        (try! (stx-transfer? 
            (get-credit-hours credential-data) ;; Transfer the credit hours value in STX.
            tx-sender
            (get-issuing-institution credential-data)))
        (map-set academic-credentials credential-id
            (merge credential-data {
                current-status: "fee-paid", ;; Update status to "fee-paid".
                status-timestamp: block-height
            }))
        (ok true)))

;; Honors Verification Functions

(define-read-only (verify-honors-status (credential-id uint))
    ;; Checks if a credential is marked as honors level.
    (match (get-credential-data credential-id)
        credential-data (ok (get-honors-level credential-data))
        err-invalid-credential))

;; Helper Functions for Data Access

(define-private (get-credential-holder (credential-data {
        issuing-institution: principal,
        credential-name: (string-ascii 50),
        current-status: (string-ascii 20),
        credential-holder: principal,
        status-timestamp: uint,
        honors-level: bool,
        credit-hours: uint
    }))
    ;; Returns the credential holder.
    (get credential-holder credential-data))

(define-private (get-credit-hours (credential-data {
        issuing-institution: principal,
        credential-name: (string-ascii 50),
        current-status: (string-ascii 20),
        credential-holder: principal,
        status-timestamp: uint,
        honors-level: bool,
        credit-hours: uint
    }))
    ;; Returns the credit hours of the credential.
    (get credit-hours credential-data))

(define-private (get-issuing-institution (credential-data {
        issuing-institution: principal,
        credential-name: (string-ascii 50),
        current-status: (string-ascii 20),
        credential-holder: principal,
        status-timestamp: uint,
        honors-level: bool,
        credit-hours: uint
    }))
    ;; Returns the issuing institution of the credential.
    (get issuing-institution credential-data))

(define-private (get-accreditation-status (institution-info {
        institution-name: (string-ascii 50),
        accredited: bool
    }))
    ;; Returns whether the institution is accredited.
    (get accredited institution-info))

(define-private (get-honors-level (credential-data {
        issuing-institution: principal,
        credential-name: (string-ascii 50),
        current-status: (string-ascii 20),
        credential-holder: principal,
        status-timestamp: uint,
        honors-level: bool,
        credit-hours: uint
    }))
    ;; Returns whether the credential is marked as honors level.
    (get honors-level credential-data))