Original: [Event_Ticketing_Smart_Contract_Technical_Specification_v1.0.docx](source/Event_Ticketing_Smart_Contract_Technical_Specification_v1.0.docx) · Version v1.0

CONTRACT-FIRST DEVELOPMENT  /  BASELINE v1.0

# Blockchain Event Ticketing Platform

Smart Contract Technical Specification (SCTS)

Phase 1.4  •  28 December 2026  •  Personal engineering project

### Purpose and status

Implement a shared ERC-1155 ticket ledger, bounded issuance, USDC and fiat-backed primary purchases, scheduled inventory, version-bound verification and cancellation refunds. The design interview is approved; Solidity implementation and test evidence are not yet complete. Use this document as the manual development reference and progress tracker.

This specification supersedes the December 6 Smart Contract Requirements draft. Read PRD v1.2, SAD v1.2 and Business Flow Specification (BFS) v1.0 for product and system context; the precedence register on page 14 identifies decisions refined or changed in Phase 1.4.

### Quick navigation

| Section | Page |
| --- | --- |
| 01  Contract architecture and authority | 2 |
| 02  On-chain state and identifier mapping | 3 |
| 03  Event lifecycle and organizer authority | 4 |
| 04  Verification and signed approvals | 5 |
| 05  Capacity, scheduling and protocol limits | 6 |
| 06  Batch transitions and inventory custody | 7 |
| 07  Primary USDC purchases | 8 |
| 08  Fiat reservation and settlement | 9 |
| 09  Event cancellation and refund vault | 10 |
| 10  Contract interface and backend integration | 11 |
| 11  Security, invariants and verification | 12 |
| 12  Manual development checklist and deployment gates | 13 |
| 13  Decision precedence, open items and references | 14 |

Scope excludes marketplace/listings, external resale settlement, venue admission, QR/check-in, seat allocation, cross-chain, platform fees and live payment funds.

PHASE 1.4  /  01

## Contract architecture and authority

PRD ACT, WAL, INV, PAY and REF; SAD 06; BFS BF-08–19

### SC-01  Contract boundaries

| Component | Responsibility |
| --- | --- |
| EventTicket.sol | One non-upgradeable shared ERC-1155: event/category registry, schedule commitments, inventory custody, price/limit validation, primary purchases, fiat reservation state, verification and refund entitlement/claim orchestration. |
| RefundVault.sol | One separate non-upgradeable vault: event-specific USDC reserve accounting, deposits, eligible withdrawals and disbursement only on the ticket contract’s authorized instruction. |
| USDC | One immutable designated settlement token per deployment; six-decimal compatible mock locally, designated testnet USDC on Arbitrum Sepolia. Not a custom stablecoin. |
| Java backend | Accounts/wallet links, metadata, fiat eligibility and Stripe, durable jobs, indexer, Kafka projections and reconciliation. Does not arbitrate ticket ownership or invent inventory. |

### SC-02  Authority matrix

| Actor / role | Allowed actions |
| --- | --- |
| Controller (per event) | Create event; change own compatible fundamentals, caps allocation and category limit; sign schedule/activation/amend/early close; cancel; replace controller; reserve deposits/withdrawals. |
| PAYMENT_ROLE | Create valid fiat holds, attest timely paid fulfillment, cancel unresolved holds after provider reconciliation. Cannot mint arbitrary units, modify terms or cancel events. |
| VERIFIER_ROLE | Attest current fundamentals, approve exact proposed revision via EIP-712, revoke verification/invalidate approvals. Cannot modify organizer-controlled terms itself. |
| DEFAULT_ADMIN_ROLE | Grant/revoke operational roles; secure separate administrative wallet. Can grant itself operational permissions, so keep it out of routine worker runtime. No arbitrary mint, seizure, refund payout or global suspension. |
| Any address | Create an event, activate an exact due commitment, expire/cancel eligible unminted commitment, close/burn eligible unreserved inventory, buy USDC; ERC-1155 holder/operator transfers. Current holder alone claims refund. |

Signer keys: independent payment and verification identities; ordinary funded automation wallet needs no inventory role. Admin role is distinct from fixed-email platform administrator account. Worker configuration and nonce coordination are separated per signer. No proxy, emergency global pause, platform recovery or privileged cap bypass.

