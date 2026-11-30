# 3. Network Architecture

## 3.1 Address plan

Each environment gets its own VPC with a non-overlapping range, so they could later be connected (VPC peering
or Transit Gateway) without re-addressing.

| Environment | VPC CIDR |
|---|---|
| Dev | `10.20.0.0/16` |
| Staging | `10.30.0.0/16` |
| Prod | `10.40.0.0/16` |

Subnets (dev shown; staging and prod use the same pattern in their own range):

| Tier | AZ a (`eu-west-1a`) | AZ b (`eu-west-1b`) | Contents |
|---|---|---|---|
| Public | `10.20.0.0/24` | `10.20.1.0/24` | ALB; NAT Gateways (staging/prod); ECS tasks in dev only |
| Private – app | `10.20.10.0/24` | `10.20.11.0/24` | ECS tasks (staging/prod); VPC-attached Lambdas |
| Private – data | `10.20.20.0/24` | `10.20.21.0/24` | RDS primary and standby; no route to the internet |

Each `/24` gives 251 usable addresses (AWS reserves 5 per subnet). The gaps between ranges leave room for more tiers.

## 3.2 Network diagram

```mermaid
flowchart TB
    internet((Internet))
    cf[CloudFront]
    internet --> cf

    subgraph vpc["VPC 10.20.0.0/16"]
        igw[Internet Gateway]

        subgraph aza["Availability Zone a"]
            pubA["Public 10.20.0.0/24<br/>ALB node · NAT GW (prod)"]
            appA["Private app 10.20.10.0/24<br/>ECS task · Lambda ENIs"]
            dataA["Private data 10.20.20.0/24<br/>RDS primary"]
        end

        subgraph azb["Availability Zone b"]
            pubB["Public 10.20.1.0/24<br/>ALB node · NAT GW (prod)"]
            appB["Private app 10.20.11.0/24<br/>ECS task · Lambda ENIs"]
            dataB["Private data 10.20.21.0/24<br/>RDS standby (prod)"]
        end

        s3ep[S3 gateway endpoint]
    end

    cf --> igw
    igw --> pubA
    igw --> pubB
    pubA --> appA
    pubB --> appB
    appA --> dataA
    appB --> dataB
    dataA -. synchronous replication .- dataB
    appA --> s3ep
    appB --> s3ep
```

## 3.3 Route tables

| Route table | Associated subnets | Routes |
|---|---|---|
| Public | Both public subnets | `10.20.0.0/16 → local`; `0.0.0.0/0 → Internet Gateway` |
| Private app (one per AZ) | Private app subnet in that AZ | `local`; S3 prefix list → gateway endpoint; `0.0.0.0/0 → NAT Gateway in the same AZ` (staging/prod only) |
| Private data | Both data subnets | `local` only — **no internet route** |

One NAT Gateway per AZ in prod means losing one AZ does not cut the other AZ's outbound access.

## 3.4 Security groups

Security groups reference **each other** rather than IP ranges, so rules stay correct when tasks or Lambdas get new IPs.

| Security group | Inbound | Outbound |
|---|---|---|
| `alb-sg` | TCP 80 from the **CloudFront origin-facing managed prefix list** only | TCP 8000 to `app-sg` |
| `app-sg` (ECS tasks) | TCP 8000 from `alb-sg` only | TCP 5432 to `db-sg`; TCP 443 to `0.0.0.0/0` (AWS APIs, SES) |
| `lambda-sg` (VPC Lambdas) | None | TCP 5432 to `db-sg`; TCP 443 to the S3 prefix list |
| `db-sg` (RDS) | TCP 5432 from `app-sg` and `lambda-sg` only | None |

Network ACLs are left at the default (allow all) because security groups provide the filtering;
this avoids the stateless-rule pitfalls of NACLs and is the common AWS pattern.

## 3.5 Dev vs production differences

| Concern | Dev (budget mode) | Staging / prod (target design) |
|---|---|---|
| Where ECS tasks run | Public subnets with a public IP | Private app subnets |
| How tasks reach AWS APIs (ECR, Secrets Manager, CloudWatch, SES) | Directly over the internet | Through NAT Gateways |
| Can the internet reach the tasks? | No — `app-sg` accepts traffic only from `alb-sg` | No |
| Monthly saving | ≈ USD 70 (two NAT Gateways avoided) | — |

The dev shortcut is safe because a security group, not the subnet, decides what can connect to a task.
It is documented as a known deviation, and staging/prod prove the full private design.

## 3.6 Lambda connectivity without NAT

The VPC-attached Lambdas need the private database but have no internet route in dev. They avoid needing one:

| Need | Solution | Cost |
|---|---|---|
| Database credentials | **IAM database authentication**: the Lambda creates a short-lived auth token locally, with no network call | Free |
| Write reports to S3 | **S3 gateway endpoint** | Free |
| Hand reminders to the notifier | **Lambda on-success destination → SQS**: the Lambda service delivers the result outside the VPC | Free |

Functions that only call AWS APIs (notifier, document-processor) run **outside** the VPC.
See [ADR-002](../decisions/ADR-002-lambda-vpc-connectivity.md).

## 3.7 HTTPS without a custom domain

- Users connect to CloudFront over HTTPS using its default certificate.
- CloudFront connects to the ALB over HTTP on port 80, because an ALB HTTPS listener needs a certificate for a
  domain we do not yet own.
- Mitigations: the ALB accepts traffic only from CloudFront's prefix list, and rejects requests without a secret
  custom header that CloudFront adds.
- Once a domain is bought (Phase 6), an ACM certificate is added to the ALB and the origin switches to HTTPS,
  giving encryption end to end.
