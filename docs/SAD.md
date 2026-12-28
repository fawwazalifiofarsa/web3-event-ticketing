Original: [Event_Ticketing_System_Architecture_v1.2.docx](source/Event_Ticketing_System_Architecture_v1.2.docx) · Version v1.2

SYSTEM DESIGN  /  BASELINE v1.2

# Blockchain Event Ticketing Platform

System Architecture Document (SAD)

Phase 1.2  |  25 December 2026  |  Personal engineering project

### Architecture baseline

A local-first, Java modular monolith with independently scalable runtime processes. PostgreSQL stores application state; Arbitrum Sepolia is authoritative for ticket assets and inventory; Stripe Connect is the preferred sandbox fiat gateway. RabbitMQ distributes durable work and Kafka distributes confirmed blockchain events for replayable projections.

### Relationship to the PRD

Aligned with PRD v1.2 and Business Flow Specification v1.0. Phase 1.3 refines event lifecycle, verification, scheduled activation, payment deadlines, cancellation/refunds and wallet association controls. Audit decisions remain agreed except D02’s fulfillment cutoff is superseded by the 15-minute grace.

Architecture and business flows agreed; implementation unverified. Stripe sandbox, chain confirmation policy, contract boundaries, schema and API/event contracts remain technical design gates.

### Contents (audit appendix: pages 17–19)

| Section | Page |
| --- | --- |
| 01  System context and component architecture | 2 |
| 02  Backend modules and runtime processes | 3 |
| 03  Data ownership and persistence | 4 |
| 04  Payment gateway and checkout | 5 |
| 05  Fiat reservation, fulfillment and reversal | 6 |
| 06  Blockchain integration and indexing | 7 |
| 07  RabbitMQ workload queues | 8 |
| 08  Kafka event distribution and partitioning | 9 |
| 09  Transactional consistency and idempotency | 10 |
| 10  Failure recovery and concurrency | 11 |
| 11  Authentication and security | 12 |
| 12  Performance and scalability | 13 |
| 13  Infrastructure, storage and CI/CD | 14 |
| 14  Observability and verification | 15 |
| 15  Acceptance gates and remaining decisions | 16 |

PHASE 1.2  /  01

## System context and component architecture

Decision: modular monolith, one backend codebase, distinct runtime roles.

React/TypeScript uses Spring Boot REST endpoints; a verified account can buy or organize events, and wallet-only customers can buy with USDC. Organizer and customer wallets sign their own privileged operations. Nginx fronts independently scalable processes sharing PostgreSQL and brokers.

![Figure 1](assets/sad-01.png)

Figure 1. Logical system architecture. Arrows show principal interactions only.

Workers update owned data. Web3j/RPC worker activates authorized due batches and handles limited inventory operations; payment workers use Stripe, email workers SMTP, Kafka consumers projections. Organizer/customer wallets sign privileged transactions. Stripe sends verified scoped webhooks.

**Boundary.**  No separate organization entity, secondary marketplace, transfer initiation UI, admission module, platform fee or production payment service. Refund-domain compatibility is designed now; delivery is separately sequenced.

PHASE 1.2  /  02

## Backend modules and runtime processes

Decision: feature-based modular organization, internal direct calls and brokered asynchronous work.

### Logical business modules

| Module | Owned responsibility |
| --- | --- |
| Authentication | Verified email accounts, login, password recovery, JDBC sessions and sensitive reauthentication. |
| Wallet | Exclusive wallet links, proof of control, designated organizer wallet and signed replacement. |
| Event | Drafts, signed event publication/cancellation/date change, informational lifecycle and confirmed verification versions. |
| Inventory | Categories, authorized schedule commitments, activation, minted inventory, limits and reservations. |
| Order | One-event checkout, bound recipient, order lifecycle and fiat saga orchestration. |
| Payment | Organizer Connect account mapping, Checkout Sessions, verified webhooks, payment reconciliation and reversals. |
| Blockchain | Web3j adapter, scheduled activation and restricted automation/attestation, receipt tracking, indexer/journal. |
| Transaction | Unified chronological history and wallet ownership projections; no external resale price tracking. |
| Notification | Email triggers, durable delivery jobs, deduplication and delivery records. |
| Refund (later) | Cancellation entitlement, event-specific reserve, liability and atomic claim projections. |

### Execution roles

