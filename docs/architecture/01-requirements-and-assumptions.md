# 1. Requirements, Constraints and Assumptions

> Replaces the "current-state assessment" in the original brief: the client is a new start-up with no existing
> infrastructure, so this document records what the platform must do and the conditions it is built under.

## 1.1 Business scenario

A healthcare technology start-up offers a multi-tenant platform where hospitals can register patients,
schedule appointments, upload medical documents, manage patient records, receive appointment reminders and
generate activity reports.

**All patient data is synthetic.** No real medical records are used at any stage.

## 1.2 Functional requirements

| ID | Requirement | Delivered by |
|---|---|---|
| FR-1 | Register and manage patient records | FastAPI service + RDS PostgreSQL |
| FR-2 | Create, reschedule and cancel appointments | FastAPI service + RDS PostgreSQL |
| FR-3 | Upload and download medical documents securely | S3 presigned URLs |
| FR-4 | Validate uploaded documents (type, size) | Document-processor Lambda |
| FR-5 | Send appointment confirmations and reminders | Reminder Lambdas + Amazon SES |
| FR-6 | Send account verification and password-reset emails | API + Amazon SES |
| FR-7 | Produce scheduled patient-activity reports | Report Lambda → S3 |

## 1.3 Non-functional requirements

| Area | Target | How it is met |
|---|---|---|
| Availability (prod) | 99.9% | Two Availability Zones; ALB health checks; ECS service replaces failed tasks; RDS Multi-AZ |
| Recovery point objective (RPO) | ≤ 5 minutes | RDS automated backups with point-in-time recovery; S3 versioning |
| Recovery time objective (RTO) | ≤ 1 hour | Infrastructure rebuilt from Terraform; documented restore runbook (Phase 3) |
| Security | Encryption in transit and at rest; least privilege | TLS, KMS, private subnets for data, scoped IAM roles, WAF |
| Auditability | All API and infrastructure changes traceable | CloudTrail, CloudWatch Logs, Git history, CI/CD logs |
| Reproducibility | Every environment rebuilt from code | Terraform modules + per-environment configuration |
| Observability | Failures alert within 5 minutes | CloudWatch alarms on ALB 5xx, ECS, RDS, Lambda errors, DLQ depth |

## 1.4 Data classification

| Data | Classification | Treatment |
|---|---|---|
| Patient demographics, appointments | Sensitive (treated as health data) | Private DB subnets, KMS encryption, TLS only, access logged |
| Medical documents | Sensitive | Private S3 bucket, customer-managed KMS key, short-lived presigned URLs |
| Reports | Sensitive | Private S3 bucket, KMS encryption, lifecycle expiry |
| Application logs | Internal | No patient identifiers in log messages; 30-day retention in dev |

Synthetic data is handled **as if it were real**, so the controls would carry over to a production system
subject to regulations such as the Nigeria Data Protection Act 2023, GDPR or HIPAA.

## 1.5 Constraints

| Constraint | Impact on design |
|---|---|
| Budget: USD 20–30 per month | Dev runs only during working sessions (`terraform destroy` afterwards); staging and prod created only for demonstrations; no NAT Gateways in dev |
| AWS App Runner closed to new customers (April 2026) | ECS Fargate + ALB instead ([ADR-001](../decisions/ADR-001-compute-platform.md)) |
| No custom domain until Phase 6 | HTTPS served on the CloudFront default domain; SES limited to verified addresses until a domain is bought |
| Single engineer | Managed services preferred over self-managed ones |
| Region `eu-west-1` (Ireland) | Supports every service used; lower latency to West Africa than US regions |

## 1.6 Assumptions

1. Each hospital is a tenant identified by a `hospital_id`; tenants share one database with row-level separation.
2. Traffic is low (demonstration scale), so the smallest instance sizes are adequate.
3. Authentication is handled by the application (JWT) for this project; Amazon Cognito is noted as the production option.
4. The SES account stays in the sandbox unless production access is requested in Phase 6.

## 1.7 Out of scope

- Real patient data, clinical decision support and integration with real hospital systems (HL7/FHIR).
- A full front-end application: the API and its interactive documentation (Swagger UI) are the user interface.
- Formal compliance certification.
