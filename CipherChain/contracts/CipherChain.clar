;; CipherChain - Decentralized Secret Message Network
;; Written in Clarity for Stacks blockchain

;; Error codes
(define-constant err-cipher-master-only (err u100))
(define-constant err-secret-already-revealed (err u101))
(define-constant err-secret-still-encrypted (err u102))
(define-constant err-invalid-secret (err u103))
(define-constant err-secret-buried (err u104))
(define-constant err-invalid-encryption-time (err u105))
(define-constant err-invalid-codename-length (err u106))
(define-constant err-invalid-whisper-length (err u107))
(define-constant err-invalid-cipher-mode (err u108))
(define-constant err-secret-destroyed (err u109))
(define-constant err-self-whisper (err u110))
(define-constant err-network-silenced (err u111))
(define-constant err-invalid-fragments (err u112))
(define-constant err-invalid-cipher-key (err u113))
(define-constant err-invalid-agent (err u114))
(define-constant err-invalid-shadow-flag (err u115))

;; Constants
(define-constant cipher-master tx-sender)
(define-constant max-codename-length u64)
(define-constant max-whisper-length u256)
(define-constant min-encryption-time u1)
(define-constant max-encryption-time u52560)
(define-constant intel-mode "intel")
(define-constant image-mode "image")
(define-constant audio-mode "audio")

;; Data Variables
(define-data-var total-secrets uint u0)
(define-data-var cipher-entropy uint u1)
(define-data-var network-silenced bool false)

;; Define secret message structure
(define-map secret-messages uint {
    agent: principal,
    cipher-key: (string-ascii 256),
    decryption-height: uint,
    is-shadow: bool,
    is-revealed: bool,
    is-destroyed: bool,
    target-agent: (optional principal),
    endorsements: uint,
    violations: uint,
    cipher-mode: (string-ascii 5)
})

;; Define message metadata
(define-map message-intel uint {
    codename: (string-ascii 64),
    whisper: (string-ascii 256),
    inception-height: uint,
    last-access: uint,
    fragments: (list 5 (string-ascii 32))
})

;; Agent operation tracking
(define-map agent-operations principal {
    secrets-planted: uint,
    secrets-revealed: uint,
    endorsements-given: uint
})

;; Message endorsement tracking
(define-map message-endorsements (tuple (secret-id uint) (agent principal)) bool)

;; Private validation functions
(define-private (is-valid-cipher-mode (cipher-mode (string-ascii 5)))
    (and 
        (is-some (as-max-len? cipher-mode u5))
        (or 
            (is-eq cipher-mode intel-mode)
            (is-eq cipher-mode image-mode)
            (is-eq cipher-mode audio-mode)
        )))

(define-private (sanitize-cipher-key (cipher-key (string-ascii 256)))
    (match (as-max-len? cipher-key u256)
        success (ok cipher-key)
        (err err-invalid-cipher-key)))

(define-private (sanitize-encryption-time (encryption-time uint))
    (if (and (>= encryption-time min-encryption-time) (<= encryption-time max-encryption-time))
        (ok encryption-time)
        (err err-invalid-encryption-time)))

(define-private (sanitize-codename (codename (string-ascii 64)))
    (match (as-max-len? codename u64)
        success (if (<= (len codename) max-codename-length)
            (ok codename)
            (err err-invalid-codename-length))
        (err err-invalid-codename-length)))

(define-private (sanitize-whisper (whisper (string-ascii 256)))
    (match (as-max-len? whisper u256)
        success (if (<= (len whisper) max-whisper-length)
            (ok whisper)
            (err err-invalid-whisper-length))
        (err err-invalid-whisper-length)))

(define-private (sanitize-fragments (fragments (list 5 (string-ascii 32))))
    (match (as-max-len? fragments u5)
        success (ok fragments)
        (err err-invalid-fragments)))

(define-private (sanitize-agent (agent (optional principal)))
    (ok agent))

(define-private (sanitize-is-shadow (is-shadow bool))
    (if (or (is-eq is-shadow true) (is-eq is-shadow false))
        (ok is-shadow)
        (err err-invalid-shadow-flag)))

