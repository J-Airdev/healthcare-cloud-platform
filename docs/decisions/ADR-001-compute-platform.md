# ADR-001: Application hosting on Amazon ECS Fargate instead of AWS App Runner

- **Status:** Accepted
- **Date:** 2026-11-26

## Context

The original brief proposed AWS App Runner or Elastic Beanstalk for application hosting.
AWS closed App Runner to new customers on 30 April 2026; existing customers keep access,
but no new features are planned and AWS recommends Amazon ECS (Express Mode) as the migration path.
A new AWS account therefore cannot use App Runner.

The project also has a hard cost ceiling of USD 20–30 per month.

## Options considered

| Option | Pros | Cons |
|---|---|---|
| Elastic Beanstalk (single instance, Docker) | Cheapest; no load balancer needed | Less common in modern job specs; hides most of the infrastructure |
| **ECS on Fargate + Application Load Balancer** | Industry-standard container platform; every component is visible in Terraform; zero-downtime rolling deploys | ALB adds a fixed hourly charge |
| ECS Express Mode | AWS's recommended App Runner replacement; less configuration | Abstracts away the parts this project exists to learn |

## Decision

Use **ECS on Fargate behind an Application Load Balancer**, defined explicitly in Terraform.

Cost controls:
- Tasks run in **public subnets with no NAT Gateway** (saves ~USD 32/month per gateway). Security groups only
  accept traffic from the ALB, so tasks are not reachable directly from the internet.
- The dev environment is **destroyed when not in use**; staging and prod are created only for demonstrations.

## Consequences

- In a real production deployment, tasks would sit in private subnets behind NAT Gateways or VPC endpoints.
  That design is documented in the architecture diagrams as the target state.
- The CI/CD pipeline deploys by registering a new ECS task definition and updating the service,
  which gives a straightforward rollback: redeploy the previous task definition revision.
