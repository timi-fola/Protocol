;; Protocol.clar
;; Therapeutic method IP -- treatment protocols, clinical workflows,
;; and medical procedure innovations with regulatory milestone tracking.

;; ============================================================
;; Constants
;; ============================================================

(define-constant CONTRACT-OWNER tx-sender)

;; Error codes
(define-constant ERR-NOT-AUTHORIZED        (err u100))
(define-constant ERR-NOT-FOUND             (err u101))
(define-constant ERR-ALREADY-EXISTS        (err u102))
(define-constant ERR-INVALID-STATUS        (err u103))
(define-constant ERR-INVALID-PARAMS        (err u104))
(define-constant ERR-NOT-OWNER             (err u105))
(define-constant ERR-MILESTONE-NOT-FOUND   (err u106))
(define-constant ERR-MILESTONE-COMPLETE    (err u107))
(define-constant ERR-LICENSE-EXPIRED       (err u108))
(define-constant ERR-NOT-LICENSEE          (err u109))
(define-constant ERR-TRANSFER-NOT-ALLOWED  (err u110))

;; Protocol status values
(define-constant STATUS-DRAFT        u0)  ;; initial draft / pre-clinical
(define-constant STATUS-PRECLINICAL  u1)  ;; pre-clinical research
(define-constant STATUS-PHASE1       u2)  ;; Phase I clinical trial
(define-constant STATUS-PHASE2       u3)  ;; Phase II clinical trial
(define-constant STATUS-PHASE3       u4)  ;; Phase III clinical trial
(define-constant STATUS-REGULATORY   u5)  ;; regulatory submission / review
(define-constant STATUS-APPROVED     u6)  ;; regulatory approval granted
(define-constant STATUS-MARKET       u7)  ;; on market / active use
(define-constant STATUS-REVOKED      u8)  ;; approval revoked / discontinued

;; Milestone types
(define-constant MILESTONE-IND          u0)  ;; Investigational New Drug
(define-constant MILESTONE-PHASE1-START u1)
(define-constant MILESTONE-PHASE1-END   u2)
(define-constant MILESTONE-PHASE2-START u3)
(define-constant MILESTONE-PHASE2-END   u4)
(define-constant MILESTONE-PHASE3-START u5)
(define-constant MILESTONE-PHASE3-END   u6)
(define-constant MILESTONE-NDA          u7)  ;; New Drug / Procedure Application
(define-constant MILESTONE-APPROVAL     u8)
(define-constant MILESTONE-LAUNCH       u9)
(define-constant MILESTONE-CUSTOM       u10)

;; License types
(define-constant LICENSE-EXCLUSIVE      u0)
(define-constant LICENSE-NON-EXCLUSIVE  u1)
(define-constant LICENSE-SUBLICENSABLE  u2)

;; ============================================================
;; Data Variables
;; ============================================================

(define-data-var protocol-nonce  uint u0)
(define-data-var milestone-nonce uint u0)
(define-data-var license-nonce   uint u0)
(define-data-var dispute-nonce   uint u0)

;; ============================================================
;; Data Maps
;; ============================================================

;; Core protocol registry
(define-map protocols
  { protocol-id: uint }
  {
    owner:            principal,
    title:            (string-ascii 128),
    description:      (string-ascii 512),
    protocol-type:    (string-ascii 64),  ;; e.g. "treatment", "workflow", "procedure"
    therapeutic-area: (string-ascii 64),  ;; e.g. "oncology", "cardiology"
    status:           uint,
    ip-hash:          (string-ascii 64),  ;; SHA-256 of the full IP document
    filing-block:     uint,
    last-updated:     uint,
    transferable:     bool,
    version:          uint
  }
)

;; Protocol co-owners / contributors
(define-map protocol-contributors
  { protocol-id: uint, contributor: principal }
  { share-bps: uint }  ;; basis points (0-10000)
)

;; Regulatory milestones
(define-map milestones
  { milestone-id: uint }
  {
    protocol-id:     uint,
    milestone-type:  uint,
    label:           (string-ascii 128),
    notes:           (string-ascii 512),
    target-block:    uint,             ;; expected completion block
    achieved-block:  (optional uint),  ;; actual completion block
    evidence-hash:   (string-ascii 64),
    verified-by:     (optional principal),
    complete:        bool
  }
)

;; Index: protocol -> milestone count
(define-map protocol-milestone-count
  { protocol-id: uint }
  { count: uint }
)

;; Index: protocol -> milestone id at position
(define-map protocol-milestone-index
  { protocol-id: uint, idx: uint }
  { milestone-id: uint }
)

