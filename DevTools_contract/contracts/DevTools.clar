;; title: DevTools
;; version: 1.0.0
;; summary: Developer tool and API access subscription management
;; description: Smart contract for managing developer tool subscriptions with tiered access levels

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-tier (err u103))
(define-constant err-subscription-expired (err u104))
(define-constant err-invalid-duration (err u105))
(define-constant err-insufficient-payment (err u106))

;; Subscription tiers
(define-constant TIER-BASIC u1)
(define-constant TIER-PRO u2)
(define-constant TIER-ENTERPRISE u3)

;; Subscription prices (in micro-STX)
(define-constant PRICE-BASIC u1000000) ;; 1 STX per month
(define-constant PRICE-PRO u5000000) ;; 5 STX per month
(define-constant PRICE-ENTERPRISE u20000000) ;; 20 STX per month

;; Data variables
(define-data-var total-subscriptions uint u0)
(define-data-var total-revenue uint u0)

;; Data maps
(define-map subscriptions
  principal
  {
    tier: uint,
    expiration: uint,
    created-at: uint,
    api-calls-used: uint
  }
)

(define-map tier-limits
  uint
  {
    api-calls-per-month: uint,
    max-projects: uint
  }
)

(define-map user-projects
  { user: principal, project-id: uint }
  {
    name: (string-ascii 50),
    created-at: uint,
    is-active: bool
  }
)

(define-map user-project-count principal uint)

;; Initialize tier limits
(map-set tier-limits TIER-BASIC { api-calls-per-month: u10000, max-projects: u3 })
(map-set tier-limits TIER-PRO { api-calls-per-month: u100000, max-projects: u10 })
(map-set tier-limits TIER-ENTERPRISE { api-calls-per-month: u1000000, max-projects: u100 })

;; Private functions

(define-private (get-tier-price (tier uint))
  (if (is-eq tier TIER-BASIC)
    PRICE-BASIC
    (if (is-eq tier TIER-PRO)
      PRICE-PRO
      (if (is-eq tier TIER-ENTERPRISE)
        PRICE-ENTERPRISE
        u0
      )
    )
  )
)

(define-private (is-valid-tier (tier uint))
  (or (is-eq tier TIER-BASIC)
      (or (is-eq tier TIER-PRO)
          (is-eq tier TIER-ENTERPRISE)))
)

;; Public functions

(define-public (subscribe (tier uint) (duration-months uint))
  (let
    (
      (subscriber tx-sender)
      (price (get-tier-price tier))
      (total-cost (* price duration-months))
    )
    (asserts! (is-valid-tier tier) err-invalid-tier)
    (asserts! (> duration-months u0) err-invalid-duration)

    ;; Transfer payment to contract
    (try! (stx-transfer? total-cost subscriber (as-contract tx-sender)))

    ;; Update total revenue
    (var-set total-revenue (+ (var-get total-revenue) total-cost))

    ;; Create or update subscription
    (match (map-get? subscriptions subscriber)
      existing-sub
        ;; Extend existing subscription
        (begin
          (map-set subscriptions subscriber
            {
              tier: tier,
              expiration: (if (> (get expiration existing-sub) stacks-block-height)
                            (+ (get expiration existing-sub) (* duration-months u4320))
                            (+ stacks-block-height (* duration-months u4320))),
              created-at: (get created-at existing-sub),
              api-calls-used: u0
            }
          )
          (ok true)
        )
      ;; Create new subscription
      (begin
        (map-set subscriptions subscriber
          {
            tier: tier,
            expiration: (+ stacks-block-height (* duration-months u4320)),
            created-at: stacks-block-height,
            api-calls-used: u0
          }
        )
        (var-set total-subscriptions (+ (var-get total-subscriptions) u1))
        (ok true)
      )
    )
  )
)

(define-public (cancel-subscription)
  (let
    (
      (subscriber tx-sender)
      (subscription (unwrap! (map-get? subscriptions subscriber) err-not-found))
    )
    (map-delete subscriptions subscriber)
    (ok true)
  )
)