| Runtime role | Responsibility / scaling |
| --- | --- |
| API | REST, session authentication and authorization; multiple instances behind Nginx. |
| Blockchain worker | Activate only committed batches; restricted inventory automation and separate attestations; serialize per signer, monitor receipts. |
| Payment / email workers | Independent queue consumers; scale by backlog. |
| Indexer / Kafka consumers | One coordinated active indexer per stream; independent projection consumer groups. |
| Scheduler / outbox relay | Discover due jobs, claim and publish durable outbox records; prevent duplicate scheduling. |

Module boundaries govern writes; cross-module state changes use explicit service interfaces. Within one process, ordinary validation and queries use method calls. A single artifact/image can enable different roles via configuration. Do not turn modules into separate network services by default.

PHASE 1.2  /  03

## Data ownership and persistence

Decision: single PostgreSQL database, logical module ownership and clear external sources of truth.

| System | Authoritative data | Queryable application data |
| --- | --- | --- |
| PostgreSQL | Accounts, email verification, sessions, wallet associations, organizer ID, drafts, metadata, order workflow and audit. | Owned tables, published catalog, operational states, private evidence references and durable jobs. |
| Blockchain | Holdings, caps, committed schedules, minted inventory, reservations, cancellation, controlling wallet, attestations and reserves. | Confirmed inventory, wallet balances, transaction and refund projections. On-chain evidence binds approved fundamentals. |
| Stripe | Fiat payment, reversal and connected-account eligibility/settlement outcomes. | Provider references and last verified state, joined to the original order and organizer. |

### Persistence and access rules

**Table ownership.**  The module owning a table makes writes to it. The shared database may support read joins and local atomic transactions. Use constraints, foreign keys, version checks and short transactions where they enforce business invariants.

**Query projections.**  Catalog, holdings and transaction pages query PostgreSQL. Indexed blockchain views may lag and are never used alone to authorize inventory-changing operations. Display pending or stale data honestly; revalidate on chain.

**Identifiers and precision.**  Keep stable internal order, event, category and batch IDs plus chain ID, contract address, token ID, transaction hash, log index and Stripe account/payment/session references. Store monetary amounts in integer minor units or exact fixed precision; never use floating point.

**History and privacy.**  Fiat order history remains account-owned. Dynamically resolve blockchain history through currently linked wallets, preserving incoming and outgoing transfers. Wallet-only purchases are public-chain activity, not guaranteed anonymity. Store private verification evidence off-chain.

**Chronology.**  Use a stable original time (fiat order creation or confirmed block time), deterministic ID tie-breakers and separate lifecycle timestamps. Aggregate per purchase, deduplicate issuance transfers, and retain failed submitted transactions with receipts.

### Data infrastructure

PostgreSQL also supports sessions, outbox, processing records, scheduler state and chain checkpoints. Redis and a separate database per module are deferred. Schema, indexes, migration tool and data retention rules will be finalized during detailed design.

PHASE 1.2  /  04

## Payment gateway and checkout

Decision: Stripe Connect direct charges, hosted onboarding/checkout, cards only, immediate capture; validate in sandbox.

### Organizer integration

Use one platform Stripe account and one connected-account relationship per eligible organizer. Hosted onboarding collects identity and payout information at Stripe. Store the connected account ID and verified capability/eligibility status in the Payment module; do not store bank details or individual organizer API keys.

Direct charges credit the connected account, subject to provider fees. No application fee is collected. Each event can accept fiat only if the organizer has completed onboarding and the event opted in at creation. Request and validate payment data in the matching connected-account context.

![Figure 2](assets/sad-02.png)

Figure 2. The USDC and fiat checkout paths share on-chain inventory.

**Feasibility gate.**  Stripe is the preferred provider, not a tested integration. The Indonesia live account program has documented currency/payment restrictions. Confirm sandbox access, USD card payments, connected-account creation, direct charges, webhooks, expiry and reversals before committing implementation. Do not use live funds or misrepresent business location.