PHASE 1.4  /  02

## On-chain state and identifier mapping

Conceptual storage, not a prescribed Solidity implementation or frozen ABI

### SC-03  State model

| Entity | Required state / conceptual units |
| --- | --- |
| Event | Sequential ID; current controlling wallet; immutable event cap; allocated category caps; original and current start (UTC epoch seconds); fiat-enabled flag fixed at creation; cancelled flag; current fundamental hash/revision; attested revision/hash/status; verification approval nonce; aggregate allocation counters, liability (USDC units), reservation deadline high-water mark. |
| Category | Sequential globally unique ID, event ID, positive cap, mutable max purchase quantity; sold/unsold/committed counters; current active or next scheduled reference and bounded outstanding ordered schedules. Creation-time set retained unless separately approved. |
| Batch / token ID | Sequential globally unique ID; category/event ID; scheduled or activated quantity; immutable activated price in cents, start/end; mint/closure/expiry status, sold/unsold/reserved; zero tokens before activation. Retain historical terms; cancelled scheduled IDs never reused. |
| Reservation | Opaque unique bytes32 ID; event ID; bound nonzero recipient; bounded unique batch IDs and quantities; snapshot price/total; created time, upper-bound payment deadline; ACTIVE/FULFILLED/CANCELLED; never delete terminal identity. |
| Refund vault | Event ID → accounted USDC reserve; aggregate accounted balance; immutable linked ticket contract and settlement token. Event outstanding liability owned by ticket contract, not the gateway. |
| ERC-1155 ledger | Balances, approvals, supply and metadata URI policy for recognized batch IDs. No arbitrary public mint or holder burn; only inventory cleanup and authorized refund burn. |

### SC-04  Off-chain identity and storage

**Identity.**  PostgreSQL uses its own stable UUIDs (drafts have null chain IDs). Store separate unique mapping (chain ID, contract address, on-chain ID). Resolve publication from confirmed creation logs and known submitted transaction, never assume synchronized sequence counters.

**Data separation.**  Event name, venue, timezone, end date/time, promotions, account identity and private documents live off-chain. Store only public fundamentals digest, revision and transaction-critical fields on-chain. Do not publish emails, provider identifiers or private evidence.

**Enumeration.**  Mappings and logs support backend discovery. Operational bounded per-event/category structures may exist for correctness; no global historical arrays or unbounded traversal.

PHASE 1.4  /  03

## Event lifecycle and organizer authority

PRD EVT-01–04, WAL-01–06; BFS BF-01–04, BF-20–22

### SC-05  Event creation and lifecycle

| Operation / proposed name | Required behavior and authorization |
| --- | --- |
| createEvent | Permissionless. Caller becomes controller. Require positive event capacity, future start, valid category configuration under cap, initial digest and fixed fiat option. Allocate sequential IDs and emit creation. App requires verified account to publish or manage catalog. |
| updateFundamentals | Current controller only. Update exact digest/revision; if start changes, apply reschedule conditions. Without matching approval, invalidate old verification; do not claim verified revised data. Promotions are off-chain edits. |
| reschedule guard | Require now before both original start and current start, new start in future, no cancellation, new start compatible with open/committed windows and reservation deadline high-water. Never silently move batch windows or checkout expiry. |
| replaceController | Current controller signs nonzero new wallet. No platform co-signature or recovery. Log old/new wallet; confirmed authority and future USDC revenue follow new wallet. Does not reassign off-chain organizer identity. |
| cancelEvent | Current controller only, irreversible even after displayed Ended. No minimum refund reserve requirement. Stop new sales, reservations and all fulfillment immediately. See SC-16. |
| getEvent | Return controller, capacity, start, cancellation, fundamental/attestation state, counters and liability; no PII or app end state. |

### Time and visibility

**Primary sales.**  Require block time < current confirmed event start S and applicable batch window. Valid paid holds may fulfill strictly before S + 900 seconds unless cancelled. Event end is off-chain/informational; a very short ended event does not shorten this grace.

