# Healthcare Cloud Platform on AWS

A secure, highly available infrastructure for a fictional healthcare SaaS (patient registration,
appointments, document uploads, reminders and reports), built entirely with **Terraform** and
deployed through **GitHub Actions**.

> All patient data in this project is synthetic. No real medical records are used.

## Architecture

See the full design in [`docs/architecture`](docs/architecture):

1. [Requirements, constraints and assumptions](docs/architecture/01-requirements-and-assumptions.md)
2. [Target architecture](docs/architecture/02-target-architecture.md)
3. [Network architecture](docs/architecture/03-network-architecture.md)
4. [Data flows](docs/architecture/04-data-flows.md)
5. [Security and trust boundaries](docs/architecture/05-security-and-trust-boundaries.md)

Key decisions: [ADR-001 Compute platform](docs/decisions/ADR-001-compute-platform.md) ·
[ADR-002 Lambda VPC connectivity](docs/decisions/ADR-002-lambda-vpc-connectivity.md)

| Layer | Service |
|---|---|
| Compute | Amazon ECS on Fargate + Application Load Balancer ([ADR-001](docs/decisions/ADR-001-compute-platform.md)) |
| API | Python / FastAPI in Docker |
| Database | Amazon RDS for PostgreSQL (encrypted, automated backups, PITR, Multi-AZ toggle) |
| Storage | Amazon S3 (private, versioned, encrypted, presigned uploads) + CloudFront |
| Serverless | AWS Lambda + EventBridge Scheduler + SQS dead-letter queues |
| Email | Amazon SES (SPF, DKIM, DMARC, bounce and complaint handling) |
| Security | IAM least privilege, KMS, Secrets Manager, security groups, WAF |
| IaC | Terraform with S3 remote state and native locking |
| CI/CD | GitHub Actions with OIDC (no stored AWS keys), staging → approval → production |
| Observability | CloudWatch logs, metrics, alarms and dashboards |

## Repository layout

```
infra/
  bootstrap/        # one-time: remote state bucket + budget guardrail
  modules/          # reusable Terraform modules (network, database, storage, ...)
  envs/             # dev / staging / prod root configurations
app/                # FastAPI application + Dockerfile
lambdas/            # reminder, reporting and document-processing functions
docs/
  decisions/        # Architecture Decision Records
  runbooks/         # backup/restore, rollback, incident procedures
.github/workflows/  # CI/CD pipelines
```

## Progress

- [x] Phase 0: Account security, budget guardrail, Terraform remote state
- [x] Phase 1: Architecture, network and data-flow design
- [ ] Phase 2: Network and core Terraform
- [ ] Phase 3: RDS, S3 and CloudFront
- [ ] Phase 4: Containerised API on ECS Fargate
- [ ] Phase 5: Lambda automation
- [ ] Phase 6: SES transactional email
- [ ] Phase 7: CI/CD pipelines and rollback
- [ ] Phase 8: Cost report and lessons learned

## Cost management

Built to run under **USD 25/month**. Only the dev environment runs routinely and it is destroyed between
working sessions; staging and production are created on demand for demonstrations. See
[ADR-001](docs/decisions/ADR-001-compute-platform.md) for the trade-offs.
