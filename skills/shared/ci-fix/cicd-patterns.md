---
name: CI/CD
description: GitHub Actions CI/CD pipeline monitoring, troubleshooting, and deployment for backend (ECS Fargate) and frontend (AWS Amplify)
activation: Checking CI/CD status, fixing pipeline failures, deploying to environments, or running E2E tests in CI
---

# CI/CD

Monitoring, troubleshooting and deployment of GitHub Actions pipelines.

## Commands

- `/ci-fix` - check the CI status of the backend and frontend, and fix failures
- `/e2e-fix` - check the CI status of the E2E tests (Playwright), and fix failures (only in repositories that have that skill)
- `/deploy` - run a deployment (only in repositories that have that skill)

## Workflows

| Workflow | File | Trigger | Contents |
|-------------|---------|---------|------|
| CI Backend | `ci-backend.yml` | PR (backend/**) | ruff format/check, mypy, pytest |
| CI Frontend | `ci-frontend.yml` | PR (frontend/**) | type-check, format:check, lint, Playwright |
| CD Backend | `cd-backend.yml` | push main/release/develop | Docker build → ECR push → ECS deploy |
| CD Frontend | `cd-frontend.yml` | push release/** | Amplify deployment |
| E2E | `e2e.yml` | PR, workflow_dispatch | Playwright E2E against live environment |

## Environment Detection

| Branch | Environment |
|---------|------|
| `main` | prod |
| `release/*` | stg |
| `develop` | dev |

## Infrastructure

- **Backend**: ECS Fargate (Docker, Python 3.12, FastAPI)
- **Frontend**: AWS Amplify (Next.js)
- **Registry**: Amazon ECR
- **Auth**: GitHub OIDC → AWS IAM
- **Secrets**: AWS SSM Parameter Store + KMS
- **Monitoring**: CloudWatch
