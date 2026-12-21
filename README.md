# Azure CI/CD Demo — Automated Container App Pipeline

An end-to-end Infrastructure-as-Code (IaC) and CI/CD portfolio project that builds, tests, containerizes, and deploys a live Python/Flask web application on **Azure Container Apps** using **Terraform**, **GitHub Actions**, **GitHub Container Registry (GHCR)**, and passwordless **Microsoft Entra OIDC** authentication.

The live app displays a real-time graduation countdown alongside an embedded PDF resume (`ci_cd_resume.pdf`) and a `/health` JSON endpoint for operational checks.

## Live Demo

| Component | Details |
| :--- | :--- |
| **Application URL** | `https://cicd-demo-app.bluerock-85c79597.eastus.azurecontainerapps.io` |
| **Health Endpoint** | `https://cicd-demo-app.bluerock-85c79597.eastus.azurecontainerapps.io/health` |
| **Container Registry** | `ghcr.io/ecadete/azure-cicd-demo` |
| **Azure Region** | `eastus` |
| **Compute & Scaling** | `0.25` vCPU · `0.5Gi` memory · `min_replicas = 0`, `max_replicas = 1` |
| **Currently Pinned Tag** | `e4ab7d48e4e6f1d9ced68051aae31501fac33795` |

> **Note:** Because the Container App scales to zero when idle (`min_replicas = 0`), the first request after a period of inactivity typically takes a few seconds to wake the container.

---

## Architecture Overview

```mermaid
flowchart LR
    Dev["VS Code / Local Dev"] -->|"Pull Request"| CI["ci.yml (pytest & Terraform validate)"]
    CI -->|"Merge to main"| DockerWF["docker-publish.yml"]
    CI -->|"Merge to main"| TFApply["terraform-apply.yml (OIDC: github-main-apply)"]

    DockerWF -->|"Build & Push"| GHCR["ghcr.io/ecadete/azure-cicd-demo"]
    TFApply -->|"Remote State & Lock"| State["Storage Account: tfstateecadete01 (tfstate)"]
    TFApply -->|"Provision"| RG["Resource Group: cicd-demo-rg"]

    subgraph Azure ["Azure Container Apps (eastus)"]
        RG --> Env["Environment: cicd-demo-env"]
        Env --> App["Container App: cicd-demo-app (Gunicorn :8000)"]
    end

    GHCR -.->|"Pull Image"| App
    User["Browser"] -->|"HTTPS External Ingress"| App
```

### Core Security & Infrastructure Design

* **Passwordless CI/CD Authentication:** GitHub Actions authenticates to Azure with a **User-Assigned Managed Identity** and OpenID Connect (OIDC) federated credentials (`github-pr-plan` for pull request plans and `github-main-apply` for main branch applies), avoiding long-lived client secrets.
* **Remote State Management:** Terraform state and state locking are stored remotely in an Azure Storage Account (`tfstateecadete01`, container `tfstate`) inside a dedicated `cicd-identity-rg` resource group so pipeline runs share consistent state.
* **Modular Terraform:** The Resource Group is encapsulated under `terraform/modules/resource-group/` and consumed in the root module via `module.resource_group.name`.

---

## Repository Structure

```text
azure-cicd-demo/
├── .github/
│   └── workflows/
│       ├── ci.yml                  # Automated checks on PRs (pytest & Terraform validate)
│       ├── docker-publish.yml      # Builds & pushes container image to GHCR on push to main
│       ├── terraform-apply.yml     # Runs Terraform apply via OIDC on main
│       └── terraform-destroy.yml   # Manual teardown workflow for clean Azure cost control
├── app/
│   ├── __init__.py
│   └── app.py                      # Flask app serving /, /static/*, and /health
├── docs/                           # Supporting project documentation
├── static/
│   ├── ci_cd_resume.pdf            # Embedded PDF resume
│   └── index.html                  # Graduation countdown & resume viewer UI
├── terraform/
│   ├── modules/
│   │   └── resource-group/
│   │       ├── main.tf
│   │       ├── outputs.tf
│   │       └── variables.tf
│   ├── main.tf                     # Root module wiring resource group & Container App
│   ├── outputs.tf                  # Exports resource_group_name
│   ├── variables.tf                # Input variables (name, location, tags)
│   └── versions.tf                 # Provider & backend configuration
├── tests/
│   └── test_app.py                 # pytest checks for / and /health
├── .dockerignore
├── .gitignore
├── Dockerfile                      # python:3.12-slim + Gunicorn runtime image
├── pytest.ini
├── requirements.txt
└── README.md
```

