(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-EVENT (err u101))
(define-constant ERR-INVALID-TICKET (err u102))
(define-constant ERR-NOT-TICKET-OWNER (err u103))
(define-constant ERR-EVENT-NOT-ACTIVE (err u104))
(define-constant ERR-PRICE-TOO-HIGH (err u105))
(define-constant ERR-TRANSFER-LIMIT-EXCEEDED (err u106))
(define-constant ERR-INSUFFICIENT-PAYMENT (err u107))
(define-constant ERR-EVENT-ENDED (err u108))
(define-constant ERR-INVALID-PRICE (err u109))

(define-constant ERR-BUNDLE-NOT-AVAILABLE (err u114))
(define-constant ERR-INVALID-BUNDLE-SIZE (err u115))
(define-constant ERR-BUNDLE-LIMIT-EXCEEDED (err u116))

(define-constant ERR-RESERVATION-EXPIRED (err u117))
(define-constant ERR-RESERVATION-NOT-FOUND (err u118))
(define-constant ERR-TICKET-RESERVED (err u119))
(define-constant ERR-NOT-RESERVER (err u120))
(define-constant ERR-INVALID-RESERVATION-WINDOW (err u121))

(define-data-var event-counter uint u0)
(define-data-var ticket-counter uint u0)

(define-map events 
  uint 
  {
    creator: principal,
    name: (string-ascii 50),
    total-tickets: uint,
    tickets-sold: uint,
    base-price: uint,
    max-resale-price: uint,
    start-block: uint,
    end-block: uint,
    active: bool
  }
)

(define-map tickets 
  uint 
  {
    event-id: uint,
    owner: principal,
    original-price: uint,
    current-price: uint,
    transfer-count: uint,
    is-for-sale: bool
  }
)

(define-map user-transfers 
  {user: principal, event: uint} 
  uint
)

(define-map transfer-limits 
  uint 
  uint
)

(define-read-only (get-event (event-id uint))
  (map-get? events event-id)
)

(define-read-only (get-ticket (ticket-id uint))
  (map-get? tickets ticket-id)
)

(define-read-only (get-user-transfer-count (user principal) (event-id uint))
  (default-to u0 (map-get? user-transfers {user: user, event: event-id}))
)

(define-read-only (get-transfer-limit (event-id uint))
  (default-to u3 (map-get? transfer-limits event-id))
)

(define-read-only (get-event-counter)
  (var-get event-counter)
)

(define-read-only (get-ticket-counter)
  (var-get ticket-counter)
)

(define-read-only (is-event-active (event-id uint))
  (match (map-get? events event-id)
    event-data 
    (and 
      (get active event-data)
      (>= stacks-block-height (get start-block event-data))
      (< stacks-block-height (get end-block event-data))
    )
    false
  )
)

(define-public (create-event 
  (name (string-ascii 50)) 
  (total-tickets uint) 
  (base-price uint) 
  (max-resale-price uint)
  (start-block uint) 
  (end-block uint)
)
  (let ((event-id (+ (var-get event-counter) u1)))
    (asserts! (> total-tickets u0) ERR-INVALID-EVENT)
    (asserts! (> base-price u0) ERR-INVALID-PRICE)
    (asserts! (>= max-resale-price base-price) ERR-INVALID-PRICE)
    (asserts! (> end-block start-block) ERR-INVALID-EVENT)
    (asserts! (> end-block stacks-block-height) ERR-INVALID-EVENT)
    
    (map-set events event-id {
      creator: tx-sender,
      name: name,
      total-tickets: total-tickets,
      tickets-sold: u0,
      base-price: base-price,
      max-resale-price: max-resale-price,
      start-block: start-block,
      end-block: end-block,
      active: true
    })
    
    (map-set transfer-limits event-id u3)
    (var-set event-counter event-id)
    (ok event-id)
  )
)

(define-public (buy-ticket (event-id uint))
  (let (
    (event-data (unwrap! (map-get? events event-id) ERR-INVALID-EVENT))
    (ticket-id (+ (var-get ticket-counter) u1))
    (base-price (get base-price event-data))
  )
    (asserts! (is-event-active event-id) ERR-EVENT-NOT-ACTIVE)
    (asserts! (< (get tickets-sold event-data) (get total-tickets event-data)) ERR-INVALID-TICKET)
    
    (try! (stx-transfer? base-price tx-sender (get creator event-data)))
    
    (map-set tickets ticket-id {
      event-id: event-id,
      owner: tx-sender,
      original-price: base-price,
      current-price: base-price,
      transfer-count: u0,
      is-for-sale: false
    })
    
    (map-set events event-id 
      (merge event-data {tickets-sold: (+ (get tickets-sold event-data) u1)})
    )
    
    (var-set ticket-counter ticket-id)
    (ok ticket-id)
  )
)

