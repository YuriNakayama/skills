---
name: Dev Tools
description: Verification, checkpoints, refactoring, documentation management, strategic compaction, and project setup utilities
activation: Running verification checks, managing checkpoints, cleaning dead code, updating docs, or configuring project tooling
---

# Dev Tools

A set of development utilities. Verification, checkpoints, refactoring, documentation management, compaction, project setup.

## Commands

- `/verify` - comprehensive verification of the codebase (build→types→lint→tests→security→git status)
- `/checkpoint` - create, compare and manage checkpoints
- `/remove-unused` - detect dead code and delete it safely
- `/update-codemaps` - analyze the codebase structure and update the architecture documentation
- `/update-docs` - sync documentation from the source of truth

## Verification

### Phases (in order)

1. **Build** - check that it compiles
2. **Type Check** - type check (tsc / mypy)
3. **Lint** - lint (ESLint / ruff)
4. **Test Suite** - run the tests
5. **Security Scan** - security check
6. **Diff Review** - review the diff of the changes

### Modes

- `quick` - build + types only
- `full` - all checks
- `pre-commit` - verification before a commit
- `pre-pr` - full verification before a PR

## Checkpoints

```bash
/checkpoint create <name>    # create a checkpoint
/checkpoint verify <name>    # compare with the current state
/checkpoint list             # list
/checkpoint clear            # clear
```

## Refactoring

Dead code analysis tools:
- `knip` - unused exports/dependencies
- `depcheck` - unused packages
- `ts-prune` - unused TypeScript exports

Run the test suite before and after the deletion to verify that it is safe.

## Documentation Management

- `/update-codemaps` - generate architecture documentation in `docs/codemaps/`
  - Require approval when the diff of the changes exceeds 30%
  - Add a freshness timestamp
- `/update-docs` - sync documentation from `package.json` scripts and `.env.example`
  - Detect documentation that is 90 or more days old

## Strategic Compaction

To use the context window efficiently, manual compaction at logical breakpoints is recommended:
- After the planning phase is complete
- After a debugging session is complete
- After large file changes
- When switching phases

## Project Setup

Package manager detection priority:
1. Environment variable
2. Project settings
3. package.json
4. Lockfile
5. Global settings
6. Fallback (npm)