**App lifecycle.**  Draft is editable/deletable before confirmed publication; Upcoming/Ongoing/Ended derived from date/time with organizer manual early end after start. No reopening after Ended. Archive affects discovery only, never rights/history.

**Direct events and wallet links.**  Indexer discovers direct creations; a verified app account may import after proving control of current linked wallet and supplying matching catalog metadata. Do not auto-list incomplete events. App link/unlink and designated-wallet changes require reauthentication; direct chain replacement does not.

PHASE 1.4  /  04

## Verification and signed approvals

PRD VER-01–04; BFS BF-05–07, BF-T03; approval does not grant organizer authority

### SC-06  Revision-bound attestation

Store a current fundamentals digest and revision. Verification is a match between the confirmed current revision/hash/start and the recorded attestation, not a standalone boolean. The app computes a deterministic hash of the canonical public fundamentals (identity, organizer, venue and date/time); private documents remain in PostgreSQL. Normalize and document serialization before freezing the ABI.

| Operation | Rule |
| --- | --- |
| attestCurrent(event, revision, digest, start, nonce) | VERIFIER_ROLE records approval only if current revision/hash/start and nonce match; consume nonce. Stale request reverts. Initial verification or reverification of unchanged fundamentals. |
| updateWithApproval(proposal, signature) | Controller submits the exact proposed change and signed verifier approval in one transaction. Validate all organizer and reschedule rules, verify signer and proposal, consume nonce, update revision/hash/start and attestation atomically. |
| updateWithoutApproval | Controller may perform a valid change directly; increment revision/nonce and invalidate existing attestation. Synchronize app; never keep misleading Verified label. |
| revokeVerification | VERIFIER_ROLE revokes current proof and invalidates outstanding approvals for event; retain history in logs. No cancel, sale suspension or confiscation. |

### EIP-712 approval payload (proposed)

| Binding | Content / rationale |
| --- | --- |
| Domain | Contract name/version, chain ID, verifying contract address; prevents reuse in another domain. |
| Typed fields | Event ID, current controller, expected revision, new fundamentals hash, proposed start, event approval nonce, expiry timestamp. Distinct type for update authorization. |
| Execution checks | Recover current authorized verifier; match caller/controller, event and expected revision/nonce, exact hash/start; deadline not elapsed. Consume nonce on successful application; invalidate on direct change, controller replacement or revocation. Never re-authorize a compromised signer address. |

EIP-712 is structured message signing, not replay protection by itself. App retains old catalog with pending warning until matching confirmed update; rejected/withdrawn requests and private evidence retained off-chain. If direct on-chain change or reorg invalidates match, show reconciliation/unverified rather than a false approved version.