(define-public (list-ticket-for-sale (ticket-id uint) (price uint))
  (let ((ticket-data (unwrap! (map-get? tickets ticket-id) ERR-INVALID-TICKET)))
    (asserts! (is-eq (get owner ticket-data) tx-sender) ERR-NOT-TICKET-OWNER)
    (let ((event-data (unwrap! (map-get? events (get event-id ticket-data)) ERR-INVALID-EVENT)))
      (asserts! (is-event-active (get event-id ticket-data)) ERR-EVENT-NOT-ACTIVE)
      (asserts! (<= price (get max-resale-price event-data)) ERR-PRICE-TOO-HIGH)
      (asserts! (> price u0) ERR-INVALID-PRICE)
      
      (map-set tickets ticket-id 
        (merge ticket-data {current-price: price, is-for-sale: true})
      )
      (ok true)
    )
  )
)

(define-public (buy-resale-ticket (ticket-id uint))
  (let (
    (ticket-data (unwrap! (map-get? tickets ticket-id) ERR-INVALID-TICKET))
    (seller (get owner ticket-data))
    (price (get current-price ticket-data))
  )
    (asserts! (get is-for-sale ticket-data) ERR-INVALID-TICKET)
    (asserts! (is-event-active (get event-id ticket-data)) ERR-EVENT-NOT-ACTIVE)
    (asserts! (not (is-eq tx-sender seller)) ERR-NOT-AUTHORIZED)
    
    (let (
      (transfer-count (get-user-transfer-count tx-sender (get event-id ticket-data)))
      (transfer-limit (get-transfer-limit (get event-id ticket-data)))
    )
      (asserts! (< transfer-count transfer-limit) ERR-TRANSFER-LIMIT-EXCEEDED)
      
      (try! (stx-transfer? price tx-sender seller))
      
      (map-set tickets ticket-id 
        (merge ticket-data {
          owner: tx-sender,
          transfer-count: (+ (get transfer-count ticket-data) u1),
          is-for-sale: false
        })
      )
      
      (map-set user-transfers 
        {user: tx-sender, event: (get event-id ticket-data)} 
        (+ transfer-count u1)
      )
      
      (ok true)
    )
  )
)

(define-public (set-transfer-limit (event-id uint) (limit uint))
  (let ((event-data (unwrap! (map-get? events event-id) ERR-INVALID-EVENT)))
    (asserts! (is-eq tx-sender (get creator event-data)) ERR-NOT-AUTHORIZED)
    (asserts! (> limit u0) ERR-INVALID-EVENT)
    
    (map-set transfer-limits event-id limit)
    (ok true)
  )
)

(define-public (end-event (event-id uint))
  (let ((event-data (unwrap! (map-get? events event-id) ERR-INVALID-EVENT)))
    (asserts! (is-eq tx-sender (get creator event-data)) ERR-NOT-AUTHORIZED)
    
    (map-set events event-id (merge event-data {active: false}))
    (ok true)
  )
)


(define-constant ERR-REFUND-WINDOW-CLOSED (err u110))
(define-constant ERR-REFUND-ALREADY-REQUESTED (err u111))
(define-constant ERR-NO-ESCROW-BALANCE (err u112))
(define-constant ERR-REFUND-NOT-REQUESTED (err u113))

(define-map escrow-balances
  uint
  {holder: principal, amount: uint, refund-requested: bool, refund-deadline: uint}
)

(define-map event-refund-policies
  uint
  {refundable: bool, refund-window: uint}
)

(define-read-only (get-escrow-balance (ticket-id uint))
  (map-get? escrow-balances ticket-id)
)

(define-read-only (get-refund-policy (event-id uint))
  (map-get? event-refund-policies event-id)
)

(define-public (set-refund-policy (event-id uint) (refundable bool) (refund-window uint))
  (let ((event-data (unwrap! (map-get? events event-id) ERR-INVALID-EVENT)))
    (asserts! (is-eq tx-sender (get creator event-data)) ERR-NOT-AUTHORIZED)
    (map-set event-refund-policies event-id {refundable: refundable, refund-window: refund-window})
    (ok true)
  )
)