(define-private (validate-secret-params 
    (codename (string-ascii 64))
    (whisper (string-ascii 256))
    (cipher-mode (string-ascii 5))
    (encryption-time uint)
    (cipher-key (string-ascii 256))
    (fragments (list 5 (string-ascii 32))))
    (begin
        (asserts! (is-some (as-max-len? codename u64)) (err err-invalid-codename-length))
        (asserts! (is-some (as-max-len? whisper u256)) (err err-invalid-whisper-length))
        (asserts! (is-valid-cipher-mode cipher-mode) (err err-invalid-cipher-mode))
        (try! (sanitize-encryption-time encryption-time))
        (asserts! (is-some (as-max-len? cipher-key u256)) (err err-invalid-cipher-key))
        (asserts! (is-some (as-max-len? fragments u5)) (err err-invalid-fragments))
        (ok true)))

(define-private (update-agent-stats (agent principal) (mission (string-ascii 7)))
    (let ((current-stats (default-to 
            { secrets-planted: u0, secrets-revealed: u0, endorsements-given: u0 }
            (map-get? agent-operations agent))))
        (if (is-eq mission "plant")
            (map-set agent-operations agent (merge current-stats { secrets-planted: (+ (get secrets-planted current-stats) u1) }))
            (if (is-eq mission "reveal")
                (map-set agent-operations agent (merge current-stats { secrets-revealed: (+ (get secrets-revealed current-stats) u1) }))
                (if (is-eq mission "endorse")
                    (map-set agent-operations agent (merge current-stats { endorsements-given: (+ (get endorsements-given current-stats) u1) }))
                    false)))))

;; Public functions

;; Network management
(define-public (toggle-network-silence)
    (begin
        (asserts! (is-eq tx-sender cipher-master) (err err-cipher-master-only))
        (ok (var-set network-silenced (not (var-get network-silenced))))))

;; Plant a new secret message
(define-public (plant-secret 
    (cipher-key (string-ascii 256)) 
    (codename (string-ascii 64))
    (whisper (string-ascii 256))
    (cipher-mode (string-ascii 5))
    (encryption-time uint)
    (is-shadow bool)
    (target-agent (optional principal))
    (fragments (list 5 (string-ascii 32))))
    
    (begin
        (asserts! (not (var-get network-silenced)) (err err-network-silenced))
        (try! (validate-secret-params codename whisper cipher-mode encryption-time cipher-key fragments))
        
        (let ((secret-id (var-get total-secrets))
              (validated-cipher-key (try! (sanitize-cipher-key cipher-key)))
              (validated-encryption-time (try! (sanitize-encryption-time encryption-time)))
              (validated-is-shadow (try! (sanitize-is-shadow is-shadow)))
              (validated-target-agent (sanitize-agent target-agent))
              (validated-codename (try! (sanitize-codename codename)))
              (validated-whisper (try! (sanitize-whisper whisper)))
              (validated-fragments (try! (sanitize-fragments fragments)))
              (decryption-height (+ block-height validated-encryption-time)))
            
            ;; Store secret data
            (map-set secret-messages secret-id {
                agent: tx-sender,
                cipher-key: validated-cipher-key,
                decryption-height: decryption-height,
                is-shadow: validated-is-shadow,
                is-revealed: false,
                is-destroyed: false,
                target-agent: (unwrap! validated-target-agent (err err-invalid-agent)),
                endorsements: u0,
                violations: u0,
                cipher-mode: cipher-mode
            })
            
            ;; Store metadata
            (map-set message-intel secret-id {
                codename: validated-codename,
                whisper: validated-whisper,
                inception-height: block-height,
                last-access: block-height,
                fragments: validated-fragments
            })
            
            ;; Update stats
            (update-agent-stats tx-sender "plant")
            
            ;; Increment total secrets
            (var-set total-secrets (+ secret-id u1))
            (ok secret-id))))