Reference: [EIP-712 specification](https://eips.ethereum.org/EIPS/eip-712); [OpenZeppelin cryptography API](https://docs.openzeppelin.com/contracts/5.x/api/utils#cryptography)

PHASE 1.4  /  05

## Capacity, scheduling and protocol limits

PRD INV-01–08; BFS BF-08–10; Phase 1.4 refines category cap immutability

### SC-07  Counter model

| Quantity | Definition |
| --- | --- |
| Sold | Lifetime delivered primary units. Never decreases, including refunded burns or subsequent transfers. |
| Unsold | Minted contract inventory, including all holds. Available = unsold − reserved only when sale eligible. |
| Committed | Capacity allocated by scheduled unminted batches; decreases on activation or cancellation/expiry. |
| Allocated | Sold + unsold + committed. At category level ≤ its current cap; event aggregate ≤ its immutable cap. Aggregate category caps ≤ event cap. |

**Reallocate category caps.**  Organizer may atomically adjust category cap allocation, including active event inventory, provided no cap falls below its allocated quantity and sum of caps ≤ immutable event cap. Do not alter existing batch terms. Set and change per-category purchase maximum independently; cannot invalidate existing holds.

**Reschedule guard.**  Maintain max committed reservation payment upper bound per event (monotonic high-water). Reject new start earlier than this bound, even if former holds have already resolved; restriction is accepted and conservative. Validate current/scheduled sale windows separately.

### SC-08  Bounded scheduling and app validation

| Constraint | Contract and backend behavior |
| --- | --- |
| Ordered category schedule | Allow multiple future commitments, non-overlapping windows. Use bounded ordered active/future references (candidate: ordered array or linked structure with neighbor checks). Historical batch mapping retained; no global scans. Amend/cancel revalidate chronology. |
| Protocol limits | Bound categories per event, outstanding scheduled batches per category, distinct items per checkout. Exact immutable values selected after worst-case Foundry gas/bytecode benchmarks. Backend reads/checks equivalent limits before submission; may enforce stricter app limits, never relax chain rules. |
| Category windows | At most one eligible active sale window per category. Different categories may overlap. Prior closed batch can still have held inventory while next batch opens. End optional at commitment, default to current event start; fixed thereafter. Early close/sellout enables compatible explicit amendment/new schedule, never auto-advance. |

Example: a category cap of 100; batch mints 60, sells 40, burns 20 unsold on close. Up to 60 may be allocated again. Gross historical mint can exceed cap, but lifetime sold + unsold + committed cannot.

PHASE 1.4  /  06

## Batch transitions and inventory custody

PRD INV-02–06; BF-08–10; EC-01–07; BF-T01

### SC-09  Batch action matrix

| Action / proposed name | Caller; validation and accounting |
| --- | --- |
| scheduleBatch | Organizer. Exact positive quantity/price, valid future start/end ≤ event start; capacity and chronology checks. Allocate commitment and token ID, no mint. |
| amendScheduledBatch | Organizer, while scheduled, unminted and unexpired. Revalidate new future window, exact quantity/price/capacity and neighbor windows. Activation/amendment race resolved by chain order; emit revised terms. |
| activateBatch | Anyone for due committed batch, timestamp ≥ start and < end/event start, no cancellation, no conflicting eligible active window, not activated. Move committed → unsold, mint exact quantity to contract custody atomically. |
| activateImmediateBatch | Organizer explicitly signs exact current batch terms. Same capacity/overlap/deadline checks; create ID and mint directly to custody. Cannot jump ahead of overlapping commitments. |
| closeBatch | Owner may close active batch early; automatic ineligibility at end/event start or sellout. No reopening. Existing eligible paid holds preserved. Anyone can finalize deterministic closure. |
| cancelScheduled / expireScheduled | Organizer may cancel unminted commitment; anyone may expire if deadline passed or event cancelled. Release committed capacity once; no tokens burned. |
| burnUnsold | Anyone when batch closed/expired or event cancelled. Burn only unsold minus held units, update counters, release capacity once. Must never burn delivered tickets or reserved units. |

### SC-10  Custody and token semantics

**Custody.**  Ticket contract owns unsold ERC-1155 units. Safely accept its own authorized activation mint, reject unsolicited public transfers into inventory. Reconcile ledger balance against unsold accounting; internal delivery and burn cannot be invoked as unrestricted mint/burn.

**Sale status.**  Scheduled is unminted; Active requires mint plus eligible time. All remaining units reserved = temporarily unavailable, not sold out. Sold out requires full delivery, not just zero available. Closed/expired never accept new purchase/reservation even during worker outage.

**Holder rights.**  Standard holder/operator ERC-1155 transfers remain possible after event end/cancellation; no platform sale-listing, price or dispute logic. No unrestricted public burn because it would invalidate refund liability. Refund burns never restore primary capacity.

PHASE 1.4  /  07

## Primary USDC purchases

PRD PAY-01–08; BFS BF-11–12; EC-01, EC-06, EC-12, EC-24

### SC-11  Purchase execution

A wallet-only or logged-in customer signs one purchase transaction against the shared ticket contract. One event, one or more distinct eligible batch items; tokens are delivered to the paying wallet (msg.sender). No account check, cart hold, optional destination or platform fee in the protocol.

| Step | Rule / expected result |
| --- | --- |
| 1. Validate quote | Existing event and batch IDs; one event; unique nonzero items; aggregate per-category quantity ≤ current max; bounded cart; current batch active/eligible; unreserved inventory sufficient; exact quoted total and immutable batch terms; revert stale selection. |
| 2. Account | Reduce unsold inventory and increase lifetime sold; reduce availability; update liability using original immutable batch unit price. Final state becomes sold out if all activated stock delivered. |
| 3. Settle | SafeERC20 transferFrom exact cost from purchaser to current confirmed controlling organizer wallet; transfer ERC-1155 stock to same purchaser. Transaction atomic on any failure. Use reentrancy protection and checks-effects-interactions. |
| 4. Record | Emit business purchase event with event, buyer, exact items, total and method plus standard ERC-1155 Transfer logs. The indexer uses canonical logs and transaction identity. |

### SC-12  Money and quantity units

| Displayed USD/USDC | Price cents | USDC base units |
| --- | --- | --- |
| $20.00 | 2,000 | 20,000,000 |
| $25.50 | 2,550 | 25,500,000 |
| $99.99 | 9,999 | 99,990,000 |

**Pricing.**  Use two-decimal USD cents as canonical price; USDC base units = cents × 10,000 at six decimals. Refund nominal original price, no FX or peg assurance, no floating point, no gas/provider fee compensation. Validate arithmetic and supported exact-transfer token.

**Shared delivery.**  Crypto and fiat fulfillment share delivery/accounting logic but only crypto uses on-chain primary payment. Fiat proceeds settle through organizer Stripe connected account. Every successful delivery adds the same nominal USDC liability.

Price must be positive in the initial implementation (free-ticket support not approved); exact amount, integer quantities and limits revalidated on-chain. Failed execution leaves ticket/payment state unchanged, although gas can be spent.

PHASE 1.4  /  08

## Fiat reservation and settlement

PRD PAY-04–14; BFS BF-13–15; EC-08–12, EC-15, EC-19–22

### SC-13  Reserve and settle one atomic basket

| Operation / caller | Required contract behavior |
| --- | --- |
| reserve(orderId, recipient, items, quote, paymentDeadline) / PAYMENT_ROLE | Validate fiat-enabled event, no cancellation, before start, active eligible unreserved batches, exact price/quantity and per-category max. Unique opaque ID; bind all items and recipient; freeze price/terms. Increase held counters atomically; update deadline high-water. Never mint more stock. |
| fulfill(orderId, paidAt) / PAYMENT_ROLE | Require ACTIVE, verified worker attestation of eligible timely payment, bound terms, paidAt inside committed payment window and before event start, execution < current S + 900 and not cancelled. Deliver all simultaneously, decrement holds and unsold; increase sold/liability. Store FULFILLED once. |
| cancelReservation(orderId) / PAYMENT_ROLE | Require ACTIVE; caller has reconciled terminal provider outcome or delivery impossibility. Mark CANCELLED permanently, reduce held counters; release into eligible active batch, otherwise burn newly released closed/expired/cancelled units. No wait for fiat reversal. |
| getReservation | Read exact status and immutable bound fields; terminal ID never reusable or reset. No customer account/provider PII on-chain. |

### SC-14  Time, provider evidence and reconciliation

| Boundary | Rule |
| --- | --- |
| Initialization (2m default) | Backend timeout begins before on-chain reserve submission, configurable. Commit future upper-bound deadline ≤ event start; ensure full actual 30m Stripe session can fit after confirmed reservation. Example: 18:10 begin, 18:12 max init, 18:41 actual expiry, 18:42 bound. |
| Payment window | Actual provider expiry ≤ bound and before/at event start. Worker checks provider evidence of paid time strictly before expiry and S. Contract checks supplied paidAt against reservation creation/bound/start and execution time; exact clock handling to validate in sandbox. |
| Fulfillment grace | Payment may precede batch end or occur after batch end within valid hold; deliver before S + 15m unless cancelled. Batch closure alone does not invalidate valid paid holds. At/after grace, reject delivery. |
| Unknown or cancelled | Do NOT auto-release when time elapses or browser closes. Reconcile payable/paid/terminal provider state, receipts and canonical reservation. Before reversing captured undelivered fiat, confirm on-chain CANCELLED; if FULFILLED use holder claim path only. |

Account-level limits, Stripe eligibility, verified session/recipient, payment truth and webhook dedup are app-only. On-chain payment role is trusted to report truthful provider outcomes. No on-chain Stripe API, no new session after cutoff, no substitute wallet.

PHASE 1.4  /  09

## Event cancellation and refund vault

PRD EVT-04, REF-01–08; BFS BF-16–19; EC-03, EC-05, EC-13–14; BF-T04

### SC-15  Refund reserve and outstanding liability

| Vault action | Permission and accounting |
| --- | --- |
| depositReserve(eventId, amount) | Current controller funds own event reserve with exact USDC, before or after cancellation. Credit matching event balance only; direct unsolicited ERC-20 transfers do not create event credit. |
| withdrawReserve(eventId, amount) | Current controller only. Before cancellation, up to own event reserve. After cancellation, at most max(0, event reserve − liability). No admin sweep from accounted reserves; another event’s funds inaccessible. |
| disburse(eventId, holder, amount) | Only immutable EventTicket contract may instruct payout for valid atomic claim. Debit event accounting before transfer; ensure sufficient event balance and no cross-event borrowing. |

**Liability.**  Sum delivered and not refund-burned units × original batch price in USDC base units; track from first sale, including fiat. Transfers and unsold burns do not change it. Ended event can still cancel and liability remains; cancellation itself does not zero or create liability.

### SC-16  Cancel and clean up

**Cancellation.**  Controller sets irreversible cancellation flag in bounded O(1) operation without looping over every batch/order; no reserve prerequisite. All new sales/holds/activations and fulfillment cease at execution. App shows shortfall and acknowledgement before signing.

**Cleanup.**  Permissionless inventory cleanup releases unminted commitments and burns eligible unreserved inventory. Payment worker expires/reconciles unpaid sessions and confirms hold cancellation before reversing captured undelivered fiat. Execution order wins when fulfillment races cancellation.

### SC-17  claimRefund(batchId, quantity)

Current token holder selects one batch and positive quantity; validate cancelled event, holder balance, immutable unit price, event reserve and outstanding liability. Burn selected delivered units, reduce liability, instruct vault to pay exact USDC; all revert if any step fails. No approval-based third-party claim, partial per-unit payout, original-owner requirement or fiat account requirement. Transfers remain possible and entitlement follows current holder.

Underfunded events may cancel; top-ups enable later claims. First-come chain execution; a $50 batch × 3 tickets = 150 USDC nominal. A post-delivery Stripe dispute or external refund is an off-chain discrepancy, never a reason to seize token or erase holder entitlement.

PHASE 1.4  /  10

## Contract interface and backend integration

Proposed ABI names, stable semantics; final signatures and payloads frozen with implementation

### SC-18  Business logs and read model

| Business event family | Minimum indexed identity and payload |
| --- | --- |
| EventCreated / ControllerChanged / EventCancelled | Event ID, controller or old/new controller, immutable cap/start/fiat flag at creation; cancellation actor/time. |
| FundamentalsUpdated / VerificationAttested / VerificationRevoked | Event ID, old/new revision, digest and start, signer/actor, nonce/status. Confirm actual matching revision before marking catalog Verified. |
| CategoryCreated / CapacityReallocated / PurchaseLimitChanged | Event and category IDs, previous/new capacities and category limits; emit per changed category. |
| BatchScheduled / BatchAmended / BatchActivated / BatchClosed / BatchExpired / UnsoldBurned | Event, category, token ID; quantity, price cents, timestamps, previous/new status or burned amount as applicable. |
| CryptoPurchased / ReservationCreated / ReservationFulfilled / ReservationCancelled | Event ID; buyer/recipient; reservation ID for fiat; bounded item IDs/quantities/price or total; time/method; distinct terminal outcome. |
| ReserveDeposited / ReserveWithdrawn / RefundClaimed | Event ID; controller/holder; amount in USDC units and resulting reserve/liability as appropriate; token ID/quantity for claim. |

**Read interface.**  Mapping-backed getters for event/category/batch, current eligibility/availability/counters, reservation state, verification revision, liability/reserve, immutable settlement token and protocol limits. ERC-1155 standard balance/approval/supply and URI methods; no historical enumeration on-chain.

### SC-19  Integration contract

**Worker and indexer.**  RabbitMQ handles durable commands (activate, reserve, fulfill, cancel, cleanup, attest); signer-specific nonce serialization; no blind resend. Permissionless cleanup/activation may be executed by third party: check confirmed state and skip/reconcile duplicates.

**Synchronization.**  Block-range polling via Web3j/Alchemy, journal canonical block hash, transaction hash and log index; Kafka consumers idempotently project confirmed events. Track pending/confirming/reconciling; handle reorg and known reverted submitted receipts. Associate app IDs only after canonical creation evidence; dedup business issuance from standard transfer logs.

ABI delivery: compiled JSON + addresses/network/config manifest; event schemas and indexed fields, custom error catalog, sample signed approval payload, exact integer units and deployment/role wiring. No sensitive payment or user data in calldata or logs.

PHASE 1.4  /  11

## Security, invariants and verification

OpenZeppelin base libraries; Foundry tests accompany each milestone, no implementation evidence yet

### SC-20  Security controls

Use pinned Solidity and OpenZeppelin ERC1155, ERC1155Supply, AccessControl, ReentrancyGuard, SafeERC20, EIP712 and ECDSA. Guard cross-contract calls and ERC-1155 receiver callbacks; test reentrancy, malformed arrays, unknown IDs, zero amounts, arithmetic, unauthorized roles, replay and malicious receiver rejection. No private keys committed, no arbitrary token seizure/mint, no global pause or upgrade path.

### SC-21  Required stateful invariants

| ID / Domain | Property to assert after arbitrary valid action sequences |
| --- | --- |
| I-01  Capacity | At each category and event: sold + unsold + committed ≤ cap; sum category caps ≤ event cap. Sold monotonic; activated counters move rather than duplicate. |
| I-02  Inventory | 0 ≤ reserved ≤ unsold; ERC-1155 inventory balance equals unsold for activated token; no mint before due authorized terms. No unauthorized custody inflow. |
| I-03  Scheduling | No overlapping eligible active windows per category; activated quantity/price/time immutable; expired/closed batch never reopens. |
| I-04  Settlement | Reservation ID never reused; terminal state irreversible; atomic multi-item delivery or none; exact price and inventory counters; fulfillment never at/after grace or after cancellation. |
| I-05  Authority | No unauthorized event/role actions, no mint bypass, immutable event cap; only signed current controller can cancel/replace; approval nonce/domain/revision binding. |
| I-06  Supply and liability | For each batch, delivered outstanding units = lifetime sold minus refund-burned units. Liability equals sum of outstanding units × original price. Transfer conserves supply/liability; unsold burns do not change liability. |
| I-07  Vault isolation | Sum accounted event reserves ≤ actual vault USDC balance; one event cannot spend another’s reserve; after cancellation withdrawal only surplus; exact atomic refund reduces holder balance/liability/reserve. |
| I-08  Cancellation | Cancelled flag irreversible; no primary sale/reservation/activation/fulfillment; holder transfer/refund entitlement preserved. Substandard reserve or callback failure does not partially burn/pay. |

### SC-22  Test layers

Unit: every action, custom error, boundary and emitted event. Fuzz: quantities, pricing, capacity, dates, limits, roles, signature fields. Stateful: multiple actor handlers and ghost counters for I-01–08. Integration/adversarial: mocked USDC, receiver rejection/reentrancy, real contract-to-vault atomicity, Anvil and Arbitrum Sepolia smoke tests. Keep revert expectations explicit and inspect non-vacuous action coverage.

PHASE 1.4  /  12

## Manual development checklist and deployment gates

Progress tracker: change status and attach commit/test evidence; no implementation marked complete

### Implementation sequence

| Milestone / requirement IDs | Status | Evidence / date |
| --- | --- | --- |
| M01  Foundry workspace, pinned dependencies, mocks, role/deployment skeleton (SC-01–04, 20) | Not started |  |
| M02  Registry, categories, identity, controller, cap and lifecycle guards (SC-03–05, 07–08) | Not started |  |
| M03  Verification revisions, EIP-712 sign/recover and replay tests (SC-06) | Not started |  |
| M04  Scheduled/immediate batches, custody, closure and cleanup (SC-07–10) | Not started |  |
| M05  USDC primary purchase and shared accounting (SC-11–12) | Not started |  |
| M06  Fiat reserve/fulfill/cancel and cutoff races with mock payment authority (SC-13–14) | Not started |  |
| M07  Cancellation, shared vault, reserve/claim and liability tests (SC-15–17) | Not started |  |
| M08  Unit/fuzz/invariant suite, adversarial callbacks, gas bounds and ABI/events (SC-18–22) | Not started |  |
| M09  Anvil + Arbitrum Sepolia deployment, manifest and integration handoff | Not started |  |

### Acceptance gates

**Local build.**  All applicable requirement tests pass; strict time/cap and terminal-state boundaries, exact accounting, all role checks, reentrancy and EIP-712 replay covered. Record test output, invariant runs/handler coverage, gas snapshots and dependency/commit hashes.

**Deployment.**  Freeze limits, ABI, deployment wiring and token address only after benchmarks. Deploy completed ticket + vault together with permanently bound references; ensure admin/worker keys and role assignments correct. Intermediate Anvil/testnet drafts may be disposable, not a migration promise.

**Integration.**  Verify Stripe Connect sandbox expiry/evidence/capture/reversal and confirmed chain policy; then backend/API and frontend. No live funds or production audit implied. Refund UI separately sequenced, but core and vault complete before final deployment.

Update every milestone from Not started → In progress → Implemented → Verified, or Blocked. Do not mark Verified from compilation alone.

PHASE 1.4  /  13

## Decision precedence and remaining gates

Phase 1.4 decisions control these specific points; PRD, SAD and BFS otherwise remain applicable

### Supersession register

| Earlier source / topic | Approved replacement or refinement |
| --- | --- |
| Legacy Smart Contract Requirements v0.1 | Superseded in full: no resale marketplace, no authorized discretionary mint, no category-per-token model or transfer cutoff. Use batch token IDs, primary inventory and refunds. |
| PRD INV-01 / BFS BF-08 | Event cap immutable; category cap allocation mutable under allocated minimum and aggregate event ceiling. |
| SAD 06, 07 / BFS BF-09–10 | Workers automate activation and deterministic cleanup; any address can execute eligible committed operations. Fiat/verification remain restricted roles. Permissionless direct creation; catalog import requires current wallet proof. |
| BFS BF-04, BF-07, BF-14 | End remains informational during grace; version-matched EIP-712 approval for atomic fundamental update; payment upper-bound on-chain with real provider reconciliation. |
| PRD REF / SAD refund later | Refund domain developed separately but both non-upgradeable contracts completed before final deployment. Shared vault, event-specific accounting and two-decimal price. |

### Still to prove or finalize during implementation

| Gate | Required evidence / decision |
| --- | --- |
| G-01  Gas / size | Choose numeric caps for categories, pending schedules and checkout items; benchmark worst-case amendments, reschedule, claim, basket, deployment bytecode. Confirm bounded ordered structure; mirror limits in Java. |
| G-02  Interface / digest | Freeze exact ABI, event/error format, canonical fields/encoding and URI policy, signature domain/type/expiry, stable import/correlation, deployment binding strategy. Do not publish private data. |
| G-03  Provider / RPC | Prove Stripe actual payment timestamp/expiry behavior and initialization window in sandbox, confirmation thresholds, reorg and reversal reconciliation. Payment worker key and nonce recovery. |
| G-04  Scope guard | Retain creation-time category set; positive prices, no free event/extra category addition unless explicitly requested. Test subsequent capacity reallocation and external wallet changes. No admission or marketplace. |

### Reference links

Standards and libraries: [ERC-1155](https://eips.ethereum.org/EIPS/eip-1155); [OpenZeppelin ERC-1155](https://docs.openzeppelin.com/contracts/5.x/api/token/erc1155); [AccessControl](https://docs.openzeppelin.com/contracts/5.x/access-control); [SafeERC20](https://docs.openzeppelin.com/contracts/5.x/api/token/erc20); [Foundry](https://getfoundry.sh/)

Design provenance: Phase 1.4 sessions 1–7 (approved), PRD v1.2, SAD v1.2, BFS v1.0. BFS audit EC-01–24 and BF-T01–05 remain required integration cases; SC-21 covers contract-side invariants; app-only cases remain backend/frontend gates.
