# ADR-002: Lambda access to the private database without a NAT Gateway

- **Status:** Accepted
- **Date:** 2026-11-29

## Context

The reminder-scanner and report-generator Lambdas must query RDS, which sits in private subnets.
A Lambda attached to a VPC has **no internet access** unless the subnet routes through a NAT Gateway
(≈ USD 32 per month each) or interface VPC endpoints (≈ USD 7–15 per month each). The dev budget is USD 20–30.

Without internet access, a VPC Lambda cannot call Secrets Manager, SQS or SES directly.

## Decision

Design the VPC Lambdas so they **never need to call AWS APIs from inside the VPC**:

1. **Database credentials:** use RDS **IAM database authentication**. The Lambda generates a 15-minute auth token
   by signing it locally with its role credentials, so no call to Secrets Manager is needed.
2. **Writing reports:** use a free **S3 gateway endpoint**.
3. **Passing reminders on:** the scanner returns its results, and an asynchronous-invocation
   **on-success destination** delivers them to SQS. Delivery is performed by the Lambda service outside the VPC.
4. **Sending email:** done by a separate notifier Lambda that runs **outside** the VPC and consumes the queue.

## Consequences

**Positive**
- Zero networking cost for Lambda in dev.
- Smaller blast radius: the function that touches patient data cannot reach the internet, and the function that
  sends email cannot reach the database.
- Demonstrates IAM database authentication and Lambda destinations, both useful interview topics.

**Negative / limits**
- The destination record (original event + function result + metadata) must fit the 1 MB limit for
  asynchronous invocations and SQS messages, and records over 256 KB are billed as extra requests.
  Each scan therefore returns a bounded batch (e.g. 500 reminders, well under 256 KB); larger volumes
  would need pagination or Step Functions.
- IAM database authentication is suited to modest connection rates; this is acceptable for scheduled jobs.
- In staging/prod, where NAT Gateways exist, the same design still works, so behaviour is identical across environments.

## Alternatives rejected

| Option | Reason |
|---|---|
| NAT Gateway in dev | ≈ USD 32+ per month, over budget |
| Interface endpoints for Secrets Manager, SQS, SES | ≈ USD 7–15 per month each |
| Lambda outside the VPC with a public database | Unacceptable for health data |
| RDS Data API | Available for Aurora, not RDS for PostgreSQL |
