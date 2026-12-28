Original: [Event_Ticketing_PRD_v1.2.docx](source/Event_Ticketing_PRD_v1.2.docx) · Version v1.2

PRODUCT SPECIFICATION  /  BASELINE v1.2

# Blockchain Event Ticketing Platform

Product Requirements Document (PRD)

Phase 1.1  •  25 December 2026  •  Personal engineering project

### Purpose and product direction

A hybrid primary event ticketing platform that combines conventional account and payment workflows with independently owned ERC-1155 ticket assets. The platform provides verifiable issuance, bounded inventory, transparent event verification and recoverable financial processing. It is a learning project for blockchain, Java backend engineering and distributed systems, not a commercial MVP or a production-ready payment service.

### Document status

Approved baseline updated after Phase 1.3. The Business Flow Specification (BFS v1.0) details agreed transitions and exceptions. It and this PRD supersede conflicting assumptions in the earlier Smart Contract Requirements draft; revise that draft during Phase 1.4.

### Contents

| Section | Page |
| --- | --- |
| 01  Scope and participants | 2 |
| 02  Accounts, wallets and authorization | 3 |
| 03  Event lifecycle and verification | 4 |
| 04  Categories, supply and sales batches | 5 |
| 05  Primary checkout and payment methods | 6 |
| 06  Fiat reservation and fulfillment | 7 |
| 07  Ownership, transactions and dashboards | 8 |
| 08  Cancellation and refund domain | 9 |
| 09  Notifications and status updates | 10 |
| 10  Non-functional requirements | 11 |
| 11  Technology and verification strategy | 12 |
| 12  Visual requirements and business flows | 13–19 |
| 13  Acceptance gates and open decisions | 20 |

PHASE 1.1  /  01

## Scope and participants

Product boundaries and responsibilities

### Scope baseline

| Domain | Boundary |
| --- | --- |
| Primary ticketing | Current: event discovery, creation, verification, inventory, checkout, issuance, transaction history, dashboards and notifications. |
| Cancellation and refunds | Agreed product domain; design financial and token compatibility now, implement separately from primary ticketing. |
| External transfers and resale | Observe transfers of official ticket assets; no transfer initiation, marketplace, listing, settlement, price tracking, commission or dispute service. |
| Physical admission | Out of scope: venue verification, QR, check-in, utilization, redemption and seat assignment. |
| Deployment and economics | General admission only; sandbox/testnet, no production launch or platform fees; no production payment or security assurance. |

### Participants

**ACT-01  Visitor / wallet holder.** Anyone may browse published events. A wallet holder can buy with USDC without a registered account and view that wallet’s ticket holdings and relevant blockchain activity.

**ACT-02  Registered user.** A verified account may purchase tickets or organize its own events; no separate buyer/organizer role or organization entity is required. Access is scoped to owned resources.

**ACT-03  Administrator.** A designated verified administrator reviews event verification and fundamental changes, may revoke verification, and has read-only operational/financial oversight. No arbitrary financial, ticket or event-management control.

**ACT-04  External participants.** A later holder may acquire a token independently. The platform makes no assumptions about their identity, sale price or agreement and does not guarantee external payment settlement.

### Product success

An independently verifiable primary ticket purchase, correct ownership and inventory, consistent fiat/chain records, and recoverable failure handling. No claim is made that a token guarantees venue admission, organizer honesty or full refund funding.

PHASE 1.1  /  02

## Accounts, wallets and authorization

Registered identity is separate from on-chain asset ownership.

**AUTH-01  Account access.** Email/password registration, email verification, secure login/logout and password recovery. No general account 2FA or OAuth in this release. Administrator identity is configured by fixed email and must be verified.

**AUTH-02  Resource permissions.** Users may only manage their own events, account data, fiat orders and linked wallets. Administrator writes are restricted to verification functions; financial records are read-only.

**WAL-01  Multiple wallets.** Link multiple wallets exclusively to one account each using account reauthentication (password or email OTP), signed proof of control and explicit consent. No private keys are shared.

