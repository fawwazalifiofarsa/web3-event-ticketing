Original: [Event_Ticketing_Business_Flow_Specification_v1.0.docx](source/Event_Ticketing_Business_Flow_Specification_v1.0.docx) · Version v1.0

BUSINESS LOGIC  /  BASELINE v1.0

# Blockchain Event Ticketing Platform

Business Flow Specification (BFS)

Phase 1.3  •  25 December 2026  •  Personal engineering project

### Purpose and status

Approved business decisions for event scheduling, verification, capacity, checkout, cancellation, wallet authority and recovery. Use this specification to define contract behavior in Phase 1.4, then backend state machines and frontend screens. PRD v1.2 defines product scope; SAD v1.2 defines system architecture. This document resolves their business-flow details, not API signatures, database schema or implementation evidence.

### Decisions that changed the baseline

| Area | Agreed direction |
| --- | --- |
| Event lifecycle | Start time is sales cutoff; end date required, exact end time optional. Ended is informational; organizer may still cancel. |
| Batch inventory | Immediate mint or signed scheduled commitment; allocate capacity when scheduled, mint only when activated. |
| Checkout | 2-minute initialization timeout; actual 30-minute payment window ends by event start; timely paid fulfillment allowed for 15 minutes after start. |
| Wallet control | App association changes require reauthentication; direct chain replacement requires current wallet only. No recovery/co-signing authority. |
| Refunds | Separate development domain; current holder claims selected quantity per batch, first-come, full-price USDC. |

### Contents

| Section | Page |
| --- | --- |
| 01  Event lifecycle and rescheduling | 2 |
| 02  Verification and fundamental changes | 3 |
| 03  Batch scheduling and inventory | 4 |
| 04  Checkout and payment deadlines | 5 |
| 05  Reservation settlement and recovery | 6 |
| 06  Event cancellation and refunds | 7 |
| 07  Wallets, history and transaction feedback | 8 |
| 08  Edge-case register: inventory and checkout | 9 |
| 09  Edge-case register: finance and recovery | 10 |
| 10  Technical gates and configuration backlog | 11 |

PHASE 1.3  /  01

## Event lifecycle and rescheduling

PRD EVT-01–04, INV-03–05 • SAD D02 • EC-03–05

### Event state and visibility

| State | Entry condition and allowed transitions |
| --- | --- |
| Draft | Verified organizer creates off-chain record. Edit or delete freely. Publish only after signed on-chain creation confirms. |
| Upcoming | Published and before start; primary sales depend on activated batches. May reschedule under constraints or cancel. |
| Ongoing | Derived automatically at event start. No new primary sales or payment sessions; eligible paid orders may fulfill through grace. Organizer may end manually or cancel. |
| Ended | Derived at scheduled end or manually marked ended after start. Cannot return to Upcoming/Ongoing. Can still be cancelled by organizer. |
| Cancelled | Irreversible on-chain cancellation by current controlling wallet. Stops new purchases and fulfillment immediately at execution; refund entitlement follows delivered tokens. |
| Archived | Visibility only for Ended or Cancelled. Preserve catalog record, financial and verification history, holder access and claim eligibility. No hard delete. |

### Scheduling

**BF-01  Event timestamps.**  Require start date, exact start time, event timezone and end date (default start date). Optional exact end time; if absent, derive ended at the next local midnight following end date. Normalize time for comparisons; resolved end must be after start.

**BF-02  End and cancellation.**  No explicit cancellation deadline. Ended is not automatic cancellation and non-attendance does not confer refund rights. Manual end cannot precede start; cancellation always uses a signed chain transaction.

**BF-03  Reschedule.**  Before the original start only, propose a future date/time compatible with committed sale windows and outstanding reservations. Never silently modify activated or scheduled batches. Reject incompatible changes and revalidate on execution; verified events also require review.

**BF-04  Cutoffs.**  Let S be the confirmed event start. New primary sales and reservations require time before S. Timely paid existing reservations may fulfill before S + 15 minutes if not cancelled. End status is informational, not an independent on-chain cutoff.

