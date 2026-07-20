# SCOPE — terraform-azuread-access-package

## Design intent
Manages an Azure AD Entitlement Management access package together with its assignment
policies and resource associations behind one module boundary. Primary resource is
`azuread_access_package`, named `this`. This is a **composite** module: one keystone
resource plus three `for_each` child collections keyed by caller-supplied stable strings.

## In scope
- `azuread_access_package` — primary (`this`)
- `azuread_access_package_assignment_policy` — `for_each` over `var.assignment_policies`
- `azuread_access_package_resource_catalog_association` — `for_each` over `var.resource_associations`
- `azuread_access_package_resource_package_association` — `for_each` over `var.resource_associations`

## Out of scope / consumed by ID
- `azuread_access_package_catalog` — created by `terraform-azuread-access-package-catalog`,
  consumed here via the `catalog_id` input.
- The directory objects referenced by resource associations (groups, applications,
  SharePoint sites) and by policy subjects (users, groups) — consumed by object ID only.
  This module does not create them.

### Data sources
- None. The inventory listed `data.azuread_access_package` and
  `data.azuread_access_package_catalog`, but this is a **creation** module: the catalog
  arrives as a resolved `catalog_id` per the Consumes contract below, so a name-resolution
  data source would be dead code. Omitted deliberately (see Design decisions).

## Consumes
| Input | Type | Source module |
|---|---|---|
| `catalog_id` | string | `terraform-azuread-access-package-catalog.object_id` |
| `resource_associations[*].resource_origin_id` | string | `terraform-azuread-group.object_id`, `terraform-azuread-application.object_id`, or any origin-system resource ID |
| `assignment_policies[*].*.object_id` | string | `terraform-azuread-user.object_id`, `terraform-azuread-group.object_id` (policy subjects: requestors, approvers, reviewers) |

## Graph API permissions required
| Permission | Type | App role ID | Admin consent | Required for |
|---|---|---|---|---|
| `EntitlementManagement.ReadWrite.All` | Application | `9acd699f-1e81-4958-b001-93b1d2506e19` | Yes | Creating/managing the access package, its assignment policies, and all resource associations |
| `EntitlementManagement.Read.All` | Application | `c74fd47d-ed3c-45c3-9a9e-b8676de685d2` | Yes | Read-only consumers (e.g. drift detection); not required for `apply` |

> ⚠️ The Terraform service principal must hold `EntitlementManagement.ReadWrite.All`
> (admin-consented) before `apply`. Without it, every call returns 403.
>
> ⚠️ **Catalog owner role also required for resource associations.** Per Microsoft Learn,
> an application holding the `EntitlementManagement.ReadWrite.All` *application* permission can
> manage access packages and policies tenant-wide, **except managing resources in catalogs**.
> Adding resources to a catalog (`azuread_access_package_resource_catalog_association`) requires
> the SP to additionally be a **Catalog owner** on the target catalog. Grant this on the catalog
> created by `terraform-azuread-access-package-catalog` before applying `resource_associations`.

## Emits
| Output | Description | Consumed by |
|---|---|---|
| `object_id` | Object ID of `azuread_access_package` (primary) | Assignment automation, reporting, downstream governance wiring |
| `id` | Same value as `object_id` | Convenience alias |
| `display_name` | Access package display name | Logging, audit, portal references |
| `catalog_id` | Catalog the package belongs to | Cross-checks, audit |
| `assignment_policy_ids` | Map of policy IDs keyed by input map key | Policy reference, audit |
| `resource_catalog_association_ids` | Map of catalog association IDs (`{catalog_id}/{resource_origin_id}`) keyed by input map key | Audit, manual import correlation |
| `resource_package_association_ids` | Map of package association IDs keyed by input map key | Audit |

> No credential, password, or certificate outputs exist for this resource family — access
> packages carry no secrets, so there are no `sensitive` outputs.

## Provider gotchas
- **Catalog must exist first** — use `terraform-azuread-access-package-catalog` and wire its
  `object_id` into `catalog_id`. Access packages cannot be created in an unpublished catalog.
- **Catalog association before package association** — the provider requires the resource to
  be associated with the *catalog* before it can be associated with the *package*. This module
  enforces the ordering: the package association references the catalog association's `.id`, so
  Terraform creates them in the correct order automatically.
- **Immutable association fields** — `resource_origin_id`, `resource_origin_system`,
  `access_type`, and `catalog_resource_association_id` all force destroy/recreate when changed.
- **Active assignments block deletion** — an access package cannot be deleted while it has
  active assignments. Drain assignments before `terraform destroy`.
- **`assignment_review_settings.starting_on` is immutable** once an access review campaign has
  been created — changing it after creation is rejected by the API.
- **Governance / P2 licensing required** — Entitlement Management requires Microsoft Entra ID
  Governance (or Entra Suite / EMS E5); some capabilities also operate under Entra ID P2. Not
  available on P1 or free tiers; `apply` fails in tenants without an eligible license. A newly
  applied or renewed license can take **up to 8 hours** to become visible to the API. If the
  license expires, new requests and access reviews stop processing.
- **Resource eligibility limits** — on-premises AD groups, Exchange distribution groups,
  SharePoint document libraries/documents, and Personal-Microsoft-Account-only apps cannot be
  added as resources. For SharePoint content, front it with an Entra security group instead.
- **Catalog is immutable** — an access package cannot be moved to a different catalog after
  creation; changing `catalog_id` forces destroy/recreate.
- **Approval workflows are intricate** — `approval_settings` interacts with `requestor_settings`
  (e.g. self-approval, alternative approvers, justification). Test in a non-production tenant.
- **Graph eventual consistency** — allow replication time after catalog/resource creation
  before associations resolve; transient 404s on freshly created upstream objects are normal.

## Design decisions
- **Composite boundary**: the access package is meaningless without at least one assignment
  policy, and resource associations are intrinsically two-step (catalog then package). Grouping
  all four resources behind one module gives callers a single, ordered, total contract instead
  of forcing them to hand-wire the catalog→package association ordering.
- **Single `resource_associations` map drives both association resources**: one caller-supplied
  entry produces both the catalog association and the package association under the same
  `for_each` key. This guarantees 1:1 correspondence and enforces ordering via reference, and
  keeps the caller from having to thread the catalog association ID back into a second map.
- **`for_each` keys are caller-supplied stable strings** (never `count`): adding or removing one
  policy or association does not re-index the others, avoiding spurious destroy/recreate churn.
- **`catalog_id` is a required input, not a data-source lookup**: the cross-module contract
  resolves the catalog by `object_id` (the Consumes table), so name resolution adds no value and
  would introduce an either/or ambiguity. The inventory's read-only data sources were omitted.
- **Secure default `scope_type = "NoSubjects"`**: when a caller supplies `requestor_settings`
  without a scope, no one can request access until a scope is explicitly chosen.
- **No `tags`**: none of the four resources in this family support tags (verified against the
  provider schema), so no `tags` variable is exposed — only the universal `timeouts` tail.
- **Primary output is `object_id`** per the azuread standard (the access package resource exports
  `id`; this module surfaces it as both `object_id` and `id`).