(define-public (buy-refundable-ticket (event-id uint))
  (let (
    (event-data (unwrap! (map-get? events event-id) ERR-INVALID-EVENT))
    (refund-policy (unwrap! (map-get? event-refund-policies event-id) ERR-INVALID-EVENT))
    (ticket-id (+ (var-get ticket-counter) u1))
    (base-price (get base-price event-data))
  )
    (asserts! (get refundable refund-policy) ERR-INVALID-EVENT)
    (asserts! (is-event-active event-id) ERR-EVENT-NOT-ACTIVE)
    (asserts! (< (get tickets-sold event-data) (get total-tickets event-data)) ERR-INVALID-TICKET)
    
    (map-set tickets ticket-id {
      event-id: event-id,
      owner: tx-sender,
      original-price: base-price,
      current-price: base-price,
      transfer-count: u0,
      is-for-sale: false
    })
    
    (map-set escrow-balances ticket-id {
      holder: tx-sender,
      amount: base-price,
      refund-requested: false,
      refund-deadline: (+ stacks-block-height (get refund-window refund-policy))
    })
    
    (map-set events event-id 
      (merge event-data {tickets-sold: (+ (get tickets-sold event-data) u1)})
    )
    
    (var-set ticket-counter ticket-id)
    (ok ticket-id)
  )
)

(define-public (request-refund (ticket-id uint))
  (let (
    (ticket-data (unwrap! (map-get? tickets ticket-id) ERR-INVALID-TICKET))
    (escrow-data (unwrap! (map-get? escrow-balances ticket-id) ERR-NO-ESCROW-BALANCE))
  )
    (asserts! (is-eq (get owner ticket-data) tx-sender) ERR-NOT-TICKET-OWNER)
    (asserts! (not (get refund-requested escrow-data)) ERR-REFUND-ALREADY-REQUESTED)
    (asserts! (< stacks-block-height (get refund-deadline escrow-data)) ERR-REFUND-WINDOW-CLOSED)
    
    (map-set escrow-balances ticket-id (merge escrow-data {refund-requested: true}))
    (ok true)
  )
)

(define-public (process-refund (ticket-id uint) (approve bool))
  (let (
    (ticket-data (unwrap! (map-get? tickets ticket-id) ERR-INVALID-TICKET))
    (event-data (unwrap! (map-get? events (get event-id ticket-data)) ERR-INVALID-EVENT))
    (escrow-data (unwrap! (map-get? escrow-balances ticket-id) ERR-NO-ESCROW-BALANCE))
  )
    (asserts! (is-eq tx-sender (get creator event-data)) ERR-NOT-AUTHORIZED)
    (asserts! (get refund-requested escrow-data) ERR-REFUND-NOT-REQUESTED)
    
    (if approve
      (begin
        (try! (stx-transfer? (get amount escrow-data) tx-sender (get holder escrow-data)))
        (map-delete escrow-balances ticket-id)
        (map-delete tickets ticket-id)
        (ok true)
      )
      (begin
        (try! (stx-transfer? (get amount escrow-data) tx-sender (get creator event-data)))
        (map-delete escrow-balances ticket-id)
        (ok false)
      )
    )
  )
)

(define-map ticket-bundles
  uint
  {bundle-size: uint, discount-percent: uint, max-per-user: uint, active: bool}
)

(define-map user-bundle-purchases
  {user: principal, event: uint}
  uint
)

(define-read-only (get-bundle-config (event-id uint))
  (map-get? ticket-bundles event-id)
)

(define-read-only (get-user-bundle-count (user principal) (event-id uint))
  (default-to u0 (map-get? user-bundle-purchases {user: user, event: event-id}))
)

(define-public (create-bundle (event-id uint) (bundle-size uint) (discount-percent uint) (max-per-user uint))
  (let ((event-data (unwrap! (map-get? events event-id) ERR-INVALID-EVENT)))
    (asserts! (is-eq tx-sender (get creator event-data)) ERR-NOT-AUTHORIZED)
    (asserts! (and (>= bundle-size u2) (<= bundle-size u10)) ERR-INVALID-BUNDLE-SIZE)
    (asserts! (<= discount-percent u50) ERR-INVALID-PRICE)
    (asserts! (> max-per-user u0) ERR-INVALID-EVENT)
    
    (map-set ticket-bundles event-id {
      bundle-size: bundle-size,
      discount-percent: discount-percent,
      max-per-user: max-per-user,
      active: true
    })
    (ok true)
  )
)