Reference: [Connect direct charges](https://docs.stripe.com/connect/direct-charges)  •  [Hosted onboarding](https://docs.stripe.com/connect/hosted-onboarding)  •  [Indonesia availability](https://support.stripe.com/questions/supported-payment-methods-currencies-and-businesses-for-stripe-accounts-in-indonesia)

PHASE 1.2  /  05

## Fiat reservation, fulfillment and reversal

Decision: 2-minute initialization timeout, 30-minute Checkout expiry by event start, 15-minute fulfillment grace.

![Figure 3](assets/sad-03.png)

Figure 3. Timely paid orders may fulfill through grace unless cancelled; confirmed cancellation excludes delivery before reversal.

**Reservation guard.**  One outstanding fiat reservation per account/event/category across linked wallets. Confirm inventory before Checkout; bind amount, currency, batch quantities and recipient. Reject stale quotes. Cart edits never reserve.

**Payment deadline.**  Timeout starts before reservation submission (configurable 2 min); reconcile unknowns. Actual Checkout expiry ≤ event start. Customer may request provider session expiry; reconcile paid/cancel race. Timely paid delivery before start + 15 min, never after cancellation.

**Reversal.**  ACTIVE becomes FULFILLED or CANCELLED exclusively. Retry recoverable failures through deadline. Confirm cancellation before release/burn and required reversal. Track pending/failed reversal independently. Delivery to bound recipient is unchanged by unlink; permanent recipient failure reverses after cancellation.

Reference: [Checkout Session expiry](https://docs.stripe.com/api/checkout/sessions/create)  •  [Connect charges and refund responsibility](https://docs.stripe.com/connect/charges)

PHASE 1.2  /  06

## Blockchain integration and indexing

Decision: Anvil locally, Arbitrum Sepolia publicly, Alchemy managed RPC, Web3j and block-range polling.

### Transaction authority

| User signs with wallet | Backend restricted signer |
| --- | --- |
| Organizer: publication, immediate mint or schedule/amend/close, limits, cancellation, wallet replacement, reserve actions. Customer: purchase and claims. | Activate organizer-authorized due batches; reserve, fulfill, cancel holds, release/burn. Separate verification attestation/revocation permission. |
| Link proof is not a chain transaction; reauthenticate link/unlink. Direct on-chain actions remain possible. | Typed commands; no organizer authority. Coordinate nonce per signer; persist hash/nonce and reconcile receipts before retry. |

![Figure 4](assets/sad-04.png)

Figure 4. Indexer durability and reorganization handling.

**Confirmation policy.**  Distinguish submitted, confirming, sufficiently confirmed, failed and reconciling UI states. Chain divergence moves affected activity to Reconciling; no automatic retry/refund. Define exact operation-specific thresholds and recovery before dependent actions.

**Indexing.**  Poll bounded ranges of official contract logs, retain block hashes and positions, advance the checkpoint only after durable commit, and detect divergent hashes. Reconcile affected log records and projections from a common ancestor. Also reconcile known submitted transaction receipts because reverted transactions may emit no events.

Reference: [Arbitrum sequencer and finality](https://docs.arbitrum.io/how-arbitrum-works/deep-dives/sequencer)  •  [Ethereum JSON-RPC logs](https://ethereum.org/developers/docs/apis/json-rpc/)  •  [Circle testnet USDC](https://developers.circle.com/stablecoins/usdc-contract-addresses)

PHASE 1.2  /  07

## RabbitMQ workload queues

Decision: separate durable queues by workload; commands ask a worker to perform a task.

![Figure 5](assets/sad-05.png)

Figure 5. Proposed queue names and logical worker responsibilities.

| Queue | Examples | Scaling constraints |
| --- | --- | --- |
| blockchain.commands | Activate authorized schedule; reserve, fulfill, cancel hold, release/burn; separately authorized attest/revoke. | Serialize submissions per signing wallet. Receipt monitoring may proceed independently. |
| payment.jobs | Payment status/expiry reconciliation, reversal initiation and reconciliation. | Scale independently, using order-level transition coordination. |
| email.send | Account verification, recovery, security, approved event changes, purchase notifications. | Scale independently, deduplicate and observe SMTP limits. |

### Reliability

Declare durable queues with persistent messages, use publisher confirms, and acknowledge consumption only when processing results or responsibility for durable follow-up have been recorded. A worker disconnect may cause redelivery. Use bounded retries with exponential backoff and dead-letter handling for exhausted or unprocessable jobs.

Scheduler discovers due authorized activations, expired schedules, sessions, reservation reconciliation and burns. Delayed activation cannot sell nonexistent stock. Expiry or DLQ is not proof of financial failure. Email failure cannot undo valid transactions.

Reference: [RabbitMQ confirmations and acknowledgements](https://www.rabbitmq.com/docs/confirms)  •  [Work queues with Spring AMQP](https://www.rabbitmq.com/tutorials/tutorial-two-spring-amqp)

PHASE 1.2  /  08

## Kafka event distribution and partitioning

Decision: normalized confirmed ticket events, three partitions keyed by stable event ID, independent consumer groups.

![Figure 6](assets/sad-06.png)

Figure 6. Illustrative partition assignment; each group has its own offsets.

**Event shape.**  Record type, schema version, chain ID, official contract, event ID, block hash/number, transaction hash/index, log index, normalized sub-record index and payload. Derive stable IDs and deduplicate. Normalize ERC-1155 TransferBatch records by event ID if they span events.

**Ordering.**  Publish canonical records per event in chain order. Preserve key ordering even with the outbox relay. Kafka ordering is per partition, not global. Do not assume ordering across events; use deterministic history timestamps. Each group can have up to three active partition consumers initially.

**Consumer boundaries.**  Inventory group updates availability; ownership group updates wallet balances; history group records purchases/transfers without duplicating fulfillment logs. Consumers commit offsets after durable idempotent projection changes. A confirmed state transition can enqueue RabbitMQ email or other work through the outbox.

**Replay.**  Replay retained Kafka events or reindex the chain to rebuild projections. Retain canonical raw logs/checkpoints and reconcile corrections. Suppress external side effects, such as duplicate emails, during replays. Coordinate ownership freshness before current-holder notifications.

Reference: [Apache Kafka concepts and consumer groups](https://kafka.apache.org/0100/documentation.html)

PHASE 1.2  /  09

## Transactional consistency and idempotency

Decision: transactional outbox, persisted processing records and order-orchestrated Saga.

![Figure 7](assets/sad-07.png)

Figure 7. Transactional outbox and at-least-once delivery.

| Boundary | Protection |
| --- | --- |
| HTTP API | Idempotency key scoped to authenticated actor and operation. Reuse original result; reject inconsistent reuse. |
| Stripe | Verify webhook signatures, deduplicate provider events and reconcile canonical payment state. Stable provider idempotency keys for mutations. |
| RabbitMQ | Stable job ID, durable processing result, retry/reconcile external operations before acknowledgment. |
| Kafka | Unique normalized event ID and processing marker / projection update in one database transaction, then commit offset. |
| Smart contracts | Authorized activation, exclusive reservation settlement, atomic multi-category changes, capacity, immutable minted terms. |

### Order orchestration

Order owns persisted fiat Saga. Payment verifies provider outcome; Inventory coordinates holds; Blockchain confirms exclusive state transitions. Timely paid orders retry through grace. Confirm cancellation before reversing captured undelivered fiat; stock release independent of reversal. No DB/Stripe/chain atomic commit.

A crash after publishing but before marking an outbox item sent may cause duplicate publication. At-least-once delivery plus business-level idempotency is the target; do not claim exactly-once delivery across external systems.

PHASE 1.2  /  10

## Failure recovery and concurrency

Decision: distinguish recoverable, permanent and uncertain outcomes; correctness takes precedence over availability.

| Scenario | Required behavior |
| --- | --- |
| RPC timeout during submission | Persist known identifiers, inspect nonce/receipt/contract state; avoid blind retry or refund. Distinguish ambiguous inclusion from confirmed revert. |
| Worker crashes after fulfillment | Reconcile existing receipt and reservation status. A duplicate delivery command cannot fulfill twice. |
| Duplicate or delayed Stripe webhook | Deduplicate event; verify connected account, amount and intended order; reconcile current provider outcome. Do not trust client return URL. |
| Payment window expires | Reconcile provider; hold when uncertain/payable. Timely paid eligible through grace. Otherwise cancel on-chain; reverse if paid. |
| Event cancellation races with fiat delivery | Chain ordering decides: delivered first retains holder entitlement; otherwise cancel hold before reversing fiat. |
| Provider reversal is pending | Confirmed cancellation frees eligible stock even if reversal is pending/failed. Reconcile separately; never report refund success early. |
| Indexer restarts or reorg occurs | Resume checkpoint, correct canonical projections; mark affected records Reconciling. Never blindly re-deliver, refund, or repeat side effects. |
| Email fails | Retry independently. Purchase and event changes remain valid. |

### Concurrency and correctness invariants

**Chain.**  Atomic allocation/activation/delivery; exclusive reservation transitions; fixed caps, immutable minted terms, no overlap. Lifetime sold + minted unsold incl. holds + scheduled unminted commitments ≤ cap. Confirm burns before recovering capacity; refund burns never restore it.

**Database.**  Uniqueness for outstanding reservations per account/event/category, row-level or optimistic state transition guards, unique job/outbox/provider/event identifiers. Do not hold database locks while waiting on external networks.

**Financial operations.**  One-event order; multi-category delivery atomic. Bound recipient persists despite unlink. Captured undelivered orders reverse only after confirmed reservation cancellation; post-delivery disputes/external refunds are discrepancies, not grounds to alter ownership or entitlement.

### Separate refund domain

Design compatibility now; separate refund delivery. Voluntary reserve; deposits/withdrawals before cancellation. Cancel even if underfunded (app acknowledgment); lock up to liability, only surplus withdrawable. Current holder claims one batch + quantity atomically at original USDC price; first-come by chain order, insufficient reserve reverts.

PHASE 1.2  /  11

## Authentication and security

Decision: Spring Security, Spring Session JDBC, organizer-controlled wallet signing and restricted automation.

![Figure 8](assets/sad-08.png)

Figure 8. Account, signing-worker and wallet trust boundaries.

### Account and wallet controls

**Sessions.**  Use PostgreSQL-backed shared HTTP sessions, secure HttpOnly cookies, SameSite settings and CSRF protection. Rotate session ID after authentication, expire sessions and revoke as appropriate. Passwords use Argon2id; email verification and password recovery are required.

**Authorization.**  Immutable organizer account ID on each event. Enforce resource ownership at service and endpoint boundaries. A configured verified admin email may review/revoke verification only; no cancellation, sales suspension, ticket seizures or organizer fund access.

**Wallet proof.**  EIP-4361-style signed single-use/domain-bound proof, initially EOA, exclusive link. Reauthenticate link/unlink and app wallet replacement; require current signature and verified new link. Direct replacement only current-wallet signature; reconcile external changes before app management.

**Signer and secrets.**  Isolate administrator, automation and attestation roles/keys. Activate only organizer-committed terms. Validate typed commands; never accept arbitrary payloads/private keys. Protect secrets, private evidence and webhooks; rate-limit auth/OTP. No unilateral wallet replacement or revenue redirection.

Residual trust: compromised keys abuse bounded roles. Direct replacement bypasses app reauthentication; blockchain control is authoritative. Restrict app management if controlling wallet is unlinked; no platform recovery. Document self-custody terms and privacy notices during frontend development.

Reference: [Spring Session JDBC](https://docs.spring.io/spring-session/reference/guides/boot-jdbc.html)  •  [EIP-4361](https://eips.ethereum.org/EIPS/eip-4361)  •  [OWASP password storage](https://cheatsheetseries.owasp.org/cheatsheets/Password_Storage_Cheat_Sheet.html)  •  [OWASP session management](https://cheatsheetseries.owasp.org/cheatsheets/Session_Management_Cheat_Sheet.html)

PHASE 1.2  /  12

## Performance and scalability

Decision: performance-aware design from day one; measure on a documented workload and hardware profile.

### Query and polling strategy

| Use case | Strategy |
| --- | --- |
| Event discovery and list management | Offset pagination with stable ordering, filters and suitable indexes. Cursor can be considered if deep offsets become costly. |
| Unbounded transaction/refund histories | Cursor pagination over timestamp + deterministic ID; preserve ordering/filter semantics; reset cursor when filters change. |
| Status progress | Poll persisted status every 2s in first 10s, 5s through 30s, 10s through 60s, then 30s. Back off or pause inactive tabs, avoid overlap and stop at terminal/unviewed state. |
| Database performance | Composite indexes matched to queries, bounded pagination, no N+1, batch processing, sized connection pools and measured query plans. |

### Initial benchmark targets

| Metric | Target |
| --- | --- |
| Catalog API p95 | ≤ 300 ms |
| Transaction history API p95 | ≤ 500 ms |
| Internal checkout initiation API p95 | ≤ 500 ms, excludes provider/chain completion |
| Concurrent browsing users | 100 (document workload and request rate) |
| Contended last-ticket purchase/reservation requests | 100 simultaneous attempts |
| Oversold tickets / duplicate fulfillment | 0 / 0 |

### Comparative load tests with k6

| Scenario | API | Email workers | Kafka consumers/group |
| --- | --- | --- | --- |
| Baseline | 1 | 1 | 1 |
| API scale | 2 | 1 | 1 |
| Worker scale | 2 | 3 | 1 |
| Consumer scale | 2 | 3 | 3 |

Measure latency, throughput, error rate, resource usage and backlog/lag under repeatable seeded datasets. Use local Anvil and controlled/mock external dependencies for load tests, separate real sandbox/testnet end-to-end timings, and record achieved metrics. Initial targets are engineering goals, not measured results or production service guarantees.

PHASE 1.2  /  13

## Infrastructure, storage and CI/CD

Decision: local-first Docker Compose, one repository, optional public VPS later.

### Repository and environments

| Repository area | Purpose |
| --- | --- |
| frontend/ | React and TypeScript user interface. |
| backend/ | Java / Spring Boot modular monolith, shared artifact with role-specific configuration. |
| smart-contracts/ | Solidity, OpenZeppelin ERC-1155 and Foundry tests. |
| infrastructure/ | Docker, Nginx, Prometheus and Grafana configuration. |
| tests/load/ | k6 benchmarks and failure scenarios. |
| docs/ and .github/workflows/ | PRD, SAD, subsequent specs and architecture diagrams; CI workflows. |

### Local deployment

Docker Compose runs PostgreSQL, RabbitMQ, Kafka, API, workers, indexer, consumer groups and scheduler/outbox relay. Nginx provides reverse proxy and API load balancing. Separate service profiles allow minimal local development or full integration with observability. Use named volumes for persistent database, broker and uploaded-file data; runtime processes share only the required resources.

| Dependency | Development decision |
| --- | --- |
| Chain | Anvil for local tests; Alchemy / Arbitrum Sepolia for public integration. Test USDC only. |
| Stripe | Sandbox only; forward webhooks locally through Stripe CLI with connected-account event scope. |
| File storage | Shared persistent volume on one host, accessed via storage abstraction; public artwork and private documents have different access policies. S3 deferred. |
| Email | SMTP from a dedicated secondary email account using supported secure credentials. Test recipients only during development; mock email in automated tests. |
| Public demo | Optional single VPS after local verification. No paid VPS rental required now. No Kubernetes, Redis or microservices in initial scope. |

### GitHub Actions

Run Solidity unit/fuzz/invariant tests, Java unit/integration tests, frontend lint and tests, compilation and image builds on applicable pushes/PRs. Trigger resource-intensive load and failure tests separately. Automatic deployment is deferred until a demonstration server exists. Protect secrets and isolate test/admin infrastructure.

Reference: [Stripe webhook testing and forwarding](https://docs.stripe.com/webhooks)

PHASE 1.2  /  14

## Observability and verification

Decision: developer infrastructure using Spring Boot Actuator, Micrometer, Prometheus and Grafana.

| Component | Metrics and diagnostics |
| --- | --- |
| REST API | Request rate, p50/p95/p99 latency, errors and status classes. |
| JVM | Heap, GC, threads, CPU and process resource usage. |
| PostgreSQL | Connection pool saturation, query latency and contention. |
| RabbitMQ | Queue depth, unacknowledged deliveries, processing rate, retries, dead-letter counts. |
| Kafka | Group/partition consumer lag, processing rate, rebalances and failures. |
| Blockchain | RPC failures, transaction time-to-confirmation, indexing checkpoint/lag and reorg/reconciliation counts. |
| Payments / orders | Fulfillment duration, aging unresolved orders and reversal failures. |
| Email | Queue age, delivery success/failure and retries. |

### Logs, health and privacy

Use structured logs with request/correlation IDs, stable order and transaction identifiers to trace API, outbox, job, chain and payment transitions. Exclude private keys, credentials, OTPs, document contents and unnecessary personal data. Avoid high-cardinality IDs in metric labels. Keep health, metrics, broker management and Grafana endpoints private; these are developer operations tools.

### Verification strategy

| Layer | Evidence |
| --- | --- |
| Contract | Foundry unit/fuzz/invariant tests: commitment/activation, capacity, closure/grace, reservation exclusivity, refund/roles. |
| Backend | Unit/integration tests for modules, data constraints, Stripe mock/sandbox webhooks, broker delivery/outbox and chain RPC. |
| Frontend / end-to-end | Account/wallet flows, event verification, checkout, polling, history, owner authorization and pending/failure feedback. |
| Failure simulation | Worker crash during fulfillment, stopped/restarted Kafka consumer, duplicate/out-of-order webhook, RPC timeout, unavailable DB, concurrent purchases and reorg. |
| Performance | k6 baseline/scale comparisons, documented machine, data volume and provider/testnet separate timings. Record results and investigate bottlenecks. |

Use Grafana and broker tooling for troubleshooting rather than building a custom developer dashboard. Centralized logging and distributed tracing may be evaluated later. No measured results exist yet.

PHASE 1.2  /  15

## Acceptance gates and remaining decisions

Architecture and Phase 1.3 decisions agreed; validation and implementation still require evidence.

### Architecture acceptance gates

| Gate | Evidence required |
| --- | --- |
| Gateway feasibility | Create sandbox platform and organizer connected accounts; validate USD card checkout/direct charge, 30-minute expiry, verified scoped webhooks, idempotent reversals and status reconciliation. |
| Inventory / chain | Validate Anvil/testnet, USDC, confirmation/reorg recovery, authorized activation, capacity and exclusive hold settlement. |
| Messaging / reliability | Demonstrate durable outbox, replay, RabbitMQ redelivery, job deduplication, ordered Kafka projections and no duplicate tickets under failures. |
| Identity / security | Session/ownership, reauthentication, wallet proof, role isolation, external replacements and no platform recovery. |
| Performance / deployment | Run local Compose, measure targets on documented test workload, confirm health/metrics isolation and demonstrate comparative scaling. |
| Refund (separate) | Validate event reserve, original batch entitlement, current-holder claim, locked liability and insufficiency behavior before enabling refund views. |

### Open implementation decisions

**OPEN-01 / Business-flow validation.**  BFS v1.0 specifies lifecycle, cutoff/grace, scheduling, expiry, cancellation, wallets and 24 cases. Stripe proof of concept must validate timing, cancellation and canonical outcome handling.

**OPEN-02 / Phase 1.4.**  Define contract boundaries, capacity/activation state, authorized scheduling, immutable minted terms, cutoff/grace, exclusive reservation transitions, attestation synchronization, wallet/role protection and refund interfaces.

**OPEN-03 / Detailed design.**  Finalize schema, migration and API/event contracts, indexes, connection budgets, Kafka retention, outbox claim/order, reorg/confirmation thresholds, retry and environment configuration settings.

**OPEN-04 / Feasibility.**  Stripe sandbox account and connected-account eligibility from Indonesia remain unverified. If blocked, preserve payment adapter and local controlled tests while reassessing provider choice; mocked results do not pass the Stripe gate.

### Roadmap

1.3 Business Flows (agreed) → 1.4 Smart Contract Requirements → 2 Smart Contract Development → 3 Backend Development → 4 Frontend Development → 5 Integration and Verification. Refund implementation remains separate; marketplace/admission out of scope.

Baseline note: diagram layouts, sample queue/topic names and initial scaling settings are architecture illustrations or initial configurations. The system has not yet been implemented or tested.

ARCHITECTURE AUDIT / APPENDIX A / 01

## Audit decision follow-up

25 December 2026. Control record: PRD/SAD v1.2 and BFS v1.0 consolidate Phase 1.3.

D01–D08 remain agreed in principle; D02 is refined by the approved post-start fulfillment grace. Business behavior for EC-01–24 is captured in the BFS; technical details and tests remain pending.

| Decision / status | Outcome or remaining question |
| --- | --- |
| D01 / Agreed | Actual 30-minute provider expiry after confirmed reservation; configurable 2-min initialization timeout before reservation submission. Reconcile unknowns; no blind release. |
| D02 / Refined | Event start stops new sales; full 30-min payment window ends by start. Timely paid fulfillment permitted before start + 15 min unless cancelled. |
| D03 / Agreed | ACTIVE becomes FULFILLED or CANCELLED exclusively. Confirm cancellation before freeing stock and reversing paid undelivered fiat; reversal status is independent. Retry recoverable failures; reconcile uncertainty. |
| D04 / Agreed | Use operation-specific confirmations; provisional UI inclusion is not financial finality. Define thresholds and reorg policy. |
| D05 / Agreed | Refund is a separate development domain, not necessarily a separate contract. Preserve original batch price, sold quantity, cancellation and entitlement; finalize interfaces in Phase 1.4. |
| D06 / Agreed | Validate Stripe Connect sandbox and connected-account configuration with narrow proof of concept before full payment integration. |
| D07 / Agreed | Organizer owns chain operations, direct wallet replacement signed by current wallet; app additionally reauthenticates and verifies link. Restricted worker activation; no platform recovery. |
| D08 / Agreed | One pending request, retain existing catalog/warning until matching confirmed attestation and signed date update where required. Reverification allowed. |

### Change control

Revised scheduled activation, closure, verification lifecycle, payment/grace, cancellation/refunds and wallet operation rules. Stack, sandbox-only use and product boundaries are unchanged.

ARCHITECTURE AUDIT / APPENDIX A / 02

## Edge-case register: inventory and payment

Business behavior aligned to Phase 1.3; technical implementation and test evidence pending.

### Inventory and event lifecycle

| ID / scenario | Business behavior |
| --- | --- |
| EC-01 / Last ticket contention | Allocate on-chain atomically; no oversell across USDC purchase and fiat reservation. |
| EC-02 / Burn worker offline | Reject expired/closed new sales despite offline worker; retry burn and count recovered capacity only after confirmation. |
| EC-03 / Event cancellation with unsold stock | Cancel unminted schedules and burn eligible stock. Reconcile held orders, cancel on-chain, then independently reverse captured undelivered fiat. |
| EC-04 / Event date conflicts with batches | Reject reschedule after original start or conflicts with committed schedules/holds; validate again at execution. |
| EC-05 / Cancellation after completion | Ended is informational; organizer may cancel even after ending. Cancellation irreversible; no reopening. |
| EC-06 / Stale checkout quote | Reject stale quote; require reconfirmation, no automatic substitution or reduction. |
| EC-07 / Sold tickets returned to custody | Reject unsolicited custody transfers; never return delivered/refunded tokens to saleable supply. |

### Fiat payment and fulfillment

| ID / scenario | Business behavior |
| --- | --- |
| EC-08 / Browser closed | Background payment, reservation and fulfillment reconciliation continues. |
| EC-09 / Card authentication failure | Hold while the existing session remains payable, until authoritative terminal outcome. |
| EC-10 / Session response lost | Locate/reconcile the existing Checkout Session and payment; do not create competing payable sessions. |
| EC-11 / Organizer eligibility changes | Disable new fiat, keep USDC; expire/reconcile unpaid sessions and fulfill already paid eligible orders. |
| EC-12 / Multi-category delivery failure | Deliver all units atomically or revert all; no partial completed order. |
| EC-13 / Post-delivery card dispute | Record post-delivery dispute as organizer financial discrepancy without changing holder entitlement; no dispute UI. |
| EC-14 / External organizer Stripe refund | Record external refund discrepancy, no asset invalidation or entitlement change. |

ARCHITECTURE AUDIT / APPENDIX A / 03

## Edge-case register: identity and recovery

Business behavior aligned to Phase 1.3. Recovery algorithms and thresholds remain technical gates.

### Wallets and authorization

| ID / scenario | Business behavior |
| --- | --- |
| EC-15 / Recipient unlinks during fulfillment | Allow reauthenticated unlink with warning; bound recipient persists, fiat history stays with original account. |
| EC-16 / Concurrent wallet linking | Enforce exclusive active association with database uniqueness; reject the losing request safely. |
| EC-17 / Organizer wallet replacement race | Current-wallet-signed replacement, app reauth/link checks. Chain ordering determines authority/revenue; reconcile external changes. |
| EC-18 / Organizer loses wallet access | No platform recovery; warning required; account recovery cannot restore chain authority. |
| EC-19 / Recipient rejects ERC-1155 transfer | Atomic revert; no substitute recipient. Retry recoverable failures; cancel hold before reversal upon permanent failure. |

### Messaging and indexing

| ID / scenario | Business behavior / technical test |
| --- | --- |
| EC-20 / Consumer crash before offset commit | Reprocess safely through durable idempotency markers and atomic projection updates. |
| EC-21 / Worker crash after chain broadcast | Persist signed transaction identity and nonce before broadcast; recover without blindly submitting a new transaction. |
| EC-22 / Indexed block reorganized | Mark affected activity Reconciling, correct projections and reconcile dependent actions. No blind retry/refund; finalize deep-reorg policy. |
| EC-23 / Replay causes duplicate emails | Rebuild projections without replaying external side effects; persist notification deduplication. |
| EC-24 / Anonymous purchase reverts | Record only known submitted hashes; no receipt for unsubmitted wallet rejection, no inference from absent logs. |

### Implementation gates

BFS test register links all 24 cases. Freeze contract roles, activation/capacity, grace, attestation and refund interfaces in Phase 1.4; validate Stripe, confirmation, reorg and messaging before integrated delivery.