Boundary: the grace clock is based on event start, not displayed end. If a very short event is marked ended inside grace, the current rule still permits eligible delivery until grace expires unless cancelled. Confirm whether to add an exception before contract freeze; no admission guarantee is implied.

PHASE 1.3  /  02

## Verification and fundamental changes

PRD VER-01–04 • SAD D08 • Verification is optional and does not gate sales.

### Request lifecycle

| Request state | Behavior and visible catalog |
| --- | --- |
| Initial request pending | One request per event; submitted fundamentals locked, promotions editable, eligible sales continue. Public Not Verified status remains until confirmed attestation. |
| Change request pending | Verified catalog retains prior approved fundamentals with pending warning. Review one combined proposal and evidence. |
| Withdrawal | Organizer withdraws request before administrative decision, then edits/resubmits. No conflicting parallel requests. |
| Rejected | Initial request remains Not Verified; change request keeps prior Verified version. Retain decision history; organizer may request again. |
| Approved, awaiting confirmation | Retain old catalog and pending warning until matching on-chain evidence and any required organizer-signed date change confirm. |
| Verified | Publish approved version and corresponding attestation together in the application. Notify organizer and eligible current holders of approved fundamental changes. |
| Revoked | Visible Revoked status, preserve prior evidence and history. No sales suspension, confiscation or event cancellation powers. Reverification permitted; status stays Revoked while pending. |

### Fundamental date changes

**BF-05  Approval is not organizer authority.**  Organizer proposes date change; validate batch and reservation compatibility. Admin reviews proposal and supporting documents. After approval, organizer authorizes date update; revalidate eligibility. Publish new catalog only after the matching date update and attestation confirm.

**BF-06  Content boundaries.**  Event identity/name, organizer, venue and date/time are fundamental. Promotion (description, artwork, performers, sponsors) remains editable. Detailed reasons and private supporting documents are visible only to appropriately authorized parties, not public.

**BF-07  Chain mismatch.**  If external chain changes or a reorg invalidate a displayed attestation match, reconcile and never portray mismatched fundamentals as verified. Exact atomic attestation/version binding and stale-approval protections are Phase 1.4 decisions.

PHASE 1.3  /  03

## Batch scheduling and inventory

PRD INV-01–08 • SAD D02, D07 • EC-01–03, EC-06–07

### Transition matrix

| Batch state | Permitted action and capacity accounting |
| --- | --- |
| Draft | Freely edit/delete; no signature, commitment or tokens. |
| Scheduled | Organizer signs exact future terms and commits available capacity on-chain. No tokens yet. Signed amendments/cancellation permitted before activation, revalidate time/capacity. |
| Active | Immediate organizer-signed activation, or worker executes exact authorized scheduled terms when due. Mint into inventory atomically; quantity, price, start and end commitment immutable except irreversible early closure. |
| Temporarily unavailable | All remaining minted inventory reserved; not sold out. Reopen availability if eligible unpaid holds cancel. |
| Sold out | All batch units delivered, no unsold inventory remains. Automatically treated closed for overlap; next compatible batch may start early. |
| Closed / expired | No new purchases or holds. Manual organizer signature, sale-window expiry or sellout. Resolve existing timely paid holds; burn eligible unreserved stock. Cannot reopen. |
| Unminted cancelled/expired | Cancel schedule before mint or expire if activation no longer eligible. Release confirmed commitment; no token burn needed. |

### Capacity rules

**BF-08  Invariant.**  Lifetime primary sold units + minted unsold units (including reserved) + scheduled unminted committed units ≤ category cap. Sum corresponding quantities across categories ≤ event cap. Activation transfers a commitment into minted inventory, not a second allocation.

**BF-09  Schedules.**  One active sale window per category; different categories may overlap. End time is optional, defaults to event start at commitment; no silent extension after postponement. Early closure/sellout permits an earlier compatible next batch but does not auto-advance existing schedules.