**WAL-02  Temporary connection.** Temporary connections and switching active wallets require no reauthentication or account linkage. Unlinked crypto activity is wallet-based, not persistently assigned to the account. Public-chain activity is not guaranteed anonymous.

**WAL-03  Unlinking and history.** Unlink requires account reauthentication. Ownership and chain history persist; account fiat orders and bound pending recipients remain unchanged. Do not unlink an event-designated wallet until its replacement confirms.

**WAL-04  Designated event wallet.** Select a verified linked controlling wallet per event. It authorizes privileged event actions, permitted withdrawals and receives USDC revenue. The on-chain current wallet remains authoritative even if changed outside the platform.

**WAL-05  Sensitive replacement.** In the platform, require current-wallet authorization, password confirmation or email OTP and another verified link. Direct chain replacement requires the current wallet only. Confirm and reconcile external changes; restrict app management until new wallet is linked. No platform recovery.

**WAL-06  Hybrid authorization.** Organizer signs privileged actions, including immediate mint or future batch commitments/amendments. Worker may activate only authorized due batches and perform reservation, fulfillment, cancellation of holds and cleanup. Separate attestation authority. Customers sign crypto purchases and claims.

### Trust boundary

The platform cannot replace lost wallets or redirect revenue. Application reauthentication is not a blockchain co-signature; direct on-chain actions are possible. Account recovery cannot restore wallet control. Protect and audit bounded automation and attestation keys.

PHASE 1.1  /  03

## Event lifecycle and verification

Open event publication with optional, independently verifiable administrative review.

**EVT-01  Draft and publication.** Any verified user may publish directly. Set fundamentals, categories, capacity, methods, limits, designated wallet, start date/time, timezone and end date (defaults to start date); end time is optional. Organizer signs publication.

**EVT-02  Published state.** Drafts may be deleted. Published records cannot be deleted. Archive only ended/cancelled events, preserving history and holder access. Application organizer ID stays fixed; chain authority follows its controlling wallet.

**EVT-03  Editable promotion.** Organizer may edit non-fundamental promotional content such as descriptions, artwork, performers or sponsors without administrative review. Such content is not covered by the fundamental verification attestation.

**VER-01  Optional verification.** Organizer may submit an event for review with supporting evidence. Review covers event identity/name, organizer, venue and date/time fundamentals. Public status distinguishes verified, unverified and revoked verification. Verification is not assurance of admission, performance or refunds.

**VER-02  Fundamental changes.** Unverified fundamentals editable outside review. One pending request locks submitted fundamentals; promotions and sales remain available. Withdraw before resolution to edit and resubmit. Verified changes keep prior approved values and pending warning; reject preserves prior values.

**VER-03  Approval and revocation.** Publish newly approved fundamentals only after matching chain attestation and required organizer-signed date update confirm. Rejection preserves prior values. Revocation is public; reasons/evidence private. Permit reverification. Admin cannot suspend sales, cancel, seize or access funds.

**VER-04  Verification evidence.** Maintain historical reviewed versions and independently checkable attestations, with no personal evidence documents on-chain. Store detailed evidence off-chain; bind approved fundamentals to on-chain evidence (hash/attestation design to be finalized).

**EVT-04  Cancellation and completion.** New sales/payment windows end at event start; timely paid reservations may fulfill before start + 15 min unless cancelled. Derive ongoing/ended from schedule; organizer may end early after start. Ended cannot reopen; organizer may irreversibly cancel even after ending. Preserve transfers and records.

### Rescheduling constraints

Reschedule only before original start, with a future start compatible with committed batches and outstanding reservations. No automatic batch changes. Verified date updates need approval and organizer authorization; revalidate at execution. BFS details transitions.

PHASE 1.1  /  04

## Categories, supply and sales batches

Fixed admission capacity with flexible, bounded inventory allocation.

