# Phase 3 — Database, Storage and CloudFront (Git Bash)

Covers **Task C** (database administration) and **Task D** (S3 storage management) of the brief.

| New module | Builds |
|---|---|
| `kms` | One customer-managed key for patient data, with yearly rotation |
| `database` | RDS PostgreSQL 17: encrypted, automated backups with point-in-time recovery, Multi-AZ switch, custom parameter group (TLS enforced), IAM authentication, password generated and stored by RDS in Secrets Manager |
| `storage` | Three private buckets — `documents`, `reports`, `static` — with versioning, encryption, TLS-only policies, lifecycle rules and CORS |
| `edge` | CloudFront distribution serving the `static` bucket through Origin Access Control |

Decision records: [ADR-003 Connection pooling](decisions/ADR-003-connection-pooling.md).
Runbook: [RDS backup and restore drill](runbooks/rds-backup-restore.md).

## Cost — read this first

| Item | While running |
|---|---|
| RDS `db.t4g.micro` + 20 GB gp3 | ≈ USD 0.02 per hour |
| KMS key | USD 1/month pro-rated (≈ USD 0.03/day); nothing once scheduled for deletion |
| Secrets Manager (RDS password) | USD 0.40/month pro-rated |
| S3, CloudFront | Cents at this scale |

**Destroy dev at the end of every session** (step 8). Recreating it takes about 15 minutes.

## New Terraform ideas in this phase

| Idea | Where | Notes |
|---|---|---|
| `for_each` over a map | `storage` | One resource per key: `aws_s3_bucket.this["documents"]`. Better than `count` when items have names, because removing one does not renumber the others |
| `for_each` over another resource | `storage` | `for_each = aws_s3_bucket.this` applies a setting to every bucket created |
| `for` expression with `if` | `storage` locals | `{ for k, v in local.buckets : k => v if k != "static" }` filters a map |
| Conditional values | `storage`, `database` | `each.value.kms ? "aws:kms" : "AES256"`; `null` means "leave this argument unset" |
| Data sources for AWS-managed IDs | `edge` | CloudFront cache and header policies are looked up by name |
| `lifecycle { create_before_destroy }` | `database` | Build the new parameter group before deleting the old one |
| A second provider (`random`) | `database` | Unique suffix for final snapshot names |
| Values Terraform never sees | `database` | `manage_master_user_password = true`: RDS creates the password, so it is not in your code or state |

## Steps

### 1. Sign in, set the bucket variable, re-initialise

`init` is needed again because this phase adds new modules and the `random` provider.

```bash
aws sso login --profile healthcare-admin
export AWS_PROFILE=healthcare-admin
export TF_STATE_BUCKET=<your state bucket name>

scripts/tf.sh dev init
terraform fmt -recursive infra
scripts/tf.sh dev validate
```

**If `validate` reports anything, paste it to me before continuing.**

### 2. Plan

```bash
scripts/tf.sh dev plan
```

Expected:
- **`32 to add`** if the Phase 2 network is still running, or **`70 to add`** if you destroyed dev.
- No changes or deletions to the existing network or security groups.

Check in the plan:
- `aws_db_instance.this`: `storage_encrypted = true`, `publicly_accessible = false`, `multi_az = false`,
  `backup_retention_period = 1`, `manage_master_user_password = true`
- three `aws_s3_bucket.this[...]` entries: `documents`, `reports`, `static`
- `aws_cloudfront_distribution.this` with `viewer_protocol_policy = "redirect-to-https"`

### 3. Apply

```bash
scripts/tf.sh dev apply
```

The database takes **5–10 minutes** and CloudFront **3–5 minutes**. Let it finish; do not press Ctrl+C.

### 4. Load the outputs into variables

```bash
DB_ID=$(scripts/tf.sh dev output -raw db_instance_identifier)
PARAM_GROUP=$(scripts/tf.sh dev output -raw db_parameter_group_name)
SECRET_ARN=$(scripts/tf.sh dev output -raw db_master_secret_arn)
DOCS=$(scripts/tf.sh dev output -raw documents_bucket)
STATIC=$(scripts/tf.sh dev output -raw static_bucket)
CF=$(scripts/tf.sh dev output -raw cloudfront_domain)
KEY_ALIAS=$(scripts/tf.sh dev output -raw kms_key_alias)

echo "$DB_ID | $PARAM_GROUP | $DOCS | $STATIC | $CF | $KEY_ALIAS"   # nothing empty
```

## Verify — database (Task C)

```bash
# Configuration
aws rds describe-db-instances --db-instance-identifier "$DB_ID" \
  --query "DBInstances[0].{Status:DBInstanceStatus,Version:EngineVersion,Class:DBInstanceClass,MultiAZ:MultiAZ,Encrypted:StorageEncrypted,IAMAuth:IAMDatabaseAuthenticationEnabled,Public:PubliclyAccessible,BackupDays:BackupRetentionPeriod,MaxStorage:MaxAllocatedStorage}" \
  --output table

# Custom parameters (only the ones we changed)
aws rds describe-db-parameters --db-parameter-group-name "$PARAM_GROUP" --source user \
  --query "Parameters[].{Name:ParameterName,Value:ParameterValue,Apply:ApplyType}" --output table

# Password secret: exists, rotated, encrypted with our key. Do NOT print the value.
aws secretsmanager describe-secret --secret-id "$SECRET_ARN" \
  --query "{Name:Name,Rotation:RotationEnabled,Days:RotationRules.AutomaticallyAfterDays,Key:KmsKeyId}" --output table

# Encryption key: enabled, customer-managed, rotation on
aws kms describe-key --key-id "$KEY_ALIAS" --query "KeyMetadata.{State:KeyState,Manager:KeyManager}" --output table
aws kms get-key-rotation-status --key-id "$KEY_ALIAS"
```