**BF-10  Inventory protection.**  Confirmed unsold burns release capacity; refunds or returns of delivered tokens never do. Reject unsolicited transfers to inventory custody. Scheduler outage does not permit new sales outside time bounds or create inventory before minting.

PHASE 1.3  /  04

## Checkout and payment deadlines

PRD PAY-01–10, INV-04, INV-07 • SAD D01–02 • EC-06, EC-08–11

### Checkout eligibility

**BF-11  Cart and payment methods.**  One event per checkout; multiple categories. Cart does not hold inventory. Check current batch, amount, quantity, limits, availability and payment eligibility; reject stale selection and ask reconfirmation. Do not silently substitute a batch, price or quantity.

**BF-12  USDC.**  Registered or wallet-only buyer signs exact atomic purchase. No account required; check current unreserved inventory, price and time on-chain. No new primary purchase after event start or cancellation.

**BF-13  Fiat.**  Verified account, verified linked recipient and event opted into fiat with currently eligible organizer settlement account. One outstanding reservation per account/event/category across wallets. Bind exact items, terms and recipient; complete multi-category delivery atomically.

### Timeline example: event starts 19:00

| Time | Rule |
| --- | --- |
| 18:30 latest | Checkout created only after confirmed reservation; actual 30-minute expiry must not exceed 19:00. Recheck after initialization. |
| 18:59 example | Customer pays within provider expiry, before event start. Verified payment qualifies for fulfillment even if its webhook arrives later. |
| 19:00 | No new purchases or fiat payments eligible. New checkout prohibited unless full 30-minute payment window fit before start. |
| 19:00–19:15 | Previously reserved, timely paid orders may fulfill if event not cancelled; retry/reconcile. |
| 19:15 | Further fulfillment ineligible. Reconcile execution outcome; if not delivered, confirm on-chain cancellation, reverse captured fiat independently. |

### Initialization and user cancellation

**BF-14  Initialization.**  Configurable 2-minute timeout starts before reservation submission. After timeout reconcile unknown reservation or Session creation; resume known valid session, cancel reservation if no session was created and no payment possible. Never create duplicate payable sessions.

**BF-15  Explicit cancel.**  User can request unpaid checkout cancellation. Request provider expiry and reconcile actual payment outcome. If payment won and remains eligible, fulfill normally. Browser close, abandoned redirect or card failure alone does not release a payable session.

PHASE 1.3  /  05

## Reservation settlement and recovery

PRD PAY-09–14 • SAD D01–04 • EC-08–12, EC-15, EC-19–22

### Distinct authoritative states

| System | State model |
| --- | --- |
| Smart contract | No reservation → ACTIVE → FULFILLED or CANCELLED (exclusive; all selected quantities atomic). |
| Payment gateway | Local initialization, payable Session, verified timely paid, terminal unpaid or late/ineligible captured; uncertainty requires provider reconciliation. |
| Order UI | Initializing, Awaiting payment, Payment confirmed / Fulfilling, Completed, Cancelling / Reconciling, Failed / Expired / Cancelled. Display reversal status separately. |
| Fiat reversal | Not required, Pending, Confirmed, Failed/unresolved; only confirm success on provider evidence. |

### Outcome and recovery rules

| Observed outcome | Required transition |
| --- | --- |
| Timely paid and eligible | Persist verified result; durable RabbitMQ delivery. Retry recoverable problems and reconcile unknown receipts through deadline. Confirm actual delivered state before success. |
| Unpaid and no longer payable | Confirm provider terminal state; atomically cancel reservation. Release into eligible active batch or burn closed/event-cancelled units. |
| Captured, delivery permanently impossible or grace expired | Reconcile possible prior execution. If not fulfilled, cancel on-chain and confirm at required threshold; reverse original fiat payment. No recipient substitution. |
| Cancellation and fulfillment race | Execution order wins; FULFILLED cannot be cancelled or reversed as undelivered. CANCELLED cannot fulfill; independently reverse captured payment. |
| Reversal pending or failed | Eligible stock release does not wait for reversal. Track refund status, retry/reconcile; do not mark refund confirmed early. |
| RPC, webhook or worker failure | Maintain durable order identity, known transaction and provider references; reconcile before resubmission. DLQ, timeout, absent webhook/log or closed browser is not proof of failure. |