---

## Tech Stack & Provisioned Resources

| Layer | Technology / Resource | Configuration |
| :--- | :--- | :--- |
| **Application** | Python `3.12`, Flask, Gunicorn | Serves `static/index.html` on `/`, `static/ci_cd_resume.pdf` on `/static/`, and `{"status": "healthy"}` on `/health` |
| **Containerization** | Docker (`python:3.12-slim`) | `WORKDIR /app`, copies `app/` and `static/`, runs `gunicorn --bind 0.0.0.0:8000 app.app:app` |
| **Registry** | GitHub Container Registry (`ghcr.io`) | Automated build/push via `docker-publish.yml` |
| **Testing** | `pytest` | Verifies HTTP `200`, `"Graduation Countdown"` in `/`, and JSON health payload on `/health` |
| **IaC** | Terraform (`azurerm`) | Resource Group `cicd-demo-rg`, Container App Environment `cicd-demo-env`, Container App `cicd-demo-app` |
| **Ingress & Mode** | Azure Container Apps | External HTTPS ingress, `target_port = 8000`, `revision_mode = "Single"` |
| **Resource Tags** | Azure Tags | `environment = "demo"`, `managed_by = "terraform"` |
| **CI/CD Secrets** | GitHub Secrets | `AZURE_SUBSCRIPTION_ID` (paired with OIDC federated identity) |

---

## Container Build & Endpoints

The container image is built from `Dockerfile`:

```dockerfile
FROM python:3.12-slim

WORKDIR /app

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY app/ ./app/
COPY static ./static

EXPOSE 8000

CMD ["gunicorn", "--bind", "0.0.0.0:8000", "app.app:app"]
```

| Endpoint | Method | Response |
| :--- | :--- | :--- |
| `/` | `GET` | Serves `static/index.html` (graduation countdown + embedded PDF resume) |
| `/static/ci_cd_resume.pdf` | `GET` | Serves the downloadable resume PDF |
| `/health` | `GET` | `200 OK` with `{"status": "healthy"}` |

---

## Local Development & Testing

```powershell
# Create and activate a virtual environment
python -m venv .venv
.venv\Scripts\Activate.ps1

# Install dependencies
pip install -r requirements.txt

# Run automated tests
pytest

# Run locally on http://localhost:8000
python -m app.app
```

---

## Engineering Challenges & Troubleshooting Highlights

Real issues encountered and resolved while building and deploying this pipeline:

1. **Missing Azure Resource Provider (`409 Conflict`):** Terraform successfully created `cicd-demo-rg`, then failed creating `cicd-demo-env` with `MissingSubscriptionRegistration` for `Microsoft.App`. Resolved by registering the `Microsoft.App` provider on the Azure subscription and re-running the failed apply job.
2. **Modular Terraform Resource References:** Referencing `azurerm_resource_group.this` directly from the root module failed validation because the resource group lived inside `terraform/modules/resource-group/`. Restored the `module "resource_group"` call and referenced `module.resource_group.name` and `var.location`.
3. **Container `404` Diagnosis (`/health` Up, `/` Missing):** When `/health` returned `{"status": "healthy"}` and Gunicorn booted cleanly (`27.0.1` in Log stream), connecting to the container Console and running `ls -la` revealed that `static/` was missing from the image. Checking `git status` caught that `COPY static ./static` in `Dockerfile` had not been saved to disk before committing.
4. **Mutable `:latest` Tag Caching:** After pushing the fixed `Dockerfile`, Azure Container Apps continued serving the cached revision (`vqyuqur`) while pinned to `:latest`. Resolved by creating a new revision pinned to the exact immutable commit SHA tag (`e4ab7d48e4e6f1d9ced68051aae31501fac33795`).

---

## Current Limitations & Planned Enhancements

* **Automated Continuous Deployment (CD):** Application updates currently publish to GHCR automatically on merge to `main`, while switching the live Container App revision to the new SHA tag is triggered manually. Planned next step: add an `az containerapp update` job to `docker-publish.yml` using the existing OIDC Managed Identity and `${{ github.sha }}` tag.
* **Custom Domain & Probes:** Add a custom domain with TLS and configure explicit Container Apps HTTP liveness/readiness probes against `/health`.

---

## Author

**Ethan Cadet** — B.S. Information Technology, University at Buffalo (Class of 2027)  
[LinkedIn](https://www.linkedin.com/in/cadete89) · [GitHub Repo](https://github.com/ecadete/azure-cicd-demo)