;; Reveal a secret message
(define-public (reveal-secret (secret-id uint))
    (let ((secret (unwrap! (map-get? secret-messages secret-id) (err err-invalid-secret))))
        (asserts! (not (var-get network-silenced)) (err err-network-silenced))
        (asserts! (not (get is-destroyed secret)) (err err-secret-destroyed))
        (asserts! (>= block-height (get decryption-height secret)) (err err-secret-still-encrypted))
        (asserts! (not (get is-revealed secret)) (err err-secret-already-revealed))
        (asserts! (or
            (is-none (get target-agent secret))
            (is-eq (some tx-sender) (get target-agent secret)))
            (err err-cipher-master-only))
        
        ;; Mark as revealed and update stats
        (map-set secret-messages secret-id (merge secret { is-revealed: true }))
        (update-agent-stats tx-sender "reveal")
        (ok true)))

;; Endorse a secret message
(define-public (endorse-secret (secret-id uint))
    (let ((secret (unwrap! (map-get? secret-messages secret-id) (err err-invalid-secret)))
          (endorsement-key {secret-id: secret-id, agent: tx-sender}))
        (asserts! (not (var-get network-silenced)) (err err-network-silenced))
        (asserts! (not (get is-destroyed secret)) (err err-secret-destroyed))
        (asserts! (>= block-height (get decryption-height secret)) (err err-secret-still-encrypted))
        (asserts! (is-none (map-get? message-endorsements endorsement-key)) (err err-secret-already-revealed))
        
        ;; Update endorsements count and record agent interaction
        (map-set secret-messages secret-id (merge secret { endorsements: (+ (get endorsements secret) u1) }))
        (map-set message-endorsements endorsement-key true)
        (update-agent-stats tx-sender "endorse")
        (ok true)))

;; Report security violation
(define-public (report-violation (secret-id uint))
    (let ((secret (unwrap! (map-get? secret-messages secret-id) (err err-invalid-secret))))
        (asserts! (not (var-get network-silenced)) (err err-network-silenced))
        (asserts! (not (get is-destroyed secret)) (err err-secret-destroyed))
        
        ;; Increment violation count
        (map-set secret-messages secret-id (merge secret { violations: (+ (get violations secret) u1) }))
        (ok true)))

;; Destroy secret (only agent or cipher master)
(define-public (destroy-secret (secret-id uint))
    (let ((secret (unwrap! (map-get? secret-messages secret-id) (err err-invalid-secret))))
        (asserts! (or 
            (is-eq tx-sender (get agent secret))
            (is-eq tx-sender cipher-master))
            (err err-cipher-master-only))
        
        (map-set secret-messages secret-id (merge secret { is-destroyed: true }))
        (ok true)))

;; Get a random unrevealed secret
(define-public (get-random-secret)
    (let ((current-seed (var-get cipher-entropy))
          (total (var-get total-secrets)))
        
        (asserts! (not (var-get network-silenced)) (err err-network-silenced))
        
        ;; Update cipher entropy
        (var-set cipher-entropy (+ current-seed block-height))
        
        ;; Get random secret ID
        (let ((random-id (mod current-seed total)))
            (ok (unwrap! (map-get? secret-messages random-id) (err err-invalid-secret))))))

;; Read functions

;; Get secret details if decrypted
(define-read-only (get-secret-details (secret-id uint))
    (let ((secret (unwrap! (map-get? secret-messages secret-id) (err err-invalid-secret))))
        (asserts! (not (get is-destroyed secret)) (err err-secret-destroyed))
        (if (>= block-height (get decryption-height secret))
            (ok {
                secret: secret,
                intel: (unwrap! (map-get? message-intel secret-id) (err err-invalid-secret))
            })
            (err err-secret-still-encrypted))))

;; Get agent statistics
(define-read-only (get-agent-stats (agent principal))
    (ok (default-to 
        { secrets-planted: u0, secrets-revealed: u0, endorsements-given: u0 }
        (map-get? agent-operations agent))))

;; Get total number of secrets
(define-read-only (get-total-secrets)
    (ok (var-get total-secrets)))

;; Check if secret is endorsed by agent
(define-read-only (is-secret-endorsed-by-agent (secret-id uint) (agent principal))
    (ok (is-some (map-get? message-endorsements {secret-id: secret-id, agent: agent}))))