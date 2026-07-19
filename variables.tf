###############################################################################
# tf_mod_azuread_access_package — variables
#
# Composite module managing an Azure AD Entitlement Management access package:
# - azuread_access_package (primary, "this")
# - azuread_access_package_assignment_policy (for_each child)
# - azuread_access_package_resource_catalog_association (for_each child)
# - azuread_access_package_resource_package_association (for_each child)
#
# Variable order (composite): display_name -> parent identity refs ->
# per-collection config maps -> timeouts.
###############################################################################

variable "display_name" {
 description = "The display name of the access package, shown to requestors in the My Access portal."
 type = string

 validation {
 condition = length(trimspace(var.display_name)) > 0
 error_message = "display_name must be a non-empty string."
 }
}

variable "catalog_id" {
 description = <<-EOT
 The object ID of the Entitlement Management catalog this access package is created in.
 Typically wired from `tf_mod_azuread_access_package_catalog.object_id`. The catalog must
 already exist — access packages cannot be created in a catalog that has not been published.
 This same catalog ID is reused for every resource catalog association created by this module.
 EOT
 type = string

 validation {
 condition = length(trimspace(var.catalog_id)) > 0
 error_message = "catalog_id must be a non-empty string (the catalog object ID)."
 }
}

variable "description" {
 description = "The description of the access package. Required by the provider — describe what access this package grants."
 type = string

 validation {
 condition = length(trimspace(var.description)) > 0
 error_message = "description must be a non-empty string."
 }
}

variable "hidden" {
 description = <<-EOT
 Whether the access package is hidden from the requestor in the My Access portal.
 Defaults to false (visible). Set to true for packages assigned automatically or
 administratively, where self-service request is not intended.
 EOT
 type = bool
 default = false
}