;; License agreements
(define-map licenses
  { license-id: uint }
  {
    protocol-id:   uint,
    licensor:      principal,
    licensee:      principal,
    license-type:  uint,
    territory:     (string-ascii 64),
    royalty-bps:   uint,              ;; royalty in basis points
    start-block:   uint,
    expiry-block:  uint,              ;; 0 = perpetual
    active:        bool,
    sublicensed:   bool
  }
)

;; Index: protocol -> license count
(define-map protocol-license-count
  { protocol-id: uint }
  { count: uint }
)

;; Index: protocol -> license id at position
(define-map protocol-license-index
  { protocol-id: uint, idx: uint }
  { license-id: uint }
)

;; Disputes
(define-map disputes
  { dispute-id: uint }
  {
    protocol-id:   uint,
    claimant:      principal,
    respondent:    principal,
    reason:        (string-ascii 512),
    evidence-hash: (string-ascii 64),
    filed-block:   uint,
    resolved:      bool,
    outcome:       (string-ascii 128)
  }
)

;; Approved verifiers (can attest milestone completion)
(define-map approved-verifiers
  { verifier: principal }
  { active: bool }
)

;; ============================================================
;; Private Helpers
;; ============================================================

(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

(define-private (is-protocol-owner (protocol-id uint))
  (match (map-get? protocols { protocol-id: protocol-id })
    protocol (is-eq tx-sender (get owner protocol))
    false
  )
)

(define-private (is-approved-verifier (addr principal))
  (match (map-get? approved-verifiers { verifier: addr })
    v (get active v)
    false
  )
)

(define-private (protocol-exists (protocol-id uint))
  (is-some (map-get? protocols { protocol-id: protocol-id }))
)

(define-private (is-valid-status (status uint))
  (<= status STATUS-REVOKED)
)

(define-private (is-valid-milestone-type (mtype uint))
  (<= mtype MILESTONE-CUSTOM)
)

(define-private (is-valid-license-type (ltype uint))
  (<= ltype LICENSE-SUBLICENSABLE)
)

;; Validate status transition (enforces sequential progress; revocation always allowed)
(define-private (is-valid-transition (current uint) (next uint))
  (if (is-eq next STATUS-REVOKED)
    true
    (if (>= current STATUS-REVOKED)
      false
      (is-eq next (+ current u1))
    )
  )
)

(define-private (next-protocol-id)
  (let ((id (var-get protocol-nonce)))
    (var-set protocol-nonce (+ id u1))
    id
  )
)

(define-private (next-milestone-id)
  (let ((id (var-get milestone-nonce)))
    (var-set milestone-nonce (+ id u1))
    id
  )
)

(define-private (next-license-id)
  (let ((id (var-get license-nonce)))
    (var-set license-nonce (+ id u1))
    id
  )
)

(define-private (next-dispute-id)
  (let ((id (var-get dispute-nonce)))
    (var-set dispute-nonce (+ id u1))
    id
  )
)

;; ============================================================
;; Admin Functions
;; ============================================================

;; Add or deactivate a regulatory milestone verifier
(define-public (set-verifier (verifier principal) (active bool))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (map-set approved-verifiers { verifier: verifier } { active: active })
    (ok true)
  )
)

;; ============================================================
;; Protocol Registration
;; ============================================================

;; Register a new therapeutic protocol / procedure innovation
(define-public (register-protocol
    (title            (string-ascii 128))
    (description      (string-ascii 512))
    (protocol-type    (string-ascii 64))
    (therapeutic-area (string-ascii 64))
    (ip-hash          (string-ascii 64))
    (transferable     bool)
  )
  (let
    (
      (pid (next-protocol-id))
    )
    (asserts! (> (len title) u0)   ERR-INVALID-PARAMS)
    (asserts! (> (len ip-hash) u0) ERR-INVALID-PARAMS)
    (map-set protocols
      { protocol-id: pid }
      {
        owner:            tx-sender,
        title:            title,
        description:      description,
        protocol-type:    protocol-type,
        therapeutic-area: therapeutic-area,
        status:           STATUS-DRAFT,
        ip-hash:          ip-hash,
        filing-block:     stacks-block-height,
        last-updated:     stacks-block-height,
        transferable:     transferable,
        version:          u1
      }
    )
    (map-set protocol-milestone-count { protocol-id: pid } { count: u0 })
    (map-set protocol-license-count   { protocol-id: pid } { count: u0 })
    (ok pid)
  )
)