(define-public (buy-bundle (event-id uint))
  (let (
    (event-data (unwrap! (map-get? events event-id) ERR-INVALID-EVENT))
    (bundle-config (unwrap! (map-get? ticket-bundles event-id) ERR-BUNDLE-NOT-AVAILABLE))
    (base-price (get base-price event-data))
    (bundle-size (get bundle-size bundle-config))
    (discount (get discount-percent bundle-config))
    (user-bundles (get-user-bundle-count tx-sender event-id))
  )
    (asserts! (get active bundle-config) ERR-BUNDLE-NOT-AVAILABLE)
    (asserts! (is-event-active event-id) ERR-EVENT-NOT-ACTIVE)
    (asserts! (< user-bundles (get max-per-user bundle-config)) ERR-BUNDLE-LIMIT-EXCEEDED)
    (asserts! (<= (+ (get tickets-sold event-data) bundle-size) (get total-tickets event-data)) ERR-INVALID-TICKET)
    
    (let ((bundle-price (/ (* (* base-price bundle-size) (- u100 discount)) u100)))
      (try! (stx-transfer? bundle-price tx-sender (get creator event-data)))
      
      (map-set events event-id 
        (merge event-data {tickets-sold: (+ (get tickets-sold event-data) bundle-size)})
      )
      
      (map-set user-bundle-purchases 
        {user: tx-sender, event: event-id} 
        (+ user-bundles u1)
      )
      
      (ok bundle-size)
    )
  )
)


(define-map ticket-reservations
  uint
  {reserver: principal, expiry-block: uint}
)

(define-map event-reservation-policies
  uint
  {enabled: bool, reservation-blocks: uint}
)

(define-read-only (get-reservation (ticket-id uint))
  (map-get? ticket-reservations ticket-id)
)

(define-read-only (get-reservation-policy (event-id uint))
  (map-get? event-reservation-policies event-id)
)

(define-read-only (is-reservation-valid (ticket-id uint))
  (match (map-get? ticket-reservations ticket-id)
    reservation (< stacks-block-height (get expiry-block reservation))
    false
  )
)

(define-public (set-reservation-policy (event-id uint) (enabled bool) (reservation-blocks uint))
  (let ((event-data (unwrap! (map-get? events event-id) ERR-INVALID-EVENT)))
    (asserts! (is-eq tx-sender (get creator event-data)) ERR-NOT-AUTHORIZED)
    (asserts! (or (not enabled) (> reservation-blocks u0)) ERR-INVALID-RESERVATION-WINDOW)
    (map-set event-reservation-policies event-id {enabled: enabled, reservation-blocks: reservation-blocks})
    (ok true)
  )
)

(define-public (reserve-ticket (event-id uint))
  (let (
    (event-data (unwrap! (map-get? events event-id) ERR-INVALID-EVENT))
    (policy (unwrap! (map-get? event-reservation-policies event-id) ERR-INVALID-EVENT))
    (ticket-id (+ (var-get ticket-counter) u1))
  )
    (asserts! (get enabled policy) ERR-INVALID-EVENT)
    (asserts! (is-event-active event-id) ERR-EVENT-NOT-ACTIVE)
    (asserts! (< (get tickets-sold event-data) (get total-tickets event-data)) ERR-INVALID-TICKET)
    
    (map-set tickets ticket-id {
      event-id: event-id,
      owner: CONTRACT-OWNER,
      original-price: (get base-price event-data),
      current-price: (get base-price event-data),
      transfer-count: u0,
      is-for-sale: false
    })
    
    (map-set ticket-reservations ticket-id {
      reserver: tx-sender,
      expiry-block: (+ stacks-block-height (get reservation-blocks policy))
    })
    
    (var-set ticket-counter ticket-id)
    (ok ticket-id)
  )
)

(define-public (complete-reservation (ticket-id uint))
  (let (
    (reservation (unwrap! (map-get? ticket-reservations ticket-id) ERR-RESERVATION-NOT-FOUND))
    (ticket-data (unwrap! (map-get? tickets ticket-id) ERR-INVALID-TICKET))
    (event-data (unwrap! (map-get? events (get event-id ticket-data)) ERR-INVALID-EVENT))
  )
    (asserts! (is-eq tx-sender (get reserver reservation)) ERR-NOT-RESERVER)
    (asserts! (< stacks-block-height (get expiry-block reservation)) ERR-RESERVATION-EXPIRED)
    
    (try! (stx-transfer? (get original-price ticket-data) tx-sender (get creator event-data)))
    
    (map-set tickets ticket-id (merge ticket-data {owner: tx-sender}))
    (map-set events (get event-id ticket-data) 
      (merge event-data {tickets-sold: (+ (get tickets-sold event-data) u1)})
    )
    (map-delete ticket-reservations ticket-id)
    (ok true)
  )
)

(define-public (cancel-reservation (ticket-id uint))
  (let (
    (reservation (unwrap! (map-get? ticket-reservations ticket-id) ERR-RESERVATION-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender (get reserver reservation)) ERR-NOT-RESERVER)
    (map-delete ticket-reservations ticket-id)
    (map-delete tickets ticket-id)
    (ok true)
  )
)