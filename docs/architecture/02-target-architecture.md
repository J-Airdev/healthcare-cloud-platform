# 2. Target Architecture

## 2.1 Overview

```mermaid
flowchart LR
    user([Hospital staff<br/>browser / API client])

    subgraph edge["AWS edge"]
        waf[AWS WAF]
        cf[CloudFront<br/>HTTPS]
    end

    subgraph vpc["VPC — eu-west-1, two Availability Zones"]
        alb[Application<br/>Load Balancer]
        ecs[ECS Fargate<br/>FastAPI service]
        rds[(RDS PostgreSQL<br/>Multi-AZ in prod)]
        lscan[Lambda<br/>reminder-scanner]
        lrep[Lambda<br/>report-generator]
        s3ep[S3 gateway<br/>endpoint]
    end

    subgraph regional["Regional services"]
        docs[(S3<br/>documents)]
        reports[(S3<br/>reports)]
        sm[Secrets Manager]
        kms[KMS]
        sched[EventBridge<br/>Scheduler]
        sqs[SQS<br/>notification queue]
        dlq[SQS<br/>dead-letter queue]
        lnot[Lambda<br/>notifier]
        ldoc[Lambda<br/>document-processor]
        ses[Amazon SES]
        cw[CloudWatch<br/>logs, metrics, alarms]
    end

    user -->|HTTPS| cf
    waf -.protects.- cf
    cf -->|origin request| alb
    alb --> ecs
    ecs -->|SQL over TLS| rds
    ecs -->|read DB password| sm
    ecs -->|presigned URLs| docs
    ecs -->|verification and reset emails| ses
    user -->|upload / download<br/>via presigned URL| docs

    docs -->|ObjectCreated event| ldoc
    sched -->|every 15 min| lscan
    sched -->|daily| lrep
    lscan -->|IAM DB auth| rds
    lscan -->|on-success destination| sqs
    sqs --> lnot
    sqs -.failed messages.-> dlq
    lnot --> ses
    lrep -->|IAM DB auth| rds
    lrep --> s3ep --> reports

    kms -.encrypts.- docs
    kms -.encrypts.- rds
    kms -.encrypts.- reports
```

## 2.2 Components

| Component | Service | Purpose | Key settings |
|---|---|---|---|
| Edge | CloudFront | Single HTTPS entry point on the default `*.cloudfront.net` domain | Caching disabled for the API; forwards a secret origin header |
| Edge security | AWS WAF | Blocks common exploits and abusive clients | AWS managed rule groups + rate limiting; enabled in staging/prod |
| Load balancing | Application Load Balancer | Spreads traffic across tasks in two AZs; health checks | Accepts traffic only from CloudFront |
| Compute | ECS on Fargate | Runs the containerised FastAPI API | Rolling deploys; minimum 2 tasks in prod, 1 in dev |
| Database | RDS for PostgreSQL | Patients, appointments, users | Encrypted, automated backups, PITR, Multi-AZ toggle, IAM authentication enabled |
| Documents | S3 | Medical document storage | Private, versioned, SSE-KMS, lifecycle to cheaper tiers |
| Reports | S3 | Generated activity reports | Private, SSE-KMS, expire after 90 days |
| Secrets | Secrets Manager | Database credentials for the API | RDS-managed master secret with rotation |
| Keys | KMS | Encryption keys for data stores | Customer-managed key, rotation enabled |
| Scheduling | EventBridge Scheduler | Triggers reminder and report jobs | Retry policy + DLQ |
| Messaging | SQS | Decouples finding reminders from sending them | Dead-letter queue after 3 failed attempts |
| Functions | Lambda (×4) | Reminder scanning, notification sending, reporting, document validation | Python 3.13; alarms on errors and throttles |
| Email | Amazon SES | Transactional email | SPF, DKIM, DMARC; bounce and complaint handling (Phase 6) |
| Observability | CloudWatch | Logs, metrics, dashboards, alarms | Alarms notify by email through SNS |
| Image registry | ECR | Stores application container images | Image scanning on push; keep last 10 images |

## 2.3 Environments

| | Dev | Staging | Prod |
|---|---|---|---|
| Purpose | Daily building and testing | Pre-release checks by the pipeline | Demonstration of the production design |
| Runs | Only during working sessions | On demand | On demand, for screenshots and demos |
| ECS tasks | 1 | 1 | 2 (one per AZ) |
| RDS | Single-AZ `db.t4g.micro` | Single-AZ | **Multi-AZ** |
| App subnets | Public, locked to the ALB | Private + NAT | Private + NAT |
| WAF | Off | On | On |
| Deletion protection | Off | Off | On |

Every difference is a Terraform variable, so all three environments come from the **same modules**.

## 2.4 Indicative dev cost

Approximate on-demand prices for `eu-west-1`, to be confirmed in the AWS Pricing Calculator:

| Item | Per hour running |
|---|---|
| ALB | ≈ USD 0.025 + traffic |
| Fargate task (0.25 vCPU, 0.5 GB) | ≈ USD 0.012 |
| RDS `db.t4g.micro` | ≈ USD 0.018 |
| Public IPv4 addresses (≈3) | ≈ USD 0.015 |
| **Total** | **≈ USD 0.07 per hour** |

Left running all month this is roughly USD 50, well over budget. Running about 80 hours a month (4 hours a day,
20 days) is roughly USD 6, plus a few dollars for S3, KMS, Secrets Manager and data transfer. Hence the rule:
**`terraform destroy` at the end of every working session.**