;; Update the IP document hash (e.g. after a protocol revision)
(define-public (update-ip-hash
    (protocol-id uint)
    (new-hash    (string-ascii 64))
  )
  (let
    (
      (protocol (unwrap! (map-get? protocols { protocol-id: protocol-id }) ERR-NOT-FOUND))
    )
    (asserts! (is-protocol-owner protocol-id) ERR-NOT-OWNER)
    (asserts! (> (len new-hash) u0)           ERR-INVALID-PARAMS)
    (map-set protocols
      { protocol-id: protocol-id }
      (merge protocol {
        ip-hash:      new-hash,
        last-updated: stacks-block-height,
        version:      (+ (get version protocol) u1)
      })
    )
    (ok true)
  )
)

;; Add a contributor with a revenue share expressed in basis points (0-10000)
(define-public (add-contributor
    (protocol-id uint)
    (contributor  principal)
    (share-bps    uint)
  )
  (begin
    (asserts! (protocol-exists protocol-id)   ERR-NOT-FOUND)
    (asserts! (is-protocol-owner protocol-id) ERR-NOT-OWNER)
    (asserts! (<= share-bps u10000)           ERR-INVALID-PARAMS)
    (map-set protocol-contributors
      { protocol-id: protocol-id, contributor: contributor }
      { share-bps: share-bps }
    )
    (ok true)
  )
)

;; Transfer ownership to a new principal (only when protocol is marked transferable)
(define-public (transfer-ownership
    (protocol-id uint)
    (new-owner   principal)
  )
  (let
    (
      (protocol (unwrap! (map-get? protocols { protocol-id: protocol-id }) ERR-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get owner protocol)) ERR-NOT-OWNER)
    (asserts! (get transferable protocol)            ERR-TRANSFER-NOT-ALLOWED)
    (map-set protocols
      { protocol-id: protocol-id }
      (merge protocol {
        owner:        new-owner,
        last-updated: stacks-block-height
      })
    )
    (ok true)
  )
)

;; ============================================================
;; Status Management
;; ============================================================

;; Advance protocol through the regulatory pipeline (one step at a time)
(define-public (advance-status
    (protocol-id uint)
    (new-status  uint)
  )
  (let
    (
      (protocol (unwrap! (map-get? protocols { protocol-id: protocol-id }) ERR-NOT-FOUND))
      (current  (get status protocol))
    )
    (asserts! (is-protocol-owner protocol-id)          ERR-NOT-OWNER)
    (asserts! (is-valid-status new-status)             ERR-INVALID-STATUS)
    (asserts! (is-valid-transition current new-status) ERR-INVALID-STATUS)
    (map-set protocols
      { protocol-id: protocol-id }
      (merge protocol {
        status:       new-status,
        last-updated: stacks-block-height
      })
    )
    (ok true)
  )
)

;; Revoke a protocol (available to owner or contract owner)
(define-public (revoke-protocol (protocol-id uint))
  (let
    (
      (protocol (unwrap! (map-get? protocols { protocol-id: protocol-id }) ERR-NOT-FOUND))
    )
    (asserts!
      (or (is-eq tx-sender (get owner protocol)) (is-contract-owner))
      ERR-NOT-AUTHORIZED
    )
    (map-set protocols
      { protocol-id: protocol-id }
      (merge protocol {
        status:       STATUS-REVOKED,
        last-updated: stacks-block-height
      })
    )
    (ok true)
  )
)

;; ============================================================
;; Milestone Tracking
;; ============================================================

;; Add a regulatory milestone to a protocol (max 32 per protocol)
(define-public (add-milestone
    (protocol-id    uint)
    (milestone-type uint)
    (label          (string-ascii 128))
    (notes          (string-ascii 512))
    (target-block   uint)
    (evidence-hash  (string-ascii 64))
  )
  (let
    (
      (mid    (next-milestone-id))
      (mcdata (unwrap! (map-get? protocol-milestone-count { protocol-id: protocol-id }) ERR-NOT-FOUND))
      (idx    (get count mcdata))
    )
    (asserts! (protocol-exists protocol-id)            ERR-NOT-FOUND)
    (asserts! (is-protocol-owner protocol-id)          ERR-NOT-OWNER)
    (asserts! (is-valid-milestone-type milestone-type) ERR-INVALID-PARAMS)
    (asserts! (> (len label) u0)                       ERR-INVALID-PARAMS)
    (asserts! (< idx u32)                              ERR-INVALID-PARAMS)
    (map-set milestones
      { milestone-id: mid }
      {
        protocol-id:    protocol-id,
        milestone-type: milestone-type,
        label:          label,
        notes:          notes,
        target-block:   target-block,
        achieved-block: none,
        evidence-hash:  evidence-hash,
        verified-by:    none,
        complete:       false
      }
    )
    (map-set protocol-milestone-index
      { protocol-id: protocol-id, idx: idx }
      { milestone-id: mid }
    )
    (map-set protocol-milestone-count
      { protocol-id: protocol-id }
      { count: (+ idx u1) }
    )
    (ok mid)
  )
)

