# 🚀 Azure AD **Access Package** Terraform Module

> **Composite module that provisions a Microsoft Entra Entitlement Management access package together with its assignment policies and resource associations — request workflows, approval chains, access reviews, expiration, and catalog→package resource wiring, all behind one ordered contract.** Built for azuread **v3.x**.

![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.12-7B42BC)
![azuread](https://img.shields.io/badge/azuread-3.x-0078D4)
![module](https://img.shields.io/badge/module-v1.0.0-1F6FEB)
![type](https://img.shields.io/badge/type-composite-8957E5)
![resources](https://img.shields.io/badge/resources-4-2E7D32)

---

## 🧩 Overview

This module creates and wires together everything an Entitlement Management access package needs:

- 📦 **The access package** (`azuread_access_package`) inside an existing catalog — the keystone resource.
- 📝 **Assignment policies** (`azuread_access_package_assignment_policy`) — one per `for_each` map entry, each defining *who can request*, the *approval workflow* (multi-stage, primary + alternative approvers), *access reviews*, *expiration*, and a *requestor questionnaire*.
- 🔗 **Resource associations** — each entry creates **both** a catalog resource association (`azuread_access_package_resource_catalog_association`) **and** a package resource association (`azuread_access_package_resource_package_association`), in the correct order, automatically.

> 💡 **Why it matters:** access packages turn ad-hoc, manually-granted access into governed, self-service, time-bound, reviewable entitlements — and this module makes the intricate catalog→package ordering and policy schema a single, type-safe call.

---

## ❤️ Support this project

If these Terraform modules have been helpful to you or your organization, I'd appreciate your support in any of the following ways:

- ⭐ **Star this repository** to help others discover this Terraform module.
- 🤝 **Connect with me on LinkedIn:** [linkedin.com/in/microsoftexpert](https://www.linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee:** [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

Whether it's a star, a professional connection, or a coffee, every gesture helps keep these modules actively maintained and continually improving. Thank you for being part of the community!

---

## 🗺️ Where this fits in the family

```mermaid
flowchart LR
 group["terraform-azuread-group"]
 app["terraform-azuread-application"]
 user["terraform-azuread-user"]
 catalog["terraform-azuread-access-package-catalog"]
 pkg["terraform-azuread-access-package"]
 consumers["Assignments · Access Reviews · Reporting · My Access portal"]

 catalog -->|object_id => catalog_id| pkg
 group -->|object_id => resource_origin_id| pkg
 app -->|object_id => resource_origin_id| pkg
 user -->|object_id => policy subjects| pkg
 group -->|object_id => policy subjects| pkg
 pkg --> consumers

 style pkg fill:#8957E5,color:#fff
 style catalog fill:#0078D4,color:#fff
```

This module sits downstream of **`terraform-azuread-access-package-catalog`** (its keystone dependency) and consumes object IDs from group/application/user modules as resources and policy subjects.

---

## 🧬 What this module builds

```mermaid
flowchart TD
 catalog_id["var.catalog_id (input)"]
 this["azuread_access_package.this"]
 pol["azuread_access_package_assignment_policy.assignment_policies<br/>(for_each var.assignment_policies)"]
 rca["azuread_access_package_resource_catalog_association.resource_catalog_associations<br/>(for_each var.resource_associations)"]
 rpa["azuread_access_package_resource_package_association.resource_package_associations<br/>(for_each var.resource_associations)"]

 catalog_id --> this
 catalog_id --> rca
 this -->|access_package_id| pol
 this -->|access_package_id| rpa
 rca -->|catalog_resource_association_id| rpa

 style this fill:#8957E5,color:#fff
```

**Resource inventory (4 types):**
- `azuread_access_package.this` — primary (keystone)
- `azuread_access_package_assignment_policy.assignment_policies` — `for_each` over `var.assignment_policies`
- `azuread_access_package_resource_catalog_association.resource_catalog_associations` — `for_each` over `var.resource_associations`
- `azuread_access_package_resource_package_association.resource_package_associations` — `for_each` over `var.resource_associations`

> ℹ️ The package association references the catalog association's `.id`, so Terraform always creates the **catalog** association first — the ordering the provider requires is enforced structurally, not by `depends_on`.

---

## ✅ Provider / Versions

```hcl
terraform {
  required_version = ">= 1.12.0"
  required_providers {
    azuread = {
      source  = "hashicorp/azuread"
      version = ">= 2.0, < 4.0"
    }
  }
}
```

- **Terraform** `>= 1.12.0`
- **azuread** `>= 2.0, < 4.0` (built and validated against **v3.x**)
- The module declares the provider **requirement** only — it configures **no** `provider "azuread" {}` block, so it composes cleanly under any root configuration.

---

## 🔑 Graph API Permissions Required

The Terraform service principal must hold the following **before** `apply`:

| Permission | Type | Required for |
|---|---|---|
| `EntitlementManagement.ReadWrite.All` | Application | Creating/managing the access package, its assignment policies, and all resource associations |
| `EntitlementManagement.Read.All` | Application | Read-only consumers (drift detection); **not** required for `apply` |
| **Catalog owner** (catalog role) | Directory/catalog role | Adding resources to the catalog — i.e. `resource_associations` (see callout) |

> ⚠️ **Admin consent required** — `EntitlementManagement.ReadWrite.All` (app role ID `9acd699f-1e81-4958-b001-93b1d2506e19`) is admin-consented. Without it every call returns **403**.

> ⚠️ **`resource_associations` needs more than the app permission.** An application holding the `EntitlementManagement.ReadWrite.All` *application* permission can manage access packages and policies tenant-wide, **except managing resources in catalogs**. To add resources (the catalog/package associations), the SP must additionally be a **Catalog owner** on the target catalog. Grant this on the catalog from `terraform-azuread-access-package-catalog` before applying any `resource_associations`.

> ⚠️ **Licensing (P2 / ID Governance).** Entitlement Management requires Microsoft Entra ID Governance (or Entra Suite / EMS E5); some capabilities also work under Entra ID P2. It is unavailable on P1 or free tiers. A newly applied/renewed license can take **up to 8 hours** to propagate to the API.

---

## 📁 Module Structure

```text
terraform-azuread-access-package/
├── providers.tf # Terraform & azuread version pins (no provider block)
├── variables.tf # display_name, catalog_id, description, hidden + 2 deeply-typed collection maps + timeouts
├── main.tf # primary `this` + 3 for_each child collections (total renderer)
├── outputs.tf # object_id (primary) + display_name/catalog_id + 3 per-collection ID maps
├── SCOPE.md # composite scope, Graph API permissions, cross-module contract, gotchas
└── README.md # this file
```

---

## ⚙️ Quick Start

Smallest call that creates a real, governable access package with one direct-assignment policy:

```hcl
module "marketing_access_package" {
  source = "git::https://github.com/microsoftexpert/terraform-azuread-access-package?ref=v1.0.0"

  display_name = "Marketing Campaign Access"
  description  = "Access to marketing campaign resources for the duration of the campaign."
  catalog_id   = module.marketing_catalog.object_id

  assignment_policies = {
    direct = {
      display_name = "Administrator direct assignment"
      description  = "Only administrators can assign this package; no self-service requests."
    }
  }
}
```

---

## 🔌 Cross-Module Contract

### Consumes

| Input | Type | Source module |
|---|---|---|
| `catalog_id` | `string` | `terraform-azuread-access-package-catalog.object_id` |
| `resource_associations[*].resource_origin_id` | `string` | `terraform-azuread-group.object_id`, `terraform-azuread-application.object_id`, or any origin-system resource ID |
| `assignment_policies[*].*.object_id` | `string` | `terraform-azuread-user.object_id`, `terraform-azuread-group.object_id` (policy requestors / approvers / reviewers) |

### Emits

| Output | Description | Consumed by |
|---|---|---|
| `object_id` | Object ID of the access package (**primary**) | Assignment automation, reporting, downstream governance |
| `id` | Alias of `object_id` | Convenience |
| `display_name` | Access package display name | Logging, audit |
| `catalog_id` | Catalog the package belongs to | Cross-checks, audit |
| `assignment_policy_ids` | `map` of policy IDs keyed by input map key | Policy reference, audit |
| `resource_catalog_association_ids` | `map` of catalog association IDs (`{catalog_id}/{resource_origin_id}`) | Audit, import correlation |
| `resource_package_association_ids` | `map` of package association IDs | Audit |

> No credential, password, or certificate outputs exist for this resource family — access packages carry no secrets, so there are **no `sensitive` outputs**.

---

## 📚 Example Library

<details>
<summary><strong>1 · Minimal</b> — smallest call that creates a real resource</summary>

```hcl
module "minimal" {
  source = "git::https://github.com/microsoftexpert/terraform-azuread-access-package?ref=v1.0.0"

  display_name = "Read-only Reporting Access"
  description  = "Access package for read-only reporting users."
  catalog_id   = module.catalog.object_id

  assignment_policies = {
    direct = {
      display_name = "Direct assignment only"
      description  = "Administrator direct assignment; no self-service."
    }
  }
}
```
</details>

<details>
<summary><strong>2 · Hidden package</b> — administratively assigned, not browsable</summary>

```hcl
module "hidden" {
  source = "git::https://github.com/microsoftexpert/terraform-azuread-access-package?ref=v1.0.0"

  display_name = "Privileged Tooling Access"
  description  = "Hidden from the My Access portal; assigned by administrators only."
  catalog_id   = module.catalog.object_id
  hidden       = true # default is false (visible)

  assignment_policies = {
    direct = {
      display_name = "Admin direct assignment"
      description  = "Administrator direct assignment only."
    }
  }
}
```
</details>

<details>
<summary><strong>3 · Self-service request (scope_type)</b> — let directory members request access</summary>

```hcl
module "self_service" {
  source = "git::https://github.com/microsoftexpert/terraform-azuread-access-package?ref=v1.0.0"

  display_name = "Self-Service App Access"
  description  = "Any directory member may request access."
  catalog_id   = module.catalog.object_id

  assignment_policies = {
    open_request = {
      display_name = "Directory members may request"
      description  = "Open to all internal users."
      requestor_settings = {
        scope_type        = "AllExistingDirectoryMemberUsers"
        requests_accepted = true
      }
    }
  }
}
```

> ℹ️ The default `scope_type` is `"NoSubjects"` (secure default — nobody can request until a scope is set).
</details>

<details>
<summary><strong>4 · Specific requestors</b> — limit who can request to named subjects</summary>

```hcl
module "specific_requestors" {
  source = "git::https://github.com/microsoftexpert/terraform-azuread-access-package?ref=v1.0.0"

  display_name = "Finance Tooling"
  description  = "Only the finance group may request."
  catalog_id   = module.catalog.object_id

  assignment_policies = {
    finance_only = {
      display_name = "Finance group requestors"
      description  = "Scoped to a specific directory group."
      requestor_settings = {
        scope_type        = "SpecificDirectorySubjects"
        requests_accepted = true
        requestor = [
          {
            subject_type = "groupMembers"
            object_id    = module.finance_group.object_id
          }
        ]
      }
    }
  }
}
```
</details>

<details>
<summary><strong>5 · Single-stage approval</b> — require one approver before access is granted</summary>

```hcl
module "single_approval" {
  source = "git::https://github.com/microsoftexpert/terraform-azuread-access-package?ref=v1.0.0"

  display_name = "Approved App Access"
  description  = "Requires manager approval."
  catalog_id   = module.catalog.object_id

  assignment_policies = {
    approved = {
      display_name = "Manager-approved request"
      description  = "Self-service request with single-stage approval."
      requestor_settings = {
        scope_type        = "AllExistingDirectoryMemberUsers"
        requests_accepted = true
      }
      approval_settings = {
        approval_required                = true
        requestor_justification_required = true
        approval_stage = [
          {
            approval_timeout_in_days        = 14
            approver_justification_required = true
            primary_approver = [
              { subject_type = "requestorManager" }
            ]
          }
        ]
      }
    }
  }
}
```
</details>

<details>
<summary><strong>6 · Two-stage approval with alternative approvers</strong></summary>

```hcl
module "two_stage_approval" {
  source = "git::https://github.com/microsoftexpert/terraform-azuread-access-package?ref=v1.0.0"

  display_name = "High-Sensitivity Access"
  description  = "Two-stage approval with escalation fallback."
  catalog_id   = module.catalog.object_id

  assignment_policies = {
    escalated = {
      display_name = "Two-stage escalated approval"
      description  = "Manager then resource owner; alternative approver after timeout."
      requestor_settings = {
        scope_type        = "AllExistingDirectoryMemberUsers"
        requests_accepted = true
      }
      approval_settings = {
        approval_required = true
        approval_stage = [
          {
            approval_timeout_in_days            = 7
            alternative_approval_enabled        = true
            enable_alternative_approval_in_days = 3
            primary_approver = [
              { subject_type = "requestorManager" }
            ]
            alternative_approver = [
              {
                subject_type = "groupMembers"
                object_id    = module.security_group.object_id
                backup       = true
              }
            ]
          },
          {
            approval_timeout_in_days = 7
            primary_approver = [
              {
                subject_type = "singleUser"
                object_id    = module.resource_owner.object_id
              }
            ]
          }
        ]
      }
    }
  }
}
```
</details>

<details>
<summary><strong>7 · Expiration & extension</b> — time-bound assignments</summary>

```hcl
module "time_bound" {
  source = "git::https://github.com/microsoftexpert/terraform-azuread-access-package?ref=v1.0.0"

  display_name = "Contractor Access (90 days)"
  description  = "Expires after 90 days; extension permitted."
  catalog_id   = module.catalog.object_id

  assignment_policies = {
    contractor = {
      display_name      = "90-day contractor access"
      description       = "Time-bound with extension allowed."
      duration_in_days  = 90
      extension_enabled = true
      requestor_settings = {
        scope_type        = "AllExistingDirectoryMemberUsers"
        requests_accepted = true
      }
    }
  }
}
```

> ℹ️ Use **either** `duration_in_days` **or** `expiration_date` (RFC3339 UTC, e.g. `"2026-12-31T00:00:00Z"`), not both.
</details>

<details>
<summary><strong>8 · Access review campaign</b> — periodic recertification</summary>

```hcl
module "reviewed" {
  source = "git::https://github.com/microsoftexpert/terraform-azuread-access-package?ref=v1.0.0"

  display_name = "Quarterly-Reviewed Access"
  description  = "Self-service with quarterly access reviews."
  catalog_id   = module.catalog.object_id

  assignment_policies = {
    reviewed = {
      display_name = "Quarterly review"
      description  = "Reviewed by named reviewers every quarter."
      requestor_settings = {
        scope_type        = "AllExistingDirectoryMemberUsers"
        requests_accepted = true
      }
      assignment_review_settings = {
        enabled                         = true
        review_type                     = "Reviewers"
        review_frequency                = "quarterly"
        duration_in_days                = 7
        access_review_timeout_behavior  = "removeAccess"
        approver_justification_required = true
        access_recommendation_enabled   = true
        reviewer = [
          {
            subject_type = "groupMembers"
            object_id    = module.access_reviewers.object_id
          }
        ]
      }
    }
  }
}
```
</details>

<details>
<summary><strong>9 · Requestor questionnaire</b> — collect justification with localized text</summary>

```hcl
module "questionnaire" {
  source = "git::https://github.com/microsoftexpert/terraform-azuread-access-package?ref=v1.0.0"

  display_name = "Project Access (with questions)"
  description  = "Requestors must answer a business-justification question."
  catalog_id   = module.catalog.object_id

  assignment_policies = {
    with_questions = {
      display_name = "Request with questionnaire"
      description  = "Open request requiring answers."
      requestor_settings = {
        scope_type        = "AllExistingDirectoryMemberUsers"
        requests_accepted = true
      }
      question = [
        {
          sequence = 1
          required = true
          text = {
            default_text = "What project requires this access?"
            localized_text = [
              { language_code = "fr-FR", content = "Quel projet nécessite cet accès ?" }
            ]
          }
        },
        {
          sequence = 2
          required = true
          text     = { default_text = "Select your business unit" }
          choice = [
            {
              actual_value  = "lending"
              display_value = { default_text = "Lending Operations" }
            },
            {
              actual_value  = "risk"
              display_value = { default_text = "Risk & Compliance" }
            }
          ]
        }
      ]
    }
  }
}
```
</details>

<details>
<summary><strong>10 · Resource associations</b> — attach a group and an application</summary>

```hcl
module "with_resources" {
  source = "git::https://github.com/microsoftexpert/terraform-azuread-access-package?ref=v1.0.0"

  display_name = "App + Group Bundle"
  description  = "Grants membership of a group and access to an application."
  catalog_id   = module.catalog.object_id

  assignment_policies = {
    direct = {
      display_name = "Direct assignment"
      description  = "Administrator direct assignment."
    }
  }

  resource_associations = {
    sales_group = {
      resource_origin_id     = module.sales_group.object_id
      resource_origin_system = "AadGroup"
      access_type            = "Member"
    }
    crm_app = {
      resource_origin_id     = module.crm_app.object_id
      resource_origin_system = "AadApplication"
      access_type            = "Member"
    }
  }
}
```

> ⚠️ Adding resources requires the Terraform SP to be a **Catalog owner** on the catalog (see Graph API Permissions).
</details>

<details>
<summary><strong>11 · Production-ready</b> — realistic -compliant configuration</summary>

```hcl
module "production" {
  source = "git::https://github.com/microsoftexpert/terraform-azuread-access-package?ref=v1.0.0"

  display_name = "Loan Origination App Access"
  description  = "Governed access to the loan-origination application and its supporting group."
  catalog_id   = module.lending_catalog.object_id

  assignment_policies = {
    employee_request = {
      display_name      = "Employee request (approved, reviewed, 180d)"
      description       = "Internal employees request access; approved and reviewed semi-annually."
      duration_in_days  = 180
      extension_enabled = true

      requestor_settings = {
        scope_type        = "AllExistingDirectoryMemberUsers"
        requests_accepted = true
      }

      approval_settings = {
        approval_required                = true
        approval_required_for_extension  = true
        requestor_justification_required = true
        approval_stage = [
          {
            approval_timeout_in_days        = 14
            approver_justification_required = true
            primary_approver                = [{ subject_type = "requestorManager" }]
          }
        ]
      }

      assignment_review_settings = {
        enabled                         = true
        review_type                     = "Reviewers"
        review_frequency                = "halfyearly"
        duration_in_days                = 14
        access_review_timeout_behavior  = "removeAccess"
        approver_justification_required = true
        access_recommendation_enabled   = true
        reviewer                        = [{ subject_type = "groupMembers", object_id = module.lending_reviewers.object_id }]
      }
    }
  }

  resource_associations = {
    loan_app = {
      resource_origin_id     = module.loan_app.object_id
      resource_origin_system = "AadApplication"
      access_type            = "Member"
    }
    loan_group = {
      resource_origin_id     = module.loan_users_group.object_id
      resource_origin_system = "AadGroup"
      access_type            = "Member"
    }
  }
}
```
</details>

<details>
<summary><strong>12 · Hardened</b> — most secure variant, every guardrail on</summary>

```hcl
module "hardened" {
  source = "git::https://github.com/microsoftexpert/terraform-azuread-access-package?ref=v1.0.0"

  display_name = "Privileged Production Access"
  description  = "Tightly governed, hidden, short-lived, dual-stage approval, frequent reviews."
  catalog_id   = module.privileged_catalog.object_id
  hidden       = true

  assignment_policies = {
    privileged = {
      display_name      = "Privileged request (30d, dual approval, monthly review)"
      description       = "Specific requestors only; two-stage approval; monthly review removing access on timeout."
      duration_in_days  = 30
      extension_enabled = false

      requestor_settings = {
        scope_type        = "SpecificDirectorySubjects"
        requests_accepted = true
        requestor         = [{ subject_type = "groupMembers", object_id = module.eligible_admins.object_id }]
      }

      approval_settings = {
        approval_required                = true
        approval_required_for_extension  = true
        requestor_justification_required = true
        approval_stage = [
          {
            approval_timeout_in_days            = 3
            approver_justification_required     = true
            alternative_approval_enabled        = true
            enable_alternative_approval_in_days = 1
            primary_approver                    = [{ subject_type = "requestorManager" }]
            alternative_approver                = [{ subject_type = "groupMembers", object_id = module.security_team.object_id, backup = true }]
          },
          {
            approval_timeout_in_days        = 3
            approver_justification_required = true
            primary_approver                = [{ subject_type = "groupMembers", object_id = module.security_team.object_id }]
          }
        ]
      }

      assignment_review_settings = {
        enabled                         = true
        review_type                     = "Reviewers"
        review_frequency                = "monthly"
        duration_in_days                = 3
        access_review_timeout_behavior  = "removeAccess"
        approver_justification_required = true
        access_recommendation_enabled   = true
        reviewer                        = [{ subject_type = "groupMembers", object_id = module.security_team.object_id }]
      }
    }
  }

  resource_associations = {
    prod_admin_group = {
      resource_origin_id     = module.prod_admin_group.object_id
      resource_origin_system = "AadGroup"
      access_type            = "Owner"
    }
  }

  timeouts = {
    create = "10m"
    delete = "10m"
  }
}
```
</details>

<details>
<summary><strong>13 · <code>for_each</code> at scale</b> — many policies driven from a map(object)</summary>

```hcl
locals {
  # Stable string keys — NEVER renamed once applied (renaming destroys & recreates the policy).
  package_policies = {
    internal_request = {
      display_name       = "Internal self-service"
      description        = "Internal directory members may request."
      requestor_settings = { scope_type = "AllExistingDirectoryMemberUsers", requests_accepted = true }
    }
    external_request = {
      display_name       = "External (connected org) request"
      description        = "Connected-organization members may request."
      requestor_settings = { scope_type = "AllConfiguredConnectedOrganizationSubjects", requests_accepted = true }
    }
    admin_direct = {
      display_name       = "Administrator direct assignment"
      description        = "Direct assignment only; no requests."
      requestor_settings = { scope_type = "NoSubjects", requests_accepted = false }
    }
  }
}

module "at_scale" {
  source = "git::https://github.com/microsoftexpert/terraform-azuread-access-package?ref=v1.0.0"

  display_name        = "Multi-Policy Access Package"
  description         = "One package, three request channels."
  catalog_id          = module.catalog.object_id
  assignment_policies = local.package_policies
}

# Correlate outputs back to the same keys:
output "policy_ids" {
  value = module.at_scale.assignment_policy_ids
  # => { internal_request = "...", external_request = "...", admin_direct = "..." }
}
```
</details>

<details>
<summary><strong>14 · End-to-end composition (mandatory)</b> — full cross-module wiring</summary>

```hcl
# 1) Upstream: catalog (keystone dependency)
module "catalog" {
  source       = "git::https://github.com/microsoftexpert/terraform-azuread-access-package-catalog?ref=v1.0.0"
  display_name = "Lending Catalog"
  description  = "Catalog for lending application entitlements."
}

# 2) Upstream: resources to be granted
module "loan_app" {
  source       = "git::https://github.com/microsoftexpert/terraform-azuread-application?ref=v1.0.0"
  display_name = "Loan Origination App"
}

module "loan_group" {
  source       = "git::https://github.com/microsoftexpert/terraform-azuread-group?ref=v1.0.0"
  display_name = "loan-origination-users"
}

module "reviewers" {
  source       = "git::https://github.com/microsoftexpert/terraform-azuread-group?ref=v1.0.0"
  display_name = "lending-access-reviewers"
}

# 3) This module: access package wired to all of the above
module "loan_access_package" {
  source = "git::https://github.com/microsoftexpert/terraform-azuread-access-package?ref=v1.0.0"

  display_name = "Loan Origination Access"
  description  = "Governed access to the loan-origination app and its user group."
  catalog_id   = module.catalog.object_id # <= upstream catalog object_id

  assignment_policies = {
    employee = {
      display_name       = "Employee request"
      description        = "Approved, reviewed, 180-day access."
      duration_in_days   = 180
      requestor_settings = { scope_type = "AllExistingDirectoryMemberUsers", requests_accepted = true }
      approval_settings = {
        approval_required = true
        approval_stage    = [{ approval_timeout_in_days = 14, primary_approver = [{ subject_type = "requestorManager" }] }]
      }
      assignment_review_settings = {
        enabled          = true
        review_type      = "Reviewers"
        review_frequency = "halfyearly"
        duration_in_days = 14
        reviewer         = [{ subject_type = "groupMembers", object_id = module.reviewers.object_id }]
      }
    }
  }

  resource_associations = {
    app   = { resource_origin_id = module.loan_app.object_id, resource_origin_system = "AadApplication" }
    group = { resource_origin_id = module.loan_group.object_id, resource_origin_system = "AadGroup" }
  }
}

# 4) Downstream consumers
output "access_package_object_id" {
  value = module.loan_access_package.object_id
}
```
</details>

---

## 📥 Inputs

| Name | Type | Default | Required |
|---|---|:---:|:---:|
| `display_name` | `string` | — | ✅ |
| `catalog_id` | `string` | — | ✅ |
| `description` | `string` | — | ✅ |
| `hidden` | `bool` | `false` | — |
| `assignment_policies` | `map(object({...}))` | `{}` | — |
| `resource_associations` | `map(object({...}))` | `{}` | — |
| `timeouts` | `object({...})` | `{}` | — |

<details>
<summary><strong>Full <code>assignment_policies</code> object schema</strong></summary>

```hcl
map(object({
 display_name = string
 description = string
 duration_in_days = optional(number)
 expiration_date = optional(string) # RFC3339 UTC
 extension_enabled = optional(bool)

 requestor_settings = optional(object({
 scope_type = optional(string, "NoSubjects") # secure default: nobody can request
 requests_accepted = optional(bool)
 requestor = optional(list(object({
 subject_type = string
 object_id = optional(string)
 })), [])
 }))

 approval_settings = optional(object({
 approval_required = optional(bool)
 approval_required_for_extension = optional(bool)
 requestor_justification_required = optional(bool)
 approval_stage = optional(list(object({
 approval_timeout_in_days = number # required per stage
 approver_justification_required = optional(bool)
 alternative_approval_enabled = optional(bool)
 enable_alternative_approval_in_days = optional(number)
 primary_approver = optional(list(object({
 subject_type = string
 object_id = optional(string)
 backup = optional(bool)
 })), [])
 alternative_approver = optional(list(object({
 subject_type = string
 object_id = optional(string)
 backup = optional(bool)
 })), [])
 })), [])
 }))

 assignment_review_settings = optional(object({
 enabled = optional(bool)
 review_type = optional(string) # Manager | Reviewers | Self
 review_frequency = optional(string) # weekly | monthly | quarterly | halfyearly | annual
 duration_in_days = optional(number)
 starting_on = optional(string) # RFC3339 UTC; immutable once created
 access_review_timeout_behavior = optional(string) # keepAccess | removeAccess | acceptAccessRecommendation
 approver_justification_required = optional(bool)
 access_recommendation_enabled = optional(bool)
 reviewer = optional(list(object({
 subject_type = string
 object_id = optional(string)
 backup = optional(bool)
 })), [])
 }))

 question = optional(list(object({
 sequence = optional(number)
 required = optional(bool)
 text = object({
 default_text = string
 localized_text = optional(list(object({
 language_code = string
 content = string
 })), [])
 })
 choice = optional(list(object({
 actual_value = string
 display_value = object({
 default_text = string
 localized_text = optional(list(object({
 language_code = string
 content = string
 })), [])
 })
 })), [])
 })), [])
}))
```

**Validated enums** (`error_message` lists all legal values):
- `requestor_settings.scope_type` — `AllConfiguredConnectedOrganizationSubjects`, `AllExistingConnectedOrganizationSubjects`, `AllExistingDirectoryMemberUsers`, `AllExistingDirectorySubjects`, `AllExternalSubjects`, `NoSubjects`, `SpecificConnectedOrganizationSubjects`, `SpecificDirectorySubjects`
- `subject_type` (requestor / primary_approver / alternative_approver / reviewer) — `singleUser`, `groupMembers`, `connectedOrganizationMembers`, `requestorManager`, `internalSponsors`, `externalSponsors`
- `assignment_review_settings.review_type` — `Manager`, `Reviewers`, `Self`
- `assignment_review_settings.review_frequency` — `weekly`, `monthly`, `quarterly`, `halfyearly`, `annual`
- `assignment_review_settings.access_review_timeout_behavior` — `keepAccess`, `removeAccess`, `acceptAccessRecommendation`
</details>

<details>
<summary><strong>Full <code>resource_associations</code> object schema</strong></summary>

```hcl
map(object({
 resource_origin_id = string # e.g. an azuread_group object_id
 resource_origin_system = string # "AadGroup", "AadApplication", "SharePointOnline",...
 access_type = optional(string, "Member") # "Member" or "Owner"
}))
```

- **Validated enum:** `access_type` ∈ { `Member`, `Owner` }.
- `resource_origin_id` and `resource_origin_system` must both be non-empty.
- Each map entry produces **both** a catalog association and a package association under the same key.
- All three fields are **immutable** — changing any forces destroy/recreate of the associations.
</details>

<details>
<summary><strong>Full <code>timeouts</code> object schema</strong></summary>

```hcl
object({
 create = optional(string)
 read = optional(string)
 update = optional(string)
 delete = optional(string)
})
```
Applied to the `azuread_access_package` resource only.
</details>

---

## 🧾 Outputs

| Output | Type | Sensitive | Description |
|---|---|:---:|---|
| `object_id` | `string` | — | **Primary.** Object ID of the access package |
| `id` | `string` | — | Alias of `object_id` |
| `display_name` | `string` | — | Access package display name |
| `catalog_id` | `string` | — | Catalog the package belongs to |
| `assignment_policy_ids` | `map(string)` | — | Policy IDs keyed by `assignment_policies` keys |
| `resource_catalog_association_ids` | `map(string)` | — | Catalog association IDs keyed by `resource_associations` keys |
| `resource_package_association_ids` | `map(string)` | — | Package association IDs keyed by `resource_associations` keys |

> ℹ️ **No sensitive or write-only outputs.** Unlike application/service-principal modules, access packages carry no credentials, so nothing here is marked `sensitive`.

---

## 🧠 Architecture Notes

**Catalog→package association ordering.** Entitlement Management requires a resource to be associated with the **catalog** before it can be associated with the **package**. This module models a single `resource_associations` map; each entry produces both resources, and the package association references the catalog association's `.id`. Terraform's dependency graph therefore creates them in the correct order automatically — no `depends_on` needed.

**The `for_each` over `map(object(...))` pattern — key stability matters.**
- Every child collection (`assignment_policies`, both association resources) uses `for_each` over a caller-supplied `map(object(...))`, **never `count`**. The map **key** is the resource's stable Terraform identity.
- **Renaming a key is a destroy + recreate.** Terraform sees `policies["old"]` removed and `policies["new"]` added — it does not know they're the same policy. Choose semantic, durable keys (`employee_request`, `admin_direct`) and never rename them once applied. To change a policy's *content*, edit the object under the same key.
- **Adding/removing one entry does not churn the others** — `for_each` keys each resource independently (the central reason `count` is banned: list re-indexing would recreate unrelated resources).
- Output maps are keyed by the **same** input keys, so `module.x.assignment_policy_ids["employee_request"]` round-trips cleanly.

**`nonsensitive` usage.** None of this module's maps are sensitive (access packages hold no secrets), so `for_each` iterates the keys directly without `nonsensitive`. **If** you ever drive `assignment_policies` or `resource_associations` keys from a value Terraform has marked sensitive (e.g. derived from a sensitive output), wrap only the **for_each expression** — `for_each = nonsensitive(var.x)` — never the resource bodies, and only after confirming the *keys* themselves are not secret. Keys appear in plan output and state addresses, so a genuinely secret key is a design smell, not a `nonsensitive` candidate.

**Secure defaults.** `requestor_settings.scope_type` defaults to `"NoSubjects"` and `hidden` defaults to `false`. A package created without explicit requestor configuration is request-less by default — access must be deliberately opened.

---

## 🧱 Design Principles

- **Type is the contract** — deeply-typed `object` schemas mirror the provider block structure exactly; a fat-fingered nested key is a plan-time type error, not a 400 at apply.
- **`optional` with safe defaults** everywhere the provider treats a field as optional; required fields have no default so omission fails fast.
- **`validation {}` for every closed value set** — five enums, with `error_message`s that list all legal values. `resource_origin_system` is intentionally *not* validated (the provider documents it as open-ended).
- **`main.tf` is a total renderer** — `dynamic` blocks for every optional/repeating block, `try(x, null)` on every optional nested field; the renderer never errors on an absent key.
- **One primary resource named `this`**, child collections by role, `for_each` only.
- **Tenant-scoped** — no `resource_group_name`; primary output is `object_id`.
- **No `tags`** — none of the four resources in this family support tags.

---

## 🚀 Runbook

```powershell
cd C:\GitHubCode\newazureadmodules\terraform-azuread-access-package
terraform init -backend=false
terraform validate
terraform fmt -check
```

> ⚠️ **No `plan` / `apply` offline.** azuread modules require live tenant credentials (tenant_id, client_id, and a client secret or certificate) plus the Graph API permissions above. The offline gate (`init -backend=false` + `validate` + `fmt -check`) confirms structural correctness; functional testing requires a non-production tenant with an eligible license and a Catalog-owner Terraform SP.

---

## 🧪 Testing

- ✅ `terraform init -backend=false` — succeeds
- ✅ `terraform validate` — **Success! The configuration is valid.**
- ✅ `terraform fmt -check` — clean (exit 0)
- 🔬 Live functional testing: apply into a non-production tenant with `EntitlementManagement.ReadWrite.All` + Catalog owner; verify policy/approval/review behavior in the **My Access** portal before promoting.

---

## 💬 Example Output

```text
Apply complete! Resources: 4 added, 0 changed, 0 destroyed.

Outputs:

object_id = "11111111-2222-3333-4444-555555555555"
display_name = "Loan Origination Access"
catalog_id = "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"
assignment_policy_ids = {
 "employee" = "66666666-7777-8888-9999-000000000000"
}
resource_package_association_ids = {
 "app" = "..."
 "group" = "..."
}
```

---

## 🔍 Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| `403 Forbidden` / `Insufficient privileges` on the access package or policies | Terraform SP lacks `EntitlementManagement.ReadWrite.All` (admin-consented) | Grant + admin-consent the **Application** permission; re-run after consent propagates |
| `403` specifically on **resource associations** while the package/policies succeed | App permission does **not** cover *managing resources in catalogs* | Add the Terraform SP as **Catalog owner** on the catalog (see Graph API Permissions) |
| `Access denied` even as Global Admin in a fresh tenant | No eligible license (Entra ID Governance / P2 / EMS E5) | Assign an eligible license; allow **up to 8 hours** for a new/renewed license to propagate |
| Resource association fails with a 404 on the catalog or origin resource | Graph **eventual consistency** — upstream object not yet replicated | Re-run apply after a short delay; ensure the catalog/group/app modules apply first |
| `catalog_resource_association_id` invalid / package association fails | Catalog association not created first | This module orders them automatically; if hand-wiring, create the catalog association before the package association |
| Plan wants to **destroy + recreate** a policy you only renamed | You changed a `for_each` **map key** | Keys are identities — restore the original key and edit the object's *contents* instead |
| Plan wants to recreate associations after editing one | `resource_origin_id` / `resource_origin_system` / `access_type` changed (all immutable) | Expected; these force replacement by design |
| Cannot change `catalog_id` without recreation | An access package cannot be moved between catalogs | Expected — create a new package in the target catalog |
| `terraform destroy` fails on the access package | Active assignments still exist | Drain/remove assignments first, then destroy |
| A group/app/SharePoint resource won't attach | On-prem AD groups, distribution groups, SP document libraries, and PMA-only apps are ineligible | Use an Entra **security group** to front the resource (especially for SharePoint content) |
| `access review` start date won't update | `assignment_review_settings.starting_on` is immutable once the campaign exists | Leave it unset (defaults to now) or recreate the policy |

---

## 🔗 Related Docs

- [Microsoft Entra entitlement management overview](https://learn.microsoft.com/entra/id-governance/entitlement-management-overview)
- [Create an access package](https://learn.microsoft.com/entra/id-governance/entitlement-management-access-package-create)
- [Change request & approval settings](https://learn.microsoft.com/entra/id-governance/entitlement-management-access-package-request-policy)
- [Troubleshoot entitlement management](https://learn.microsoft.com/entra/id-governance/entitlement-management-troubleshoot)
- [Microsoft Graph permissions reference — EntitlementManagement](https://learn.microsoft.com/graph/permissions-reference)
- [Terraform: `azuread_access_package`](https://registry.terraform.io/providers/hashicorp/azuread/latest/docs/resources/access_package)
- [Terraform: `azuread_access_package_assignment_policy`](https://registry.terraform.io/providers/hashicorp/azuread/latest/docs/resources/access_package_assignment_policy)
- Sibling module: `terraform-azuread-access-package-catalog` (keystone dependency)

---

> 💙 *"Infrastructure as Code should be standardized, consistent, and secure."*
