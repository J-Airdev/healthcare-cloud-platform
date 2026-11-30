# 5. Security and Trust Boundaries

## 5.1 Trust zones

A trust boundary is any point where data moves between parts of the system that trust each other differently.
Every crossing is authenticated, encrypted, or both.

```mermaid
flowchart LR
    subgraph z0["Zone 0 — Untrusted: internet"]
        user([Users and attackers])
    end

    subgraph z1["Zone 1 — AWS edge"]
        cf[CloudFront + WAF]
    end

    subgraph z2["Zone 2 — Public subnets"]
        alb[ALB]
    end

    subgraph z3["Zone 3 — Application"]
        ecs[ECS API]
        lam[VPC Lambdas]
    end

    subgraph z4["Zone 4 — Data: most trusted"]
        rds[(RDS)]
        s3[(S3 documents and reports)]
    end

    subgraph z5["Control plane"]
        iam[IAM / Identity Center]
        gh[GitHub Actions via OIDC]
    end

    user -- "B1: HTTPS + JWT" --> cf
    cf -- "B2: prefix list + secret header" --> alb
    alb -- "B3: security group" --> ecs
    ecs -- "B4: TLS + DB credentials" --> rds
    lam -- "B4: TLS + IAM auth token" --> rds
    user -- "B5: presigned URL, 5 min" --> s3
    gh -- "B6: short-lived role" --> iam
```

## 5.2 Controls at each boundary

| Boundary | Threat | Controls |
|---|---|---|
| B1 Internet → edge | Exploit attempts, bots, eavesdropping | TLS 1.2+; WAF managed rules (OWASP top 10, known bad inputs); rate limiting; JWT authentication |
| B2 Edge → ALB | Bypassing CloudFront and WAF by calling the ALB directly | ALB security group allows only CloudFront's prefix list; listener rule requires secret header |
| B3 ALB → app | Direct access to containers | `app-sg` accepts traffic only from `alb-sg` |
| B4 App → data | Credential theft, lateral movement | DB in private subnets with no internet route; `db-sg` allows only app and Lambda groups; TLS enforced (`rds.force_ssl = 1`); credentials in Secrets Manager or IAM tokens |
| B5 Users → S3 | Public exposure of documents | Block Public Access on; bucket policy denies non-TLS; uploads and downloads only through 5-minute presigned URLs |
| B6 CI/CD → AWS | Leaked deployment keys | GitHub OIDC with roles limited to the repository and branch; separate roles per environment |

## 5.3 Encryption

| Data | In transit | At rest |
|---|---|---|
| User ↔ CloudFront | TLS (CloudFront default certificate) | — |
| CloudFront ↔ ALB | HTTP in dev (see network doc §3.7); TLS once a domain exists | — |
| App ↔ RDS | TLS enforced by parameter group | KMS (customer-managed key) |
| Documents and reports | TLS (bucket policy denies non-TLS) | SSE-KMS with S3 Bucket Keys (fewer KMS calls, lower cost) |
| Secrets | TLS | KMS |
| Logs | TLS | CloudWatch Logs encryption |
| Terraform state | TLS (bucket policy) | SSE-S3 |

## 5.4 Identities and permissions

| Identity | Used by | Allowed to |
|---|---|---|
| Identity Center admin | Engineer | Administer the account (MFA, 8-hour sessions) |
| `ecs-task-execution-role` | ECS agent | Pull images from ECR; write logs; read the DB secret at task start |
| `ecs-task-role` | API code | Create presigned URLs for the documents bucket only; send email via SES |
| `lambda-reminder-scanner-role` | Lambda | `rds-db:connect` as one DB user; send to the notification queue |
| `lambda-notifier-role` | Lambda | Read from the notification queue; `ses:SendEmail` from one identity |
| `lambda-report-role` | Lambda | `rds-db:connect` as a read-only DB user; write to the reports bucket |
| `lambda-document-processor-role` | Lambda | Read, copy, tag and delete objects in the documents bucket only |
| `github-deploy-<env>-role` | GitHub Actions | Push to ECR; update ECS services; run Terraform for that environment |

Every role is limited to named resources (specific ARNs), never `*` on data stores.
Each Lambda has its own role, so a compromised function cannot use another function's permissions.

## 5.5 Threat model summary (STRIDE)

| Threat type | Example | Main mitigation |
|---|---|---|
| **S**poofing | Stolen user login | JWT with expiry; password hashing; Cognito + MFA in production |
| **T**ampering | Altering a document after upload | S3 versioning; validation Lambda; IAM limits who can write |
| **R**epudiation | "I never changed that record" | Audit columns (`created_by`, `updated_at`); CloudTrail; structured logs |
| **I**nformation disclosure | Patient data leak | Private subnets; encryption; presigned URLs; no patient data in logs |
| **D**enial of service | Request flood | WAF rate limits; CloudFront absorbs traffic; ECS auto scaling (prod) |
| **E**levation of privilege | API container gains admin rights | Least-privilege task role; non-root container user; no long-lived keys |

## 5.6 Detection and response

- **CloudTrail** records every AWS API call (management events, free tier).
- **CloudWatch alarms** on ALB 5xx rate, unhealthy targets, RDS CPU and storage, Lambda errors, and DLQ depth,
  notifying by email through SNS.
- **ECR image scanning** reports known vulnerabilities in container images.
- Optional in prod: **GuardDuty** (threat detection) and **GuardDuty Malware Protection for S3** to scan uploaded documents.