;; Mark a milestone as achieved (verifier or protocol owner)
(define-public (complete-milestone
    (milestone-id  uint)
    (evidence-hash (string-ascii 64))
  )
  (let
    (
      (ms  (unwrap! (map-get? milestones { milestone-id: milestone-id }) ERR-MILESTONE-NOT-FOUND))
      (pid (get protocol-id ms))
    )
    (asserts! (not (get complete ms)) ERR-MILESTONE-COMPLETE)
    (asserts!
      (or (is-protocol-owner pid) (is-approved-verifier tx-sender))
      ERR-NOT-AUTHORIZED
    )
    (map-set milestones
      { milestone-id: milestone-id }
      (merge ms {
        achieved-block: (some stacks-block-height),
        evidence-hash:  evidence-hash,
        verified-by:    (some tx-sender),
        complete:       true
      })
    )
    (ok true)
  )
)

;; Update milestone notes and target before completion
(define-public (update-milestone-notes
    (milestone-id uint)
    (notes        (string-ascii 512))
    (target-block uint)
  )
  (let
    (
      (ms  (unwrap! (map-get? milestones { milestone-id: milestone-id }) ERR-MILESTONE-NOT-FOUND))
      (pid (get protocol-id ms))
    )
    (asserts! (is-protocol-owner pid)  ERR-NOT-OWNER)
    (asserts! (not (get complete ms))  ERR-MILESTONE-COMPLETE)
    (map-set milestones
      { milestone-id: milestone-id }
      (merge ms {
        notes:        notes,
        target-block: target-block
      })
    )
    (ok true)
  )
)

;; ============================================================
;; Licensing
;; ============================================================

;; Grant a license for a protocol to a licensee (max 64 licenses per protocol)
(define-public (grant-license
    (protocol-id  uint)
    (licensee     principal)
    (license-type uint)
    (territory    (string-ascii 64))
    (royalty-bps  uint)
    (duration     uint)    ;; duration in blocks; 0 = perpetual
  )
  (let
    (
      (protocol (unwrap! (map-get? protocols { protocol-id: protocol-id }) ERR-NOT-FOUND))
      (lid      (next-license-id))
      (lcdata   (unwrap! (map-get? protocol-license-count { protocol-id: protocol-id }) ERR-NOT-FOUND))
      (idx      (get count lcdata))
      (expiry   (if (is-eq duration u0) u0 (+ stacks-block-height duration)))
    )
    (asserts! (is-eq tx-sender (get owner protocol)) ERR-NOT-OWNER)
    (asserts! (is-valid-license-type license-type)   ERR-INVALID-PARAMS)
    (asserts! (<= royalty-bps u10000)                ERR-INVALID-PARAMS)
    (asserts! (< idx u64)                            ERR-INVALID-PARAMS)
    (map-set licenses
      { license-id: lid }
      {
        protocol-id:  protocol-id,
        licensor:     tx-sender,
        licensee:     licensee,
        license-type: license-type,
        territory:    territory,
        royalty-bps:  royalty-bps,
        start-block:  stacks-block-height,
        expiry-block: expiry,
        active:       true,
        sublicensed:  false
      }
    )
    (map-set protocol-license-index
      { protocol-id: protocol-id, idx: idx }
      { license-id: lid }
    )
    (map-set protocol-license-count
      { protocol-id: protocol-id }
      { count: (+ idx u1) }
    )
    (ok lid)
  )
)

;; Revoke an active license (licensor only)
(define-public (revoke-license (license-id uint))
  (let
    (
      (lic (unwrap! (map-get? licenses { license-id: license-id }) ERR-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get licensor lic)) ERR-NOT-AUTHORIZED)
    (asserts! (get active lic)                     ERR-INVALID-STATUS)
    (map-set licenses
      { license-id: license-id }
      (merge lic { active: false })
    )
    (ok true)
  )
)

;; Mark a sublicensable license as sublicensed (licensee action only)
(define-public (mark-sublicensed (license-id uint))
  (let
    (
      (lic (unwrap! (map-get? licenses { license-id: license-id }) ERR-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get licensee lic))                 ERR-NOT-LICENSEE)
    (asserts! (get active lic)                                     ERR-INVALID-STATUS)
    (asserts! (is-eq (get license-type lic) LICENSE-SUBLICENSABLE) ERR-NOT-AUTHORIZED)
    (map-set licenses
      { license-id: license-id }
      (merge lic { sublicensed: true })
    )
    (ok true)
  )
)

