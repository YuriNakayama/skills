---
name: Orchestration
description: Agent orchestration, implementation planning, and iterative context retrieval for multi-agent workflows
activation: Complex features, multi-step tasks, agent coordination, or implementation planning
---

# Orchestration

Agent orchestration, implementation planning, multi-agent workflows.

## Commands

- `/plan` - organize requirements, assess risks, and create a step-by-step implementation plan
- `/orchestrate` - run sequential and parallel workflows of multiple agents

## Workflow Types

- `feature` - implement a new feature
- `bugfix` - fix a bug
- `refactor` - refactoring
- `security` - security audit
- `custom` - custom workflow

## Iterative Retrieval Pattern

A pattern that solves the "context problem" in multi-agent workflows.

### Problem

Subagents are started with limited context:
- They do not know which files contain the relevant code
- They do not know the patterns of the codebase
- They do not know the project terminology

### Solution: 4-phase loop

```
DISPATCH → EVALUATE → REFINE → LOOP (at most 3 cycles)
```

1. **DISPATCH** - retrieve context with an initial query
2. **EVALUATE** - evaluate the relevance of the retrieved information
3. **REFINE** - identify the missing information and improve the search
4. **LOOP** - repeat until enough context has been obtained (at most 3 times)

### Best practices

- Make the first query broad
- Increase the specificity in each cycle
- If it does not converge in 3 cycles, ask a human
- Collect the retrieved information in the handoff document