Authority: provider confirms payment, blockchain decides reservation and delivery. Database is the durable orchestration record; no cross-system atomic transaction. Stripe capabilities, evidence timestamps and reversal behavior must be proven in sandbox.

PHASE 1.3  /  06

## Event cancellation and refunds

PRD EVT-04, PAY-12–14, REF-01–08 • SAD D03, D05 • EC-03, EC-05, EC-13–14

### Cancellation by organizer

**BF-16  Irreversible cancellation.**  Organizer signs even if event ended or reserve underfunded. In app show outstanding liability, reserve and shortfall with explicit acknowledgment before signing. At chain execution stop all new primary sales and all further delivery. Confirm on-chain; notify and clean up asynchronously.

| Affected resource | Expected outcome |
| --- | --- |
| Active or closed minted batches | Close sales and burn eligible unreserved unsold units; resolve holds first. |
| Scheduled unminted commitments | Cancel and release committed capacity without minting. |
| Unpaid fiat sessions | Expire and reconcile, then cancel holds if undelivered. |
| Paid, undelivered | Confirm exclusive hold cancellation before original-method fiat reversal. |
| Delivered token | Current holder has USDC cancellation entitlement. Transfers remain permitted. |
| Reserve | Lock funds up to outstanding liability; allow top-up; only surplus withdrawable. |

### Refund domain (separately implemented)

**BF-17  Claim.**  Holder selects one batch token ID and quantity. Burn eligible tokens and pay exact original batch price × quantity in USDC atomically. No partial per-unit payout, gas or resale reimbursement. Claim order follows chain execution; insufficient reserve reverts all selected units.

**BF-18  Liability.**  Sum delivered, unrefunded eligible units × immutable batch prices. Transfer and unsold burns do not change liability; confirmed successful refund burns reduce it but never restore primary capacity. Example: liability 5,000 USDC, reserve 2,000 USDC, shortfall 3,000 USDC. Before cancellation, organizer may deposit or withdraw reserve; after cancellation, only surplus above liability may be withdrawn, and deposits remain allowed. Voluntary funding does not guarantee payment.

**BF-19  Discrepancies.**  Record external Stripe refunds or chargebacks after delivery as organizer financial discrepancies; cannot confiscate current holders’ tokens or remove cancellation entitlement. No dispute-resolution UI or platform override.

Fiat reversal covers captured payments with no delivered token; USDC cancellation claim covers delivered tokens. Preserve price, sold quantity, cancellation, entitlement and reserve compatibility now; enable actual refund views only with the refund implementation.

PHASE 1.3  /  07

## Wallets, history and transaction feedback

PRD AUTH-01–02, WAL-01–06, TRX-01–08, NOT-01–09 • SAD D07 • EC-15–19, EC-22–24

### Account and wallet action matrix

| Action | Platform / blockchain requirement |
| --- | --- |
| Anonymous or logged-in switch | No account reauthentication for temporary active wallet switch. On-chain operations require wallet signing; anonymous crypto activity remains wallet-based. |
| Link wallet | Verified account, password confirmation or email OTP, signed wallet proof, consent and exclusive linkage. |
| Unlink wallet | Password or email OTP; warn if pending fiat delivery; bound recipient unchanged, original fiat account history retained. Designated wallet must first be replaced and confirmed. |
| App designated-wallet replacement | Current wallet signs; account reauthentication and another verified linked wallet. Recognize authority/revenue change after confirmation. No unilateral backend replacement. |
| Direct on-chain replacement | Current controlling wallet signs only. Reconcile external change; retain original organizer account/history and restrict app management until new controller is properly linked. No recovery if lost. |

