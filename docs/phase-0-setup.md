# Phase 0 — Account safety, tooling and Terraform remote state (Windows)

Run every command in **PowerShell**. Expected time: about 1 hour.

## 1. Secure the AWS account (console)

1. Sign in as the **root user** → top-right account menu → **Security credentials** → assign an **MFA device**.
2. Delete any root access keys if they exist. From now on, the root user is only for billing emergencies.
3. **Billing and Cost Management → Billing preferences**: turn on *Receive AWS Free Tier alerts*.
4. **Cost Explorer**: open it once to enable it (data takes up to 24 hours to appear).

## 2. Create your everyday login with IAM Identity Center

Identity Center gives short-lived credentials instead of long-lived access keys, which is current AWS best practice.

1. Console → **IAM Identity Center** → **Enable** (choose region `eu-west-1`).
2. **Users → Add user**: create yourself (e.g. `josey.admin`), and set the password from the email you receive.
3. **Permission sets → Create** → *Predefined* → `AdministratorAccess`, session duration 8 hours.
4. **AWS accounts** → tick your account → **Assign users or groups** → your user + `AdministratorAccess`.
5. Copy the **AWS access portal URL** from the Identity Center dashboard (looks like `https://d-xxxxxxxxxx.awsapps.com/start`).

## 3. Configure the AWS CLI

```powershell
aws configure sso
#  SSO session name:        healthcare
#  SSO start URL:           <your access portal URL>
#  SSO region:              eu-west-1
#  SSO registration scopes: (press Enter)
#  -> a browser opens; approve it
#  CLI default region:      eu-west-1
#  CLI default output:      json
#  Profile name:            healthcare-admin

$env:AWS_PROFILE = "healthcare-admin"
aws sts get-caller-identity      # should show your account ID and the AdministratorAccess role
```

Each new working session: `aws sso login --profile healthcare-admin`, then set `$env:AWS_PROFILE` again.
To make the profile permanent: `[Environment]::SetEnvironmentVariable("AWS_PROFILE","healthcare-admin","User")`.

## 4. Check tool versions

```powershell
aws --version         # 2.x
terraform -version    # must be 1.10 or newer (native S3 state locking)
docker --version
git --version
```

If Terraform is older than 1.10: `winget upgrade Hashicorp.Terraform`.

## 5. Create the GitHub repository

1. On GitHub, create a **public** repo: `J-Airdev/healthcare-cloud-platform` (no README; we provide one).
2. Locally:

```powershell
cd $HOME\Projects        # or wherever you keep code
git clone https://github.com/J-Airdev/healthcare-cloud-platform.git
cd healthcare-cloud-platform
# copy the starter files from the zip into this folder, then:
git add .
git commit -m "chore: project skeleton, bootstrap Terraform and ADR-001"
git push origin main
```

## 6. Apply the bootstrap stack

```powershell
cd infra\bootstrap
Copy-Item terraform.tfvars.example terraform.tfvars
notepad terraform.tfvars          # put your real email in budget_alert_emails

terraform init
terraform fmt -check
terraform validate
terraform plan -out bootstrap.tfplan
terraform apply bootstrap.tfplan
terraform output backend_snippet  # save this — Phase 2 uses it
```

The plan should show **8 resources to add**: the bucket, its 5 settings, the bucket policy, and the budget.

## 7. Verify (take screenshots for the README)

```powershell
$bucket = terraform output -raw state_bucket_name
aws s3api get-bucket-versioning --bucket $bucket                 # Status: Enabled
aws s3api get-bucket-encryption --bucket $bucket                 # AES256
aws s3api get-public-access-block --bucket $bucket               # all four = true
aws budgets describe-budgets --account-id (aws sts get-caller-identity --query Account --output text) `
  --query "Budgets[].{Name:BudgetName,Limit:BudgetLimit.Amount}"
```

Screenshot the Budgets page in the console and save it as `docs/images/phase0-budget.png`.

## 8. Commit

```powershell
cd ..\..
git add .
git status            # make sure terraform.tfvars and *.tfstate are NOT listed
git commit -m "feat(bootstrap): remote state bucket and monthly budget alerts"
git push
```

## Phase 0 done when

- [ ] Root MFA on, no root access keys
- [ ] `aws sts get-caller-identity` works through SSO
- [ ] State bucket exists, versioned, encrypted, private
- [ ] Budget alert set at USD 25
- [ ] Repo pushed with no secrets or state files in it
