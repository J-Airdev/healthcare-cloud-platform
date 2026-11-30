# 4. Data Flows

## 4.1 API request (e.g. register a patient)

```mermaid
sequenceDiagram
    autonumber
    actor U as Hospital staff
    participant CF as CloudFront + WAF
    participant ALB as Load balancer
    participant API as FastAPI (ECS)
    participant DB as RDS PostgreSQL

    U->>CF: POST /patients (HTTPS, JWT)
    CF->>CF: WAF rules and rate limit
    CF->>ALB: Forward with secret origin header
    ALB->>ALB: Check header, pick healthy task
    ALB->>API: Forward request
    API->>API: Validate JWT and input
    API->>DB: INSERT patient (TLS, pooled connection)
    DB-->>API: New patient ID
    API-->>U: 201 Created
```

## 4.2 Document upload and validation

Files go **straight to S3**, not through the API, so large uploads do not tie up containers.

```mermaid
sequenceDiagram
    autonumber
    actor U as Hospital staff
    participant API as FastAPI (ECS)
    participant S3 as S3 documents bucket
    participant L as document-processor Lambda
    participant DB as RDS PostgreSQL

    U->>API: Request upload URL (file name, type, size)
    API->>API: Check permissions and allowed type
    API->>DB: Record document as "pending"
    API-->>U: Presigned PUT URL (expires in 5 min) for incoming/ prefix
    U->>S3: PUT file using presigned URL
    S3->>L: ObjectCreated event
    L->>L: Verify real file type and size limit
    alt File valid
        L->>S3: Copy to clean/ prefix, delete from incoming/
    else File rejected
        L->>S3: Move to quarantine/ prefix, tag with reason
    end
    U->>API: Request document
    API->>S3: Check object is in clean/
    API-->>U: Presigned GET URL (expires in 5 min)
```

The document status shown to users is taken from the object's location (`incoming/`, `clean/`, `quarantine/`),
so the document-processor Lambda does not need database access.

## 4.3 Appointment reminders

```mermaid
sequenceDiagram
    autonumber
    participant SCH as EventBridge Scheduler
    participant SC as reminder-scanner Lambda (in VPC)
    participant DB as RDS PostgreSQL
    participant Q as SQS notification queue
    participant N as notifier Lambda
    participant SES as Amazon SES
    participant DLQ as Dead-letter queue

    SCH->>SC: Invoke every 15 minutes (asynchronous)
    SC->>DB: Connect with IAM auth token
    SC->>DB: Select appointments in 24h window, not yet reminded
    SC->>DB: Mark selected appointments as queued
    SC-->>Q: Return list → on-success destination delivers it
    Q->>N: Deliver batch
    N->>SES: Send reminder email per appointment
    alt Send fails 3 times
        Q->>DLQ: Move message
        Note over DLQ: CloudWatch alarm when queue depth > 0
    end
```

Marking appointments as queued before handing them on stops a patient receiving the same reminder twice if a
run is retried.

## 4.4 Scheduled activity report

```mermaid
sequenceDiagram
    autonumber
    participant SCH as EventBridge Scheduler
    participant R as report-generator Lambda (in VPC)
    participant DB as RDS PostgreSQL
    participant S3 as S3 reports bucket

    SCH->>R: Invoke daily at 02:00 Africa/Lagos
    R->>DB: Connect with IAM auth token
    R->>DB: Aggregate previous day's activity per hospital
    R->>S3: Write CSV via S3 gateway endpoint (SSE-KMS)
    Note over S3: Lifecycle rule deletes reports after 90 days
```

## 4.5 Deployment (preview of Phase 7)

```mermaid
flowchart LR
    dev[git push] --> ci[GitHub Actions:<br/>tests + security scans]
    ci --> build[Build Docker image<br/>push to ECR]
    build --> stg[Deploy to staging<br/>run DB migrations]
    stg --> smoke[Smoke tests]
    smoke --> gate{Manual<br/>approval}
    gate -->|approved| prod[Deploy to prod<br/>run DB migrations]
    gate -->|rejected| stop[Stop]
    prod --> verify{Health<br/>checks pass?}
    verify -->|no| rb[Roll back to previous<br/>task definition]
```

GitHub Actions authenticates to AWS with **OIDC**: no AWS access keys are stored in GitHub.