;; ============================================================
;; Disputes
;; ============================================================

;; File an IP dispute regarding a protocol
(define-public (file-dispute
    (protocol-id   uint)
    (respondent    principal)
    (reason        (string-ascii 512))
    (evidence-hash (string-ascii 64))
  )
  (let
    (
      (did (next-dispute-id))
    )
    (asserts! (protocol-exists protocol-id) ERR-NOT-FOUND)
    (asserts! (> (len reason) u0)           ERR-INVALID-PARAMS)
    (map-set disputes
      { dispute-id: did }
      {
        protocol-id:   protocol-id,
        claimant:      tx-sender,
        respondent:    respondent,
        reason:        reason,
        evidence-hash: evidence-hash,
        filed-block:   stacks-block-height,
        resolved:      false,
        outcome:       ""
      }
    )
    (ok did)
  )
)

;; Resolve a dispute -- contract owner acts as arbitrator
(define-public (resolve-dispute
    (dispute-id uint)
    (outcome    (string-ascii 128))
  )
  (let
    (
      (dispute (unwrap! (map-get? disputes { dispute-id: dispute-id }) ERR-NOT-FOUND))
    )
    (asserts! (is-contract-owner)          ERR-NOT-AUTHORIZED)
    (asserts! (not (get resolved dispute)) ERR-INVALID-STATUS)
    (map-set disputes
      { dispute-id: dispute-id }
      (merge dispute {
        resolved: true,
        outcome:  outcome
      })
    )
    (ok true)
  )
)

;; ============================================================
;; Read-Only Functions
;; ============================================================

;; Get full protocol details
(define-read-only (get-protocol (protocol-id uint))
  (map-get? protocols { protocol-id: protocol-id })
)

;; Get protocol regulatory status
(define-read-only (get-protocol-status (protocol-id uint))
  (match (map-get? protocols { protocol-id: protocol-id })
    p (ok (get status p))
    ERR-NOT-FOUND
  )
)

;; Get contributor share for a given contributor
(define-read-only (get-contributor-share (protocol-id uint) (contributor principal))
  (map-get? protocol-contributors { protocol-id: protocol-id, contributor: contributor })
)

;; Get milestone details by ID
(define-read-only (get-milestone (milestone-id uint))
  (map-get? milestones { milestone-id: milestone-id })
)

;; Get milestone ID stored at a given index for a protocol
(define-read-only (get-milestone-id-at (protocol-id uint) (idx uint))
  (map-get? protocol-milestone-index { protocol-id: protocol-id, idx: idx })
)

;; Get total number of milestones attached to a protocol
(define-read-only (get-milestone-count (protocol-id uint))
  (match (map-get? protocol-milestone-count { protocol-id: protocol-id })
    mc (ok (get count mc))
    ERR-NOT-FOUND
  )
)

;; Get license details by ID
(define-read-only (get-license (license-id uint))
  (map-get? licenses { license-id: license-id })
)

;; Get license ID stored at a given index for a protocol
(define-read-only (get-license-id-at (protocol-id uint) (idx uint))
  (map-get? protocol-license-index { protocol-id: protocol-id, idx: idx })
)

;; Get total number of licenses granted for a protocol
(define-read-only (get-license-count (protocol-id uint))
  (match (map-get? protocol-license-count { protocol-id: protocol-id })
    lc (ok (get count lc))
    ERR-NOT-FOUND
  )
)

;; Check whether a license is currently valid (active and not expired)
(define-read-only (is-license-active (license-id uint))
  (match (map-get? licenses { license-id: license-id })
    lic
      (ok
        (and
          (get active lic)
          (or
            (is-eq (get expiry-block lic) u0)
            (< stacks-block-height (get expiry-block lic))
          )
        )
      )
    ERR-NOT-FOUND
  )
)

;; Get dispute details by ID
(define-read-only (get-dispute (dispute-id uint))
  (map-get? disputes { dispute-id: dispute-id })
)

;; Check whether an address is a registered active verifier
(define-read-only (is-verifier (addr principal))
  (default-to false
    (match (map-get? approved-verifiers { verifier: addr })
      v (some (get active v))
      none
    )
  )
)

;; Get current ID counters for all entity types
(define-read-only (get-nonces)
  {
    protocols:  (var-get protocol-nonce),
    milestones: (var-get milestone-nonce),
    licenses:   (var-get license-nonce),
    disputes:   (var-get dispute-nonce)
  }
)