### Transaction history and recovery

**BF-20  Unified purchase/activity.**  One expandable purchase record in timestamp order (fiat creation, confirmed block time, deterministic tie-breaker). Show relevant transfers and holdings for currently linked wallets, not external sale prices. Do not duplicate fulfillment transfers as new purchases. Known submitted reverted transactions may be recorded, not rejected pre-submission or unknown hashes.

**BF-21  Confirmation.**  Show Pending, Confirming, Successful, Failed or Reconciling as appropriate. A chain reorg returns affected activity to Reconciling; correct projections and reconcile canonical external state before retry or refund. Poll persisted status, not external services from the browser.

**BF-22  Notices.**  Email and contextual updates only. Deduplicate sends; notify registered linked current holders of cancellations and approved changes. No persistent notification center. When building frontend, document self-custody/no recovery in Terms of Use, and wallet links/public chain/association handling in Privacy Policy; use clear sensitive-action warnings.

PHASE 1.3  /  08

## Edge-case register: inventory and checkout

EC-01–12 from SAD audit • Business behavior agreed; verify with automated tests.

| ID / Scenario | Expected business behavior and test intent |
| --- | --- |
| EC-01  Last ticket contention | Concurrent crypto purchase/reservation allocate atomically, never oversell. |
| EC-02  Burn worker offline | Reject closed/expired new sales despite cleanup outage; recover capacity only on confirmed burns. |
| EC-03  Event cancellation with stock | Cancel unminted commitments; burn eligible unreserved units; reconcile holds before on-chain cancel and fiat reversal. |
| EC-04  Event date conflicts with batches | Reject incompatible proposed date/hold changes or rescheduling after original start; revalidate before applied. |
| EC-05  Cancellation after completion | Ended is informational; signed irreversible cancellation allowed; no reopening. |
| EC-06  Stale checkout quote | Reject, show updated terms and require reconfirmation; never silently substitute price, batch or quantity. |
| EC-07  Sold tickets returned to custody | Reject unsolicited deposits; token balance is not saleable inventory. Delivered/refunded assets do not release capacity. |
| EC-08  Browser closed | Durable checkout, fulfillment and expiry processing continues; browser close is not cancellation. |
| EC-09  Card authentication failure | Hold while session payable; explicit cancel or actual expiry triggers reconciliation, not blind release. |
| EC-10  Session response lost | Reconcile stable session identity/idempotency, reuse known payable session and never create competing sessions. |
| EC-11  Organizer loses eligibility | Disable new fiat, keep USDC; expire/reconcile sessions and honor already paid eligible orders. |
| EC-12  Multi-category failure | All intended quantities delivered atomically or revert; no partial completion. |

### Additional test candidates from the agreed flows

**BF-T01  Scheduled activation.**  Concurrent activation, amendment and cancellation must respect exact signed terms, capacity, sale windows and one activation; delay or outage never creates nonexistent inventory.

**BF-T02  Grace boundary.**  Attempt at last eligible pre-start purchase, provider deadline, start, and start + 15 min; reconcile fulfilled-before-cutoff receipt observed later. Explicit event cancellation overrides grace.

**BF-T03  Verification.**  Withdraw/resubmit, rejected or revoked status, concurrent revisions and matching signed date update; do not expose changed verified data before confirmation.

PHASE 1.3  /  09

## Edge-case register: finance and recovery

EC-13–24 from SAD audit • Business behavior agreed; technical evidence pending.