Expected: `available`, `17.x`, encrypted, IAM auth `True`, not public, 1 backup day, max storage 50;
`rds.force_ssl = 1`; rotation on.

**Backup and restore drill:** follow [docs/runbooks/rds-backup-restore.md](runbooks/rds-backup-restore.md).
It takes about 30–40 minutes, mostly waiting. Fill in the results table: it is evidence for your README.
Wait **at least 15 minutes after apply** first, so the first automated backup exists.

## Verify — S3 (Task D)

```bash
echo "Synthetic test document - no real patient data" > test-doc.txt

# Upload, then confirm KMS encryption with Bucket Keys
aws s3 cp test-doc.txt "s3://$DOCS/clean/test-doc.txt"
aws s3api head-object --bucket "$DOCS" --key clean/test-doc.txt \
  --query "{SSE:ServerSideEncryption,KMSKey:SSEKMSKeyId,BucketKey:BucketKeyEnabled}" --output table

# Direct access without a signature is refused (expect 403)
curl -s -o /dev/null -w "Direct: %{http_code}\n" "https://$DOCS.s3.eu-west-1.amazonaws.com/clean/test-doc.txt"

# Presigned URL works ... then expires (expect the text, then 403)
URL=$(aws s3 presign "s3://$DOCS/clean/test-doc.txt" --expires-in 60 --region eu-west-1)
curl -s "$URL"; echo
echo "Waiting 70 seconds for the URL to expire..."; sleep 70
curl -s -o /dev/null -w "Expired URL: %{http_code}\n" "$URL"

# Versioning: overwrite the file, then list both versions
echo "Edited copy" > test-doc.txt
aws s3 cp test-doc.txt "s3://$DOCS/clean/test-doc.txt"
aws s3api list-object-versions --bucket "$DOCS" --prefix clean/test-doc.txt \
  --query "Versions[].{Version:VersionId,Latest:IsLatest,Modified:LastModified}" --output table

# Lifecycle rules in place
aws s3api get-bucket-lifecycle-configuration --bucket "$DOCS" --query "Rules[].ID"
rm test-doc.txt
```

The CLI can only presign **downloads**. Presigned **uploads** (PUT) are generated by the API in Phase 4,
which completes the upload flow from [04-data-flows.md](architecture/04-data-flows.md) §4.2.

## Verify — CloudFront

```bash
aws s3 cp static/index.html "s3://$STATIC/index.html"

curl -sI "https://$CF/" | grep -iE "^HTTP|strict-transport|x-frame|x-cache"   # 200, security headers
curl -sI "https://$CF/" | grep -i "x-cache"                                  # second request: Hit from cloudfront
curl -sI "http://$CF/"  | grep -iE "^HTTP|location"                          # 301 redirect to https
curl -s -o /dev/null -w "Bucket direct: %{http_code}\n" "https://$STATIC.s3.eu-west-1.amazonaws.com/index.html"  # 403
```

Open `https://<CF domain>` on your phone. Screenshot it for the README, together with the 403 from the
direct bucket URL: the pair shows that **only CloudFront can read the bucket**.

## 8. End of session: destroy dev

```bash
scripts/tf.sh dev destroy
```

Type `yes` when asked. Takes about 10 minutes (CloudFront is the slowest).
Afterwards, check that no drill instances or manual snapshots were left behind:

```bash
aws rds describe-db-instances --query "DBInstances[].DBInstanceIdentifier"
aws rds describe-db-snapshots --snapshot-type manual --query "DBSnapshots[].DBSnapshotIdentifier"
```

Both should print `[]`. The KMS key moves to *Pending deletion* for 7 days, at no charge.

### Tearing down prod (later, after a demo)

Prod is protected on purpose. To remove it: set `db_deletion_protection = false` and
`s3_force_destroy = true` in `env/prod.tfvars`, run `plan` and `apply`, then `destroy`.
RDS takes a final snapshot with a random suffix; delete it manually if you do not need it.

## Self-check questions

1. A point-in-time restore creates a **new** instance. How would the application be switched over to it?
2. Explain the difference between automated backups, point-in-time recovery, manual snapshots and Multi-AZ.
   Why is Multi-AZ **not** a backup?
3. CloudFront can read the static bucket but you cannot. What exactly allows one and blocks the other,
   and what stops someone else's CloudFront distribution from reading it?
4. Why is the database password not in your Terraform code or state, and how will the API get it?
5. Why are documents encrypted with SSE-KMS but static files with SSE-S3?
6. What does `max_allocated_storage` protect you from?

## Commit

```bash
git add docs/ infra/ static/
git status   # no tfstate, tfplan or .terraform/
git commit -m "feat(data): RDS PostgreSQL, KMS, S3 buckets and CloudFront with OAC"
git push
```

## Phase 3 done when

- [ ] `validate` passes; plan shows 32 (or 70) to add
- [ ] Database, S3 and CloudFront checks above pass
- [ ] Backup and restore drill done and results table filled in
- [ ] Screenshots: CloudFront page + 403 from direct bucket URL
- [ ] Self-check questions answered
- [ ] Dev destroyed at the end of the session
- [ ] Changes pushed to GitHub
