# Azure CI/CD Demo

A small project for learning CI/CD with GitHub Actions, Docker, and Terraform.

```
app/                         Flask app (/ and /health)
tests/                       pytest tests
Dockerfile                   container image for the app
terraform/                   Terraform config with a small resource-group module
.github/workflows/ci.yml     the pipeline (Phase 1)
docs/terraform-plan.yml.example   Azure plan pipeline (Phase 2, not active)
```

## Phase 1: CI with no Azure account

1. Create a new GitHub repository and push this folder to it.
2. Open the **Actions** tab. The `CI` workflow runs on every push and pull request.
3. It has three jobs:
   - **test**: installs dependencies and runs `pytest`
   - **docker**: builds the Docker image (runs after `test` passes)
   - **terraform**: runs `terraform fmt -check`, `init -backend=false`, and `validate`

Try it locally first:

```bash
python -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
pytest -q
docker build -t cicd-demo .
docker run -p 8000:8000 cicd-demo      # then open http://localhost:8000/health
```

**Learning exercises**

- Open a pull request with a failing test and watch the check go red.
- Add a branch protection rule so `main` requires the CI checks to pass.
- If the Terraform job fails on `fmt`, run `terraform fmt -recursive` locally and commit.

## Phase 2: Terraform plan against Azure

Once you have an Azure subscription (for example Azure for Students):

1. In Microsoft Entra ID, create an **app registration** (a service principal).
2. Add a **federated credential** for your GitHub repo, so GitHub can log in with OIDC. No secret is stored.
3. Assign the app the **Contributor** role on a resource group or subscription (Azure RBAC).
4. Add three repository secrets: `AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID`.
5. Copy `docs/terraform-plan.yml.example` to `.github/workflows/terraform-plan.yml`.

The pipeline then runs `terraform plan` on pull requests that change `terraform/`. Applying changes from a pipeline needs a remote backend (such as a storage account) so state is kept between runs. Add that once the plan job works.

Keep costs at zero: this config only creates a resource group, which is free. Run `terraform destroy` when you're done.

## Notes

- GitHub Action versions (`actions/checkout@v4` and so on) may have newer major versions. Check the Marketplace and update when you can.
- I couldn't run Terraform or Docker while building this, so expect to fix small things on the first run. That is part of the exercise.