**INV-01  Capacity commitment.** Set event maximum and category maximum capacities during creation. Aggregate category capacity cannot exceed the event cap. Once published, capacity and category admission rights are immutable; no privileged bypass or additional category capacity.

**INV-02  Sales batch.** Drafts are editable and allocate nothing. Organizer signs immediate activation/mint, or schedules an unminted commitment that allocates capacity. Worker activates only exact authorized terms when due; each activated batch has its own ERC-1155 ID and immutable quantity/price.

**INV-03  Scheduling.** Same-category sale windows cannot overlap; different categories may overlap. Start/end fixed after activation (end defaults to event start at commitment). Signed future amendments or cancellation are allowed before mint; no auto-adjustment. Early closure/sellout may enable earlier next batch.

**INV-04  Availability.** New purchases/reservations require active, minted stock within batch and event windows. Close manually by signed action, by expiry, or upon full sellout; never reopen. Timely paid reservations may fulfill until start + 15 min unless event cancelled.

**INV-05  Unsold inventory.** Burn closed unsold, unreserved stock promptly. Reconcile held units; release/burn after confirmed reservation cancellation, independent of fiat reversal. Burn confirmation releases capacity. Cancel expired/unwanted unminted schedules to release commitments without mint/burn.

**INV-06  Capacity accounting.** Lifetime primary sold + minted unsold allocation (including holds) + scheduled unminted commitments ≤ fixed category/event caps. Activation converts commitment to minted allocation, not double counts. Refund burns never restore capacity; unsolicited returns to custody are rejected.

**INV-07  Purchase quantity.** Set maximum quantity per transaction at category level during event creation. It is editable after publication, including during active batches, with on-chain enforcement and change history. It applies independently to each category in a checkout. Existing reservations keep original terms; it is not a lifetime or anti-scalping limit.

**INV-08  Inventory visibility.** Expose scheduled, active, temporarily unavailable (all remaining reserved), sold-out and closed statuses. Separate committed unminted, sold, reserved, available minted and unallocated capacity. Do not present unconfirmed availability as final.

### Acceptance example

A category cap of 100: batch A mints 60, sells 40 and expires; 20 unsold units are burned. Batch B can allocate up to 60. Lifetime sales plus unsold allocation never exceeds 100, even if gross minted quantity reaches 120.

PHASE 1.1  /  05

## Primary checkout and payments

Two payment methods; one shared authoritative inventory.

**PAY-01  Payment configuration.** USDC is mandatory for every event. Fiat is optional, selectable by organizer per event at creation and available only after payment-provider settlement onboarding. Onboarding is organizer-level and reusable, not repeated for each event.

**PAY-02  Pricing and settlement.** Batch prices are expressed in USD; USDC purchases use the same numeric amount in USDC, without FX conversion or guarantee of peg. Fiat funds settle to the organizer through the gateway; USDC primary proceeds go to the event-designated wallet. No platform fee; gas and provider costs are separate.

**PAY-03  USDC checkout.** Allow pseudonymous wallet-only purchases without registration. Purchase transfers exact USDC payment and available ticket inventory atomically, with contract-enforced eligibility and quantity limits. A reverted purchase leaves payment and ticket allocation unchanged (gas may still be spent).

**PAY-04  Fiat checkout.** Require a verified registered account and selection of a linked recipient wallet before checkout. Bind the recipient to the order; do not permit silent recipient changes while fulfillment is pending. Use verified gateway payment status, never client-reported success.

**PAY-05  Cart.** Group cart by event, one event per checkout, multiple categories allowed. Show methods and explain fiat ineligibility. Reject stale batch/price/quantity changes; request customer reconfirmation, never substitute silently. Remove only purchased items.

**PAY-06  No cart reservations.** Adding or editing cart items never reserves inventory. Reserve inventory exclusively when initiating fiat checkout; revalidate availability, batch and price at checkout. USDC purchases and fiat reservations compete for the same on-chain inventory.

