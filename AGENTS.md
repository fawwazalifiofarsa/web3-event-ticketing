# Engineering rules

## Scope and development

- Follow the [approved Markdown specifications](README.md#documentation). Apply the SCTS Phase 1.4 supersession register where earlier decisions conflict. Report contradictions, gaps and unresolved decisions before implementing affected functionality.
- Justify and obtain approval for new technologies, dependencies, features or architectural patterns.
- Define expected behavior and acceptance criteria first. Use test-driven development in small steps. Verify each feature before starting the next. Add fuzz and invariant tests as the relevant behavior becomes available.
- Prioritize correctness, security, maintainability and gas efficiency. Prefer established OpenZeppelin implementations where appropriate.
- The owner leads engineering and has final approval over product direction, requirements, architecture, business rules, technical trade-offs, technology choices and scope.
- AI agents assist with requirements refinement, implementation, testing, debugging, review and routine engineering. They may implement smart contract and application business logic within explicitly approved scope.
- Present meaningful trade-offs and unresolved decisions before implementing affected functionality. Make routine decisions autonomously within the specifications. Avoid unnecessary complexity and features. Explain important decisions and their consequences in the completion report.

## Solidity documentation

- Use `/** ... */` for NatSpec and `//` for implementation comments. Document contracts, interfaces, libraries, constructors, functions (including internal and private), modifiers, errors, events, structs, enums, constants, immutables and public state variables. Explain private state where useful.
- Keep NatSpec current and concise. Cover parameters, returns, units, permissions and assumptions where relevant. Use `@inheritdoc` for unchanged inherited behavior where applicable. Prefer descriptive test names and document mock limitations, complex helpers, fuzz assumptions and invariants where useful.

## Verification and maintenance

- After each source change, run Prettier on changed files only. Use Prettier for Solidity. Add prettier-plugin-java when Java development begins. Keep the npm lockfile with dependency changes.
- Run `npm run format:check` and relevant builds and tests before completion. Avoid unrelated formatting changes. Report only results supported by actual checks.
- Keep the root README as the sole documentation index. Update foundational documents only for explicitly approved material changes to requirements, architecture, business rules or scope. Obtain approval before changing established requirements.
- Track progress in Git and task tracking, even where older specifications suggest otherwise. Do not update specifications for routine implementation, testing, fixes or refactoring. Avoid task logs, summaries, TODO files, changelogs and duplicate documentation.
- Never commit credentials, private keys or environment secrets. Avoid unnecessary privileged operations and security bypasses.

## Git workflow

- Keep `main` stable and verified. Use `feat/<description>`, `fix/<description>` or `chore/<description>` for changes.
- Review the diff and new files before staging. Exclude unrelated user changes and sensitive information. Check the staged diff before committing.
- Use Conventional Commits for focused, complete changes. Verify formatting, builds and relevant tests before committing. Never commit incomplete or failing work.
- Obtain explicit user approval before pushing, force-pushing, merging branches or opening pull requests.