variable "assignment_policies" {
 description = <<-EOT
 Map of assignment policies that govern who can request access, the approval workflow,
 access reviews, and expiration. Keyed by a caller-supplied stable string (the key is the
 `for_each` identity — never change it for an existing policy or it is destroyed/recreated).

 map(object({
 display_name = string # policy display name
 description = string # policy description
 duration_in_days = optional(number) # how many days an assignment is valid
 expiration_date = optional(string) # RFC3339 UTC, e.g. "2026-12-31T00:00:00Z"
 extension_enabled = optional(bool) # allow requestors to extend before expiry

 requestor_settings = optional(object({ # who can request access (omit => provider default)
 scope_type = optional(string, "NoSubjects") # see validation for allowed values
 requests_accepted = optional(bool) # whether new requests are accepted
 requestor = optional(list(object({ # specific requestors (when scope is Specific*)
 subject_type = string # see subject_type validation
 object_id = optional(string) # directory object ID of the subject
 })), [])
 }))

 approval_settings = optional(object({ # approval workflow (omit => no approval block)
 approval_required = optional(bool)
 approval_required_for_extension = optional(bool)
 requestor_justification_required = optional(bool)
 approval_stage = optional(list(object({ # ordered approval stages
 approval_timeout_in_days = number # required per stage
 approver_justification_required = optional(bool)
 alternative_approval_enabled = optional(bool)
 enable_alternative_approval_in_days = optional(number)
 primary_approver = optional(list(object({
 subject_type = string # see subject_type validation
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

 assignment_review_settings = optional(object({ # access review campaign (omit => no reviews)
 enabled = optional(bool)
 review_type = optional(string) # Manager | Reviewers | Self
 review_frequency = optional(string) # weekly | monthly | quarterly | halfyearly | annual
 duration_in_days = optional(number)
 starting_on = optional(string) # RFC3339 UTC; immutable once created
 access_review_timeout_behavior = optional(string) # keepAccess | removeAccess | acceptAccessRecommendation
 approver_justification_required = optional(bool)
 access_recommendation_enabled = optional(bool)
 reviewer = optional(list(object({ # required when review_type = Reviewers
 subject_type = string
 object_id = optional(string)
 backup = optional(bool)
 })), [])
 }))

 question = optional(list(object({ # requestor questionnaire
 sequence = optional(number)
 required = optional(bool)
 text = object({ # required: the question prompt
 default_text = string
 localized_text = optional(list(object({
 language_code = string # e.g. "en-US"
 content = string
 })), [])
 })
 choice = optional(list(object({ # optional multiple-choice answers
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

 NOTE: Approval workflow configuration is complex — test thoroughly in a non-production
 tenant before enabling in production. The default scope_type "NoSubjects" is secure:
 no one can request access until a scope is explicitly configured.
 EOT

 type = map(object({
 display_name = string
 description = string
 duration_in_days = optional(number)
 expiration_date = optional(string)
 extension_enabled = optional(bool)

 requestor_settings = optional(object({
 scope_type = optional(string, "NoSubjects")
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
 approval_timeout_in_days = number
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
 review_type = optional(string)
 review_frequency = optional(string)
 duration_in_days = optional(number)
 starting_on = optional(string)
 access_review_timeout_behavior = optional(string)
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

 default = {}

 # --- scope_type enum ------------------------------------------------------
 validation {
 condition = alltrue([
 for k, v in var.assignment_policies:
 v.requestor_settings == null ? true: contains([
 "AllConfiguredConnectedOrganizationSubjects",
 "AllExistingConnectedOrganizationSubjects",
 "AllExistingDirectoryMemberUsers",
 "AllExistingDirectorySubjects",
 "AllExternalSubjects",
 "NoSubjects",
 "SpecificConnectedOrganizationSubjects",
 "SpecificDirectorySubjects",
 ], v.requestor_settings.scope_type)
 ])
 error_message = "requestor_settings.scope_type must be one of: AllConfiguredConnectedOrganizationSubjects, AllExistingConnectedOrganizationSubjects, AllExistingDirectoryMemberUsers, AllExistingDirectorySubjects, AllExternalSubjects, NoSubjects, SpecificConnectedOrganizationSubjects, SpecificDirectorySubjects."
 }

 # --- subject_type enum (requestors, approvers, reviewers) -----------------
 validation {
 condition = alltrue([
 for st in flatten([
 for k, v in var.assignment_policies: concat(v.requestor_settings == null ? []: [for r in v.requestor_settings.requestor: r.subject_type],
 v.approval_settings == null ? []: flatten([
 for s in v.approval_settings.approval_stage: concat([for a in s.primary_approver: a.subject_type],
 [for a in s.alternative_approver: a.subject_type],)
 ]),
 v.assignment_review_settings == null ? []: [for rv in v.assignment_review_settings.reviewer: rv.subject_type],)
 ]): contains([
 "singleUser",
 "groupMembers",
 "connectedOrganizationMembers",
 "requestorManager",
 "internalSponsors",
 "externalSponsors",
 ], st)
 ])
 error_message = "subject_type (on requestor, primary_approver, alternative_approver, reviewer) must be one of: singleUser, groupMembers, connectedOrganizationMembers, requestorManager, internalSponsors, externalSponsors."
 }

 # --- review_type enum -----------------------------------------------------
 validation {
 condition = alltrue([
 for k, v in var.assignment_policies:
 (v.assignment_review_settings == null || try(v.assignment_review_settings.review_type, null) == null) ? true: contains([
 "Manager",
 "Reviewers",
 "Self",
 ], v.assignment_review_settings.review_type)
 ])
 error_message = "assignment_review_settings.review_type must be one of: Manager, Reviewers, Self."
 }

 # --- review_frequency enum ------------------------------------------------
 validation {
 condition = alltrue([
 for k, v in var.assignment_policies:
 (v.assignment_review_settings == null || try(v.assignment_review_settings.review_frequency, null) == null) ? true: contains([
 "weekly",
 "monthly",
 "quarterly",
 "halfyearly",
 "annual",
 ], v.assignment_review_settings.review_frequency)
 ])
 error_message = "assignment_review_settings.review_frequency must be one of: weekly, monthly, quarterly, halfyearly, annual."
 }

 # --- access_review_timeout_behavior enum ----------------------------------
 validation {
 condition = alltrue([
 for k, v in var.assignment_policies:
 (v.assignment_review_settings == null || try(v.assignment_review_settings.access_review_timeout_behavior, null) == null) ? true: contains([
 "keepAccess",
 "removeAccess",
 "acceptAccessRecommendation",
 ], v.assignment_review_settings.access_review_timeout_behavior)
 ])
 error_message = "assignment_review_settings.access_review_timeout_behavior must be one of: keepAccess, removeAccess, acceptAccessRecommendation."
 }
}

variable "resource_associations" {
 description = <<-EOT
 Map of resources to associate with the access package. Each entry creates BOTH a catalog
 resource association (linking the resource into the catalog) and a package resource
 association (linking the catalog resource into this package) — the provider requires the
 catalog association to exist first, and this module enforces that ordering automatically.
 Keyed by a caller-supplied stable string used as the `for_each` identity.

 map(object({
 resource_origin_id = string # ID of the resource in its origin system
 # (e.g. an azuread_group object_id)
 resource_origin_system = string # origin system, e.g. "AadGroup",
 # "AadApplication", "SharePointOnline"
 access_type = optional(string, "Member") # "Member" or "Owner"
 }))

 NOTE: resource_origin_id, resource_origin_system, and access_type are all immutable —
 changing any of them forces destroy/recreate of the associations.
 EOT

 type = map(object({
 resource_origin_id = string
 resource_origin_system = string
 access_type = optional(string, "Member")
 }))

 default = {}

 # --- access_type enum -----------------------------------------------------
 validation {
 condition = alltrue([
 for k, v in var.resource_associations:
 contains(["Member", "Owner"], v.access_type)
 ])
 error_message = "resource_associations[*].access_type must be either \"Member\" or \"Owner\"."
 }

 validation {
 condition = alltrue([
 for k, v in var.resource_associations:
 length(trimspace(v.resource_origin_id)) > 0 && length(trimspace(v.resource_origin_system)) > 0
 ])
 error_message = "resource_associations[*].resource_origin_id and resource_origin_system must both be non-empty."
 }
}

variable "timeouts" {
 description = "Optional Terraform operation timeouts applied to the access package resource."
 type = object({
 create = optional(string)
 read = optional(string)
 update = optional(string)
 delete = optional(string)
 })
 default = {}
}