**PAY-07  Per-category limits.** Enforce each category’s per-transaction purchase limit across items in the order. An account may hold only one outstanding fiat reservation per event/category across all linked wallets. It cannot reserve additional units in that category until the original reservation resolves, even below the quantity limit.

**PAY-08  Consistent order identity.** Each purchase has a stable order/transaction identity and auditable lifecycle. A single event order containing multiple categories must not be presented as completed until all intended ticket units have been delivered.

### Provider dependency

Stripe Connect direct charges is the preferred sandbox integration. Verify USD card checkout, organizer settlement, verified webhooks, expiry, outcome reconciliation and original-method reversals before full integration. No live funds.

PHASE 1.1  /  06

## Fiat reservation and fulfillment

Correctness takes precedence over immediate availability and status updates.

**PAY-09  On-chain reservation.** Confirm shared on-chain reservation before creating Checkout. Start a separate configurable 2-minute initialization timeout before reservation submission; reconcile unknowns, not blind release. Use actual 30-minute Stripe expiry no later than event start.

**PAY-10  Expiry and late events.** Hold while gateway outcome or ability to pay remains uncertain. Allow explicit customer cancellation of unpaid sessions; expire at provider and reconcile race. Timely paid orders may fulfill after batch closure through start + 15 min, never after cancellation. Late/ineligible paid orders require confirmed chain cancellation then reversal.

**PAY-11  Successful fulfillment.** Verified eligible payment triggers atomic delivery to the bound recipient, even if unlinked. ACTIVE becomes FULFILLED or CANCELLED exclusively. Reconcile prior attempts, retries and chain state; do not substitute recipient or duplicate delivery.

**PAY-12  Failure and reversal.** Retry recoverable failures through fulfillment deadline; reconcile unknowns. Permanent impossibility or expired eligibility: confirm reservation cancellation, then reverse captured fiat to original method. Track reversal independently, including pending/failed states.

**PAY-13  Cancellation race.** Event cancellation disables all delivery/new sales. Close sessions, cancel unminted commitments, reconcile holds and burn eligible stock. Fulfillment that executed first retains holder entitlement; otherwise confirm cancellation before reversing captured fiat.

**PAY-14  Reservation release.** Once reservation cancellation confirms at the required threshold, release eligible active stock or burn eligible expired/cancelled stock. Do not wait for fiat reversal. Pending/failed reversal remains visible; never mark refunded early.

### Order lifecycle (logical states)

| State | Meaning |
| --- | --- |
| Reserving / awaiting payment | Reservation initializing/confirming; valid Checkout window open or cancellation requested. |
| Paid / fulfilling | Timely verified payment; delivery pending/confirming until permitted deadline. |
| Completed | Confirmed ticket delivery; no duplicate fulfillment. |
| Cancelled / expired | Confirmed cancellation prevents delivery; stock released/burned as eligible. |
| Reversal pending / reversed | Separate fiat reversal pending/failed or confirmed; stock not held for reversal. |

BFS defines business transitions and exception handling. Order, reservation and reversal remain distinct; uncertain or reorg-affected status is Reconciling, not automatic failure.

PHASE 1.1  /  07

## Ownership and transaction records

Observe official ticket activity without operating the external secondary market.

**TRX-01  Standard ownership.** Preserve ERC-1155 transfers and approvals without platform-imposed transfer cutoffs, including after completion or cancellation. No transfer initiation UI, resale marketplace or tracking of external sale prices/payment. Unused tickets after completion do not qualify for refund.

**TRX-02  Ownership projection.** Index standard transfer events involving official ticket tokens, including incoming and outgoing transfers, mint and burn. Maintain accurate balances and history; blockchain is authoritative. Do not infer whether transfers are gifts, resale or self-transfers.

**TRX-03  Unified history.** Combine fiat and blockchain activity in one chronological transaction interface. Include primary purchases, pending/expired/failed orders, reversals, external incoming/outgoing ticket transfers, and refund claims when implemented. Represent one purchase as one expandable record; do not duplicate its fulfillment transfer as an unrelated purchase.