(define-public (upgrade-subscription (new-tier uint))
  (let
    (
      (subscriber tx-sender)
      (subscription (unwrap! (map-get? subscriptions subscriber) err-not-found))
      (current-tier (get tier subscription))
    )
    (asserts! (is-valid-tier new-tier) err-invalid-tier)
    (asserts! (> new-tier current-tier) err-invalid-tier)
    (asserts! (> (get expiration subscription) stacks-block-height) err-subscription-expired)

    (map-set subscriptions subscriber
      (merge subscription { tier: new-tier })
    )
    (ok true)
  )
)

(define-public (add-project (project-id uint) (project-name (string-ascii 50)))
  (let
    (
      (user tx-sender)
      (subscription (unwrap! (map-get? subscriptions user) err-not-found))
      (tier-info (unwrap! (map-get? tier-limits (get tier subscription)) err-invalid-tier))
      (current-projects (default-to u0 (map-get? user-project-count user)))
    )
    (asserts! (> (get expiration subscription) stacks-block-height) err-subscription-expired)
    (asserts! (< current-projects (get max-projects tier-info)) err-invalid-tier)
    (asserts! (is-none (map-get? user-projects { user: user, project-id: project-id })) err-already-exists)

    (map-set user-projects
      { user: user, project-id: project-id }
      {
        name: project-name,
        created-at: stacks-block-height,
        is-active: true
      }
    )
    (map-set user-project-count user (+ current-projects u1))
    (ok true)
  )
)

(define-public (deactivate-project (project-id uint))
  (let
    (
      (user tx-sender)
      (project (unwrap! (map-get? user-projects { user: user, project-id: project-id }) err-not-found))
    )
    (map-set user-projects
      { user: user, project-id: project-id }
      (merge project { is-active: false })
    )
    (ok true)
  )
)

(define-public (record-api-call)
  (let
    (
      (user tx-sender)
      (subscription (unwrap! (map-get? subscriptions user) err-not-found))
      (tier-info (unwrap! (map-get? tier-limits (get tier subscription)) err-invalid-tier))
    )
    (asserts! (> (get expiration subscription) stacks-block-height) err-subscription-expired)
    (asserts! (< (get api-calls-used subscription) (get api-calls-per-month tier-info)) err-invalid-tier)

    (map-set subscriptions user
      (merge subscription { api-calls-used: (+ (get api-calls-used subscription) u1) })
    )
    (ok true)
  )
)

(define-public (reset-api-calls (user principal))
  (let
    (
      (subscription (unwrap! (map-get? subscriptions user) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)

    (map-set subscriptions user
      (merge subscription { api-calls-used: u0 })
    )
    (ok true)
  )
)

(define-public (withdraw (amount uint) (recipient principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (as-contract (stx-transfer? amount tx-sender recipient))
  )
)

;; Read-only functions

(define-read-only (get-subscription (user principal))
  (map-get? subscriptions user)
)

(define-read-only (is-subscription-active (user principal))
  (match (map-get? subscriptions user)
    subscription (ok (> (get expiration subscription) stacks-block-height))
    (ok false)
  )
)

(define-read-only (get-tier-info (tier uint))
  (map-get? tier-limits tier)
)

(define-read-only (get-project (user principal) (project-id uint))
  (map-get? user-projects { user: user, project-id: project-id })
)

(define-read-only (get-user-project-count (user principal))
  (ok (default-to u0 (map-get? user-project-count user)))
)

(define-read-only (get-total-subscriptions)
  (ok (var-get total-subscriptions))
)

(define-read-only (get-total-revenue)
  (ok (var-get total-revenue))
)

(define-read-only (get-contract-balance)
  (ok (stx-get-balance (as-contract tx-sender)))
)

(define-read-only (can-make-api-call (user principal))
  (match (map-get? subscriptions user)
    subscription
      (match (map-get? tier-limits (get tier subscription))
        tier-info
          (ok (and
                (> (get expiration subscription) stacks-block-height)
                (< (get api-calls-used subscription) (get api-calls-per-month tier-info))
              ))
        (ok false)
      )
    (ok false)
  )
)
