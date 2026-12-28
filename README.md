# Blockchain event ticketing

Fiat checkout and wallet purchases can compete for the same inventory. This project aims to give buyers verifiable ERC-1155 ticket ownership while keeping reservations, payments and on-chain supply consistent.

The objectives are to enforce event and category capacity, support USDC and fiat purchases, and make event verification and cancellation refunds traceable.

## Repository

- [smart-contract/](smart-contract/) contains the Foundry workspace, pinned Git submodules, an empty contract stub and a dependency smoke test.
- [backend/](backend/) and [frontend/](frontend/) are placeholders.
- [docs/](docs/) contains the specifications, [original Word files](docs/source/) and [diagrams](docs/assets/).

## Documentation

| Reference                 | Use                                                                   |
| ------------------------- | --------------------------------------------------------------------- |
| [PRD v1.2](docs/PRD.md)   | Product scope, requirements and acceptance criteria                   |
| [SAD v1.2](docs/SAD.md)   | System architecture, infrastructure and integration boundaries        |
| [BFS v1.0](docs/BFS.md)   | Business workflows, exceptions and edge cases                         |
| [SCTS v1.0](docs/SCTS.md) | Primary reference for smart contract requirements, design and testing |

Phase 1.4 decisions in the [SCTS supersession register](docs/SCTS.md#decision-precedence-and-remaining-gates) take precedence over conflicting earlier decisions. Page numbers refer to the Word originals.

## Approved stack

- **Contracts** — Solidity 0.8.37, OpenZeppelin Contracts 5.6.1, Foundry and forge-std 1.17.0. Anvil for local testing and Arbitrum Sepolia for testnet integration.
- **Planned application** — React and TypeScript, Java and Spring Boot modular monolith, Web3j, Alchemy RPC, PostgreSQL, RabbitMQ and Apache Kafka. Stripe Connect is the preferred fiat sandbox.
- **Planned operations** — Docker Compose, Nginx, Spring Boot Actuator, Micrometer, Prometheus and Grafana.

## Local development

CI uses Node.js 24.24.0 with npm and Foundry 1.8.4 for pushes and pull requests targeting `main`. From the repository root, initialize the pinned libraries under `smart-contract/lib/` and run the checks below. Repeat the submodule update whenever a dependency revision changes. Forge downloads the pinned compiler on first use if needed.

```sh
git submodule update --init --recursive
npm ci
npm run format:check
cd smart-contract
forge build
forge test
```

Use `npm run format` from the root for all applicable files or `npx prettier --write <path>` for targeted changes. VS Code format-on-save uses the Prettier extension.

The owner implements contracts manually. Define acceptance criteria, write tests and verify one small behavior at a time. See the [engineering rules](AGENTS.md).