**TRX-04  Ordering and filtering.** Use stable original timestamps, with fiat order creation and confirmed blockchain block timestamps as baseline; preserve lifecycle timestamps separately and deterministic tie-breakers. Provide newest/oldest sorting, date range, event, type, method, status and wallet filters, search and pagination.

**TRX-05  Failure records.** Record failed fiat payments/fulfillment and submitted, reverted blockchain purchases initiated through the platform using receipts and known transaction hashes. Exclude rejected pre-submission wallet confirmations and failed external transfers. Event logs alone cannot reveal all reverted transactions.

**TRX-06  Customer views.** Show current holdings separately from unified transaction history, including externally received tickets. Include expandable details, statuses, identifiers and explorer links when applicable. Registered users aggregate current linked-wallet activity and their fiat orders; anonymous users see the connected wallet’s blockchain history and balances.

**TRX-07  Organizer views.** Own-event sales, payment/fulfillment records, original recipient address, transaction hash, inventory, reservations and batch performance. No subsequent ownership history or external resale dashboard. Restrict personal buyer details and do not expose other linked wallets.

**TRX-08  Administrator views.** Read-only oversight of users, events, payment and transaction records; verification-related writes only. Do not expose credentials, secrets or unnecessary personal information. Refund views follow refund-domain delivery.

PHASE 1.1  /  08

## Cancellation and refund domain

Agreed financial policy; implement separately, account for it in the initial architecture.

**REF-01  Eligibility and amount.** Only organizer cancellation activates refunds. Current holder claims original batch unit price × eligible quantity in USDC, including fiat-origin tickets; gas/fees and resale price excluded. Select quantity for one batch per claim.

**REF-02  Transferable entitlement.** Entitlement follows the token. Transfers remain available. Ended/non-attendance alone creates no refund right, but organizer may cancel an ended event. Disclose USDC-only cancellation refunds before purchase.

**REF-03  Atomic claim.** Burn selected eligible tokens and pay USDC atomically, first-come by chain execution order. Insufficient reserve reverts entire claim. No partial payout per ticket, queue or pro-rata allocation. Refund burns never replenish primary capacity.

**REF-04  Separate reserve.** Voluntary event reserve separate from proceeds: allow deposits/withdrawals before cancellation. Cancel despite shortfall after app warning/acknowledgment. Deposits remain allowed; after cancellation lock reserve up to liability, only surplus withdrawable.

**REF-05  Liability accounting.** Outstanding potential liability equals eligible sold units not yet refunded multiplied by their immutable batch prices, summed across batches. Transfers and unsold inventory burns do not change liability; successful refunds reduce it. Reserve shortfall = max(0, liability minus reserve).

**REF-06  Authority.** Designated wallet authorizes permitted withdrawals; funding and claims use wallet transactions. Neither platform administrator nor backend may override locked-reserve rules, confiscate tokens or arbitrarily withdraw event funds.

**REF-07  Visibility.** Organizer refund dashboard shows liability, reserve, shortfall, completed claims, deposits, withdrawals and locked/withdrawable funds. Customer sees individual entitlement and refund availability; administrative financial oversight is read-only.

**REF-08  Delivery sequencing.** Design batch prices, sold quantity, cancellation, entitlement and reserve compatibility from the start. Implement refund claims, reserve views/management and related notifications in the separate development domain, not necessarily a separate contract. Do not imply operational refunds before delivery.

### Critical limitation

Voluntary reserves may be underfunded; the protocol does not guarantee payment. External Stripe refunds/disputes after delivery are organizer financial discrepancies, not grounds to confiscate a token or change entitlement. Fiat reversal covers undelivered orders only.

PHASE 1.1  /  09

## Notifications and status updates

Email and contextual feedback, without a notification-management product.

