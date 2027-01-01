---
name: Testing
description: TDD workflow, unit/integration/E2E testing patterns, eval-driven development, and coverage verification
activation: Writing tests, implementing features with TDD, running E2E tests, or evaluating AI-driven development
---

# Testing

TDD workflow, test patterns, E2E tests, eval-driven development.

## Commands

- `/tdd` - TDD workflow (RED→GREEN→REFACTOR)
- `/test-coverage` - analyze coverage and generate the missing tests
- `/playwright` - generate and run Playwright E2E tests (only in repositories that have a frontend)
- `/eval-driven` - eval-driven development (define, check, report)

## TDD Workflow

### Core Principles

1. **Tests BEFORE Code** - always write the tests first
2. **Coverage 80%+** - unit + integration + E2E
3. **Test Behavior, Not Implementation** - the user's point of view

### Cycle

1. Write failing test (RED)
2. Write minimal code to pass (GREEN)
3. Refactor while tests stay green (REFACTOR)
4. Verify coverage

## Unit Tests (Jest/Vitest)

```typescript
import { render, screen, fireEvent } from '@testing-library/react'

describe('Button', () => {
  it('calls onClick when clicked', () => {
    const handleClick = jest.fn()
    render(<Button onClick={handleClick}>Click</Button>)
    fireEvent.click(screen.getByRole('button'))
    expect(handleClick).toHaveBeenCalledTimes(1)
  })
})
```

## Integration Tests (API)

```typescript
describe('GET /api/markets', () => {
  it('returns markets successfully', async () => {
    const request = new NextRequest('http://localhost/api/markets')
    const response = await GET(request)
    const data = await response.json()
    expect(response.status).toBe(200)
    expect(data.success).toBe(true)
  })

  it('validates query parameters', async () => {
    const request = new NextRequest('http://localhost/api/markets?limit=invalid')
    const response = await GET(request)
    expect(response.status).toBe(400)
  })
})
```

## E2E Tests (Playwright)

In a repository with no frontend, write the same flow as a pytest end-to-end test.

```typescript
import { test, expect } from '@playwright/test'

test('user can search markets', async ({ page }) => {
  await page.goto('/')
  await page.fill('input[placeholder="Search"]', 'election')
  await page.waitForTimeout(600)
  const results = page.locator('[data-testid="market-card"]')
  await expect(results.first()).toContainText('election', { ignoreCase: true })
})
```

### E2E Capabilities

- Run cross-browser tests
- Capture screenshots, videos and traces
- Detect and quarantine flaky tests
- Integrate with the CI/CD pipeline

## Mocking

```typescript
// Supabase
jest.mock('@/lib/supabase', () => ({
  supabase: {
    from: jest.fn(() => ({
      select: jest.fn(() => ({
        eq: jest.fn(() => Promise.resolve({ data: [{ id: 1 }], error: null }))
      }))
    }))
  }
}))

// External API
jest.mock('@/lib/openai', () => ({
  generateEmbedding: jest.fn(() => Promise.resolve(new Array(1536).fill(0.1)))
}))
```

## Coverage

```bash
npm run test:coverage
# or
pytest --cov=src --cov-fail-under=80
```

| Code Type | Target |
|-----------|--------|
| Critical business logic | 100% |
| Public APIs | 90%+ |
| General code | 80%+ |
| Generated code | Exclude |

## Test Organization

```
src/
  components/Button/
    Button.tsx
    Button.test.tsx
  app/api/markets/
    route.ts
    route.test.ts
e2e/
  markets.spec.ts
  auth.spec.ts
```

## Eval-Driven Development (EDD)

Evals = unit tests for AI development.

### Eval Types

- **Capability** - whether a new feature works correctly
- **Regression** - whether existing features are not broken

### Grader Types

- **Code-based** - automatic judgment (assert, schema validation)
- **Model-based** - quality evaluation by an LLM
- **Human** - evaluation by a human

### Metrics

- `pass@k` - probability of succeeding at least once in k attempts
- `pass^k` - probability of succeeding in all k attempts (reliability metric)

## Common Mistakes

- Testing implementation details → test user-visible behavior
- Brittle selectors (`.css-xyz`) → semantic selectors (`[data-testid]`)
- Test interdependency → each test sets up own data
- `assert True` → meaningful assertions
- `sleep()` in tests → use mocks/waitFor

## Best Practices

1. Write tests first (TDD)
2. One assert per test
3. Descriptive test names: `test_<function>_<scenario>_<expected>`
4. AAA pattern (Arrange-Act-Assert)
5. Mock external dependencies
6. Test edge cases (null, empty, boundary)
7. Test error paths
8. Keep tests fast (< 50ms each)
9. No shared mutable state
10. Review coverage reports
