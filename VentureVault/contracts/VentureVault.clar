;; VentureVault - Decentralized Startup Investment Platform
;; A smart contract for managing startup funding rounds

;; Constants
(define-constant platform-admin tx-sender)
(define-constant err-admin-only (err u100))
(define-constant err-venture-not-found (err u101))
(define-constant err-venture-exists (err u102))
(define-constant err-round-closed (err u103))
(define-constant err-round-open (err u104))
(define-constant err-target-not-met (err u105))
(define-constant err-invalid-value (err u106))
(define-constant err-not-authorized (err u107))
(define-constant err-funds-withdrawn (err u108))
(define-constant err-no-investment (err u109))

;; Data Variables
(define-data-var venture-counter uint u0)
(define-data-var service-charge uint u250) ;; 2.5% charge (250/10000)

;; Data Maps
(define-map ventures
  uint
  {
    founder: principal,
    startup-name: (string-ascii 100),
    pitch: (string-ascii 500),
    target-capital: uint,
    capital-raised: uint,
    round-end: uint,
    open: bool,
    withdrawn: bool
  }
)

(define-map investments
  {venture-id: uint, investor: principal}
  uint
)

(define-map venture-investors
  {venture-id: uint, investor: principal}
  bool
)

;; Read-only functions
(define-read-only (get-venture (venture-id uint))
  (map-get? ventures venture-id)
)

(define-read-only (get-investment (venture-id uint) (investor principal))
  (default-to u0 (map-get? investments {venture-id: venture-id, investor: investor}))
)

(define-read-only (get-venture-counter)
  (var-get venture-counter)
)

(define-read-only (get-service-charge)
  (var-get service-charge)
)

(define-read-only (is-venture-funded (venture-id uint))
  (match (map-get? ventures venture-id)
    venture (>= (get capital-raised venture) (get target-capital venture))
    false
  )
)

(define-read-only (is-round-complete (venture-id uint))
  (match (map-get? ventures venture-id)
    venture (>= stacks-block-height (get round-end venture))
    false
  )
)

;; Public functions
(define-public (launch-venture (startup-name (string-ascii 100)) (pitch (string-ascii 500)) (target-capital uint) (round-duration uint))
  (let
    (
      (venture-id (var-get venture-counter))
      (round-end (+ stacks-block-height round-duration))
    )
    (asserts! (> target-capital u0) err-invalid-value)
    (asserts! (> round-duration u0) err-invalid-value)
    
    (map-set ventures venture-id
      {
        founder: tx-sender,
        startup-name: startup-name,
        pitch: pitch,
        target-capital: target-capital,
        capital-raised: u0,
        round-end: round-end,
        open: true,
        withdrawn: false
      }
    )
    
    (var-set venture-counter (+ venture-id u1))
    (ok venture-id)
  )
)

(define-public (invest (venture-id uint) (amount uint))
  (let
    (
      (venture (unwrap! (map-get? ventures venture-id) err-venture-not-found))
      (current-investment (get-investment venture-id tx-sender))
    )
    (asserts! (get open venture) err-round-closed)
    (asserts! (< stacks-block-height (get round-end venture)) err-round-closed)
    (asserts! (> amount u0) err-invalid-value)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (map-set investments
      {venture-id: venture-id, investor: tx-sender}
      (+ current-investment amount)
    )
    
    (map-set venture-investors
      {venture-id: venture-id, investor: tx-sender}
      true
    )
    
    (map-set ventures venture-id
      (merge venture {capital-raised: (+ (get capital-raised venture) amount)})
    )
    
    (ok true)
  )
)

(define-public (withdraw-capital (venture-id uint))
  (let
    (
      (venture (unwrap! (map-get? ventures venture-id) err-venture-not-found))
      (total-raised (get capital-raised venture))
      (charge-amount (/ (* total-raised (var-get service-charge)) u10000))
      (founder-amount (- total-raised charge-amount))
    )
    (asserts! (is-eq tx-sender (get founder venture)) err-not-authorized)
    (asserts! (>= stacks-block-height (get round-end venture)) err-round-open)
    (asserts! (>= total-raised (get target-capital venture)) err-target-not-met)
    (asserts! (not (get withdrawn venture)) err-funds-withdrawn)
    
    (try! (as-contract (stx-transfer? founder-amount tx-sender (get founder venture))))
    (try! (as-contract (stx-transfer? charge-amount tx-sender platform-admin)))
    
    (map-set ventures venture-id
      (merge venture {withdrawn: true, open: false})
    )
    
    (ok founder-amount)
  )
)

(define-public (withdraw-investment (venture-id uint))
  (let
    (
      (venture (unwrap! (map-get? ventures venture-id) err-venture-not-found))
      (investment-amount (get-investment venture-id tx-sender))
    )
    (asserts! (>= stacks-block-height (get round-end venture)) err-round-open)
    (asserts! (< (get capital-raised venture) (get target-capital venture)) err-target-not-met)
    (asserts! (> investment-amount u0) err-no-investment)
    
    (try! (as-contract (stx-transfer? investment-amount tx-sender tx-sender)))
    
    (map-set investments
      {venture-id: venture-id, investor: tx-sender}
      u0
    )
    
    (ok investment-amount)
  )
)

(define-public (close-venture (venture-id uint))
  (let
    (
      (venture (unwrap! (map-get? ventures venture-id) err-venture-not-found))
    )
    (asserts! (is-eq tx-sender (get founder venture)) err-not-authorized)
    (asserts! (get open venture) err-round-closed)
    
    (map-set ventures venture-id
      (merge venture {open: false})
    )
    
    (ok true)
  )
)

(define-public (adjust-service-charge (new-charge uint))
  (begin
    (asserts! (is-eq tx-sender platform-admin) err-admin-only)
    (asserts! (<= new-charge u1000) err-invalid-value) ;; Max 10% charge
    (var-set service-charge new-charge)
    (ok true)
  )
)