**NOT-01  Channels.** Use email and frontend toasts/contextual status feedback. No persistent notification center, read/unread entity, notification preferences, SMS or push notifications.

**NOT-02  Account and security.** Send registration verification, password reset, sensitive-operation OTP when selected, and designated-wallet change email. Reauthenticate link/unlink or designated-wallet replacement in app; switching temporary wallet is free. Never log secrets.

**NOT-03  Purchase notifications.** Notify registered fiat customers of successful purchase, expiry and completed reversal; notify linked-wallet users of successful USDC purchases. Payment-confirmed/fulfillment-pending email is optional and deferred; show the state in the UI.

**NOT-04  Event changes and cancellation.** Send emails on approved fundamental event changes and cancellation to registered users whose currently linked wallets hold affected tickets, based on sufficiently current confirmed ownership. Original purchasers who no longer hold tickets are not the default recipients. Anonymous or unlinked holders cannot be reached by email.

**NOT-05  Organizer notifications.** Send verification approval/rejection/revocation, fundamental change approval/rejection and designated-wallet change emails. Do not send an email for each ordinary sale. Optional batch sold-out/ended and reserve-warning notifications are deferred.

**NOT-06  Administrator notifications.** Notify administrator when new verification or fundamental change requests require review. No routine sales, registration or refund emails.

**NOT-07  Refund notifications.** Notify successful refund claims for linked-wallet users during refund-domain delivery. No emails for external ticket transfers or unrelated promotional updates.

**NOT-08  Automatic progress.** Use conditional polling for ongoing asynchronous operations (payment, fulfillment, reservation and on-chain event operations). Stop when terminal or no longer viewed; adapt/back off, avoid overlapping polls and reduce inactive-tab polling. Offer manual refresh fallback; ordinary dashboards/history use on-demand fetching.

**NOT-09  Resource boundary.** Poll persisted backend status, not the gateway or blockchain per client request. Background work continues after browser closure. Use the adaptive interval strategy in the SAD; no SSE/WebSockets initially.

### Delivery reliability

Email jobs should be asynchronous and retryable; deduplicate notification triggers. Email failure must not undo a valid purchase or event update. Ownership-based notifications depend on the freshness of the index.

PHASE 1.1  /  10

## Non-functional requirements

Reliability, security and performance are first-class engineering requirements.

**NFR-01  Architecture and scaling.** Modular monolith with independently scalable workers and support for multiple backend instances. Docker Compose for local development. Avoid unnecessary instance-local state; Kubernetes and full microservices are not initial requirements.

**NFR-02  Correctness and authority.** Chain authoritative for assets, commitments, controlling wallet and reserves; gateway for fiat; PostgreSQL for identity/metadata. Reconcile external chain changes and reorgs; publish verified data only after matching confirmed evidence. Financial/inventory correctness precedes UI consistency.

**NFR-03  Durability and recovery.** Use idempotent financial operations, durable job handling, duplicate message/webhook protection, retry/backoff and reconciliation across restarts, RPC outages, database outages, worker failures and chain reorganizations. Never report unconfirmed success or irreversible failure prematurely.

**NFR-04  Security.** Secure password hashing, sessions/tokens, resource-level authorization, signed wallet proof, rate limits, verified webhook signatures, least-privilege contract and signer access, secrets management and security audit logs. No unauthorized capacity changes, arbitrary confiscation or financial overrides.

**NFR-05  Performance-aware delivery.** Design indexes alongside queries; paginate large data sets; avoid N+1 and unbounded operations; pool connections; batch RPC calls where appropriate; use asynchronous processing and evidence-led caching. Benchmark incrementally, test regressions and avoid premature optimization.

**NFR-06  Observability.** Structured logs, request/correlation IDs, job and blockchain transaction tracing, health checks, Prometheus metrics and Grafana dashboards. Monitoring is developer infrastructure, not a customer/admin product module. Keep endpoints private and exclude sensitive/high-cardinality identifiers from metrics.

**NFR-07  Testing.** Automated contract unit/fuzz/stateful invariant tests; backend unit/integration/API/message broker/chain tests; frontend component and end-to-end tests; load testing and failure simulation. External security audit and production penetration testing are outside initial scope.

**NFR-08  Performance targets.** Use initial engineering targets in SAD section 12 with reproducible workloads and documented hardware. Measure latency, throughput, indexing lag, recovery and resources; targets are not measured or production service commitments.

### Operational scope

Investigate failures with logs, broker tools and Grafana rather than building a custom developer dashboard. Distributed tracing infrastructure and centralized log aggregation are optional later additions.

PHASE 1.1  /  11

## Technology and verification

Agreed implementation direction, not a frozen detailed architecture.

| Layer | Technology / role |
| --- | --- |
| Smart contracts | Solidity, OpenZeppelin ERC-1155, Foundry; local Anvil and testnet. |
| Backend | Java, Spring Boot; Web3j for chain integration. |
| Persistence | PostgreSQL for accounts, orders, metadata, projections and reconciliation. |
| Asynchronous jobs | RabbitMQ: scheduled activation, durable reservation, fulfillment, reconciliation and email work. |
| Event streaming | Apache Kafka: confirmed chain events, projections and replay. |
| Frontend | React and TypeScript; REST and conditional polling. |
| Infrastructure | Docker / Docker Compose; optional monitoring profile proposed. |
| Observability | Spring Boot Actuator, Micrometer, Prometheus and Grafana. |

### Verification coverage

**TEST-01  Smart contract invariants.** Capacity including unminted commitments, activation authorization, atomic purchase, exclusive fulfillment/cancellation, grace and closure, immutable minted terms, transfer conservation, refund payout/locks once implemented.

**TEST-02  Integration and recovery.** Stock contention, duplicate/out-of-order messages, stale quotes, late payment, user cancellation, RPC/reorg and restarts. Test grace, scheduled activation, reservation cancellation races and release independent of reversal.

**TEST-03  User flows.** Reauthenticated link/unlink, temporary wallets, external wallet replacement, lost-wallet denial, anonymous and multi-category checkout, review/attestation transitions, unified history and polling.

**TEST-04  Performance and observability.** Exercise realistic checkout, history and indexing loads; inspect API latency/error rates, JVM/DB resources, queue depth, consumer lag, RPC and fulfillment duration. Record evidence against agreed benchmarks.

### Development approach

Complete product and system design first, then develop smart contracts manually with AI as tutor/reviewer, followed by backend, frontend and integration. Use automation for familiar boilerplate. Maintain clear requirements and verification evidence throughout.

PHASE 1.1  /  12

## Visual requirements and business flows

These diagrams summarize approved PRD v1.2; the BFS supplies detailed transitions and exceptions.

### Actor and trust boundaries

![Figure 12.1](assets/prd-01.png)

Figure 12.1. Actor and trust boundaries. Requirements: ACT-01–04; AUTH-01–02; WAL-01–06; TRX-01, 07–08.

Platform-sensitive association changes require reauthentication. Direct on-chain replacement requires current-wallet control only; reconcile changes before app management. No platform recovery.

PHASE 1.1  /  12  /  CONTINUED

## Event lifecycle and verification

Publication is independent of optional verification.

![Figure 12.2](assets/prd-02.png)

Figure 12.2. Event lifecycle and verification. Requirements: EVT-01–04; VER-01–04.

One pending review; verified changes retain old catalog until matching evidence and required date update confirm. End status is informational; cancellations are irreversible.

PHASE 1.1  /  12  /  CONTINUED

## Batch inventory and capacity

Illustrative inventory accounting, not a finalized contract storage model.

![Figure 12.3](assets/prd-03.png)

Figure 12.3. Batch inventory and capacity. Requirements: INV-01–08.

Scheduled unminted commitments allocate capacity. Activation mints only authorized terms. Closure blocks new sales; reconcile holds, then confirm burns before recovering capacity.

PHASE 1.1  /  12  /  CONTINUED

## Primary checkout

One event per independent checkout; shared on-chain inventory.

![Figure 12.4](assets/prd-04.png)

Figure 12.4. Primary checkout. Requirements: PAY-01–08; INV-04, 07; NOT-08–09.

Fiat requires a verified account and linked recipient. Actual 30-minute Checkout expiry must fit before event start; reservation must first confirm. Reject stale quotes, never substitute silently.

PHASE 1.1  /  12  /  CONTINUED

## Fiat reservation and recovery

Business flow; 2-minute initialization timeout, 30-minute payment window and 15-minute delivery grace.

![Figure 12.5](assets/prd-05.png)

Figure 12.5. Fiat reservation and recovery. Requirements: PAY-09–14; NFR-02–03.

Timely paid orders may fulfill until 15 minutes after event start unless cancelled. Confirm exclusive reservation cancellation before release and fiat reversal; reconcile independently. Delivered tokens retain cancellation entitlement.

PHASE 1.1  /  12  /  CONTINUED

## Transaction visibility and notifications

The platform indexes ticket activity without managing the external secondary market.

![Figure 12.6](assets/prd-06.png)

Figure 12.6. Transaction visibility and notifications. Requirements: TRX-01–08; NOT-01–09.

Show a purchase once, with fulfillment details; external transfers may appear separately. Fiat order creation and confirmed block timestamps determine stable chronological ordering. No account email for unlinked/anonymous holders.

PHASE 1.1  /  12  /  CONTINUED

## Cancellation refunds and reserves

Agreed separate refund development domain.

![Figure 12.7](assets/prd-07.png)

Figure 12.7. Cancellation refunds and reserves. Requirements: REF-01–08; EVT-04; PAY-12–13.

Claims use USDC for all payment methods; one batch and selected quantity per claim, first-come execution. Warn of shortfall. Transfers remain available; fiat reversal is only for undelivered purchases.

PHASE 1.1  /  13

## Acceptance gates and open decisions

Product and business-flow decisions agreed; technical design and implementation unverified.

### Delivery acceptance gates

| Gate | Evidence required |
| --- | --- |
| Primary inventory and purchase | Capacity incl. commitments, authorized activation, atomic checkout, exclusive hold settlement, release independent of reversal. |
| Identity and verification | Sensitive account actions, external wallet reconciliation, verified versions, no unilateral platform replacement. |
| Transaction and notification | Correct chronology, ownership projection, failure records, privacy boundaries, current-holder email rules and polling validated. |
| Reliability and performance | Reproducible recovery, reorg and load tests; metrics dashboards and documented limits. |
| Refund domain (later) | Atomic claim, original batch entitlement, transferability, liability accounting and reserve locks verified separately. |

### Detailed decisions deferred to Phase 1.4 and implementation

**OPEN-01  Payment feasibility.** Validate Stripe Connect sandbox, payment deadline evidence, expiry/cancel races and reversals. Retry and reconciliation configuration needs validation.

**OPEN-02  Lifecycle and contract design.** Finalize contract boundaries, scheduled activation and capacity, cutoff/grace enforcement, reschedule/attestation synchronization, metadata and refund interfaces.

**OPEN-03  Security and reconciliation.** Define key custody, contract permissions, current-wallet replacement and external change reconciliation, idempotency, finality thresholds, reorg and role protections.

**OPEN-04  Infrastructure and benchmarks.** Finalize schema, indexes, event/API payloads, environment settings, retry/retention and benchmark methodology. Results remain unmeasured.

### Roadmap

1.2 System Architecture and 1.3 Business Flows (agreed) → 1.4 Smart Contract Requirements → 2 Contract Development → 3 Backend → 4 Frontend → 5 Integration and Verification. Refund implementation remains separate.

BFS v1.0 is the detailed business-flow reference. Remaining technical gates are in its final section; decisions are not yet implemented or tested.