| ID / Scenario | Expected business behavior and test intent |
| --- | --- |
| EC-13  Post-delivery dispute | Record organizer discrepancy; original customer’s dispute cannot invalidate an independently held token. |
| EC-14  External organizer Stripe refund | Record discrepancy; no ownership changes, no invented token burn or cancellation entitlement change. |
| EC-15  Recipient unlinks pending | Reauthenticate and warn; allow unlink except designated-wallet guard. Deliver to original bound address; original account keeps fiat order. |
| EC-16  Concurrent wallet linking | Database uniqueness plus verified control; one active linked account, losing request fails safely. |
| EC-17  Organizer replacement race | Chain execution order determines controller and future revenue. App requires confirmed state; handle direct changes without silently reassigning account ownership. |
| EC-18  Organizer loses wallet access | No platform recovery or forced replacement; account password reset cannot restore chain authority. |
| EC-19  Recipient rejects ERC-1155 delivery | Atomic revert; no replacement recipient; retry if recoverable, otherwise confirm reservation cancellation then reverse fiat. |
| EC-20  Kafka crash before offset commit | Reprocess idempotently; projection and marker atomically committed before offset. |
| EC-21  Worker crash after broadcast | Store signed tx identity/nonce, reconcile receipt/contract state before retry; no blind resend. |
| EC-22  Indexed block reorg | Mark affected records Reconciling; recover canonical state and dependent workflow safely, no blind fulfillment/refund. |
| EC-23  Replay duplicate emails | Rebuild projections without duplicate external emails; persist deduplication markers. |
| EC-24  Anonymous purchase reverts | Record only known submitted hashes/receipts; no false record for rejected wallet confirmation or absent logs. |

### Additional test candidates from the agreed flows

**BF-T04  Underfunded claims.**  Cancel with shortfall; subsequent top-up enables full per-ticket selected quantity payout; insufficient claim reverts, transfer preserves entitlement, no capacity replenishment.

**BF-T05  Wallet security.**  Temporary switching does not require reauthentication; persistent link/unlink does. Direct chain change requires current wallet, not backend approval. Reconcile unlinked controller without recovery.

PHASE 1.3  /  10

## Technical gates and configuration backlog

Approved business behavior is not implementation evidence; resolve technical design before freezing contracts.

### Phase 1.4: contract requirements

| Gate | Required resolution |
| --- | --- |
| Capacity and activation | Exact lifecycle, cap accounting, authorized commitment/amend/cancel, activation by worker without discretionary mint, immutable activated terms, expiry/early closure and unsolicited custody transfers. |
| Event and attestation | Time boundary comparisons and rescheduling guard; exact matching version/attestation and date update synchronization, replay/stale approvals and direct chain mismatch policy. |
| Reservation and refunds | IDs, atomic multi-category reservation transitions, confirmation and eligibility rules, 15-min grace, cancellation race, price/entitlement accounting and reserve/burn interfaces. |
| Authority | Current-wallet operations, linked-account checks solely at app layer, restricted worker activation/inventory roles and separate attestations; no wallet recovery. |
| Boundary to confirm | Short event ending within 15-min grace: present agreed informational end versus financial grace as separate rules; confirm if an additional guard is desired before contract freeze. |

### Environment/configuration backlog

| Setting candidate | Baseline or action |
| --- | --- |
| Checkout initialization timeout | 2 minutes; backend configuration, triggers recovery not release. |
| UI status polling | SAD adaptive 2s / 5s / 10s / 30s policy, configurable. |
| Worker backoff, retry, reconciliation | Define operational limits, backoff and scheduling intervals, DLQ and alerts; retries do not prove failure. |
| RPC / confirmations / retention | Define network/operation-specific confirmation thresholds, index range, checkpoint/reorg policy, broker retention and resource budgets. |
| Business/financial rules | 30-minute provider window, event start sales cutoff, 15-minute grace, fixed caps, immutable price and reserve rules must be enforced by applicable authoritative systems, not backend env alone. |

### Acceptance and next step

Validate Stripe Connect sandbox and actual payment/session expiry outcomes, scoped webhooks, explicit cancellation, direct charges and reversals. Define API contracts, DB schema, event payloads and configuration specification during technical design. Run Foundry invariants, integration/failure and frontend tests against the 24 audit cases plus BF-T01–05. No measured results yet.

Next: Phase 1.4 Smart Contract Requirements. The original Smart Contract Requirements draft is superseded and will be revised there. Refund delivery remains separately sequenced.
