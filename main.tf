###############################################################################
# tf_mod_azuread_access_package — main
#
# Primary resource: azuread_access_package.this
# Child collections (for_each over map(object(...)), keyed by stable string):
# - azuread_access_package_assignment_policy.assignment_policies
# - azuread_access_package_resource_catalog_association.resource_catalog_associations
# - azuread_access_package_resource_package_association.resource_package_associations
#
# Ordering: the package resource association depends on the catalog resource
# association (provider requirement). The reference between them makes Terraform
# create the catalog association first automatically.
###############################################################################

resource "azuread_access_package" "this" {
 display_name = var.display_name
 description = var.description
 catalog_id = var.catalog_id
 hidden = var.hidden

 dynamic "timeouts" {
 for_each = length([for v in values(var.timeouts): v if v != null]) > 0 ? [var.timeouts]: []
 content {
 create = try(timeouts.value.create, null)
 read = try(timeouts.value.read, null)
 update = try(timeouts.value.update, null)
 delete = try(timeouts.value.delete, null)
 }
 }
}

###############################################################################
# Assignment policies — who can request, approval workflow, reviews, expiration
###############################################################################

resource "azuread_access_package_assignment_policy" "assignment_policies" {
 for_each = var.assignment_policies

 access_package_id = azuread_access_package.this.id
 display_name = each.value.display_name
 description = each.value.description
 duration_in_days = try(each.value.duration_in_days, null)
 expiration_date = try(each.value.expiration_date, null)
 extension_enabled = try(each.value.extension_enabled, null)

 dynamic "requestor_settings" {
 for_each = each.value.requestor_settings != null ? [each.value.requestor_settings]: []
 content {
 scope_type = try(requestor_settings.value.scope_type, null)
 requests_accepted = try(requestor_settings.value.requests_accepted, null)

 dynamic "requestor" {
 for_each = try(requestor_settings.value.requestor, [])
 content {
 subject_type = requestor.value.subject_type
 object_id = try(requestor.value.object_id, null)
 }
 }
 }
 }

 dynamic "approval_settings" {
 for_each = each.value.approval_settings != null ? [each.value.approval_settings]: []
 content {
 approval_required = try(approval_settings.value.approval_required, null)
 approval_required_for_extension = try(approval_settings.value.approval_required_for_extension, null)
 requestor_justification_required = try(approval_settings.value.requestor_justification_required, null)

 dynamic "approval_stage" {
 for_each = try(approval_settings.value.approval_stage, [])
 content {
 approval_timeout_in_days = approval_stage.value.approval_timeout_in_days
 approver_justification_required = try(approval_stage.value.approver_justification_required, null)
 alternative_approval_enabled = try(approval_stage.value.alternative_approval_enabled, null)
 enable_alternative_approval_in_days = try(approval_stage.value.enable_alternative_approval_in_days, null)

 dynamic "primary_approver" {
 for_each = try(approval_stage.value.primary_approver, [])
 content {
 subject_type = primary_approver.value.subject_type
 object_id = try(primary_approver.value.object_id, null)
 backup = try(primary_approver.value.backup, null)
 }
 }

 dynamic "alternative_approver" {
 for_each = try(approval_stage.value.alternative_approver, [])
 content {
 subject_type = alternative_approver.value.subject_type
 object_id = try(alternative_approver.value.object_id, null)
 backup = try(alternative_approver.value.backup, null)
 }
 }
 }
 }
 }
 }

 dynamic "assignment_review_settings" {
 for_each = each.value.assignment_review_settings != null ? [each.value.assignment_review_settings]: []
 content {
 enabled = try(assignment_review_settings.value.enabled, null)
 review_type = try(assignment_review_settings.value.review_type, null)
 review_frequency = try(assignment_review_settings.value.review_frequency, null)
 duration_in_days = try(assignment_review_settings.value.duration_in_days, null)
 starting_on = try(assignment_review_settings.value.starting_on, null)
 access_review_timeout_behavior = try(assignment_review_settings.value.access_review_timeout_behavior, null)
 approver_justification_required = try(assignment_review_settings.value.approver_justification_required, null)
 access_recommendation_enabled = try(assignment_review_settings.value.access_recommendation_enabled, null)

 dynamic "reviewer" {
 for_each = try(assignment_review_settings.value.reviewer, [])
 content {
 subject_type = reviewer.value.subject_type
 object_id = try(reviewer.value.object_id, null)
 backup = try(reviewer.value.backup, null)
 }
 }
 }
 }

 dynamic "question" {
 for_each = try(each.value.question, [])
 content {
 sequence = try(question.value.sequence, null)
 required = try(question.value.required, null)

 text {
 default_text = question.value.text.default_text

 dynamic "localized_text" {
 for_each = try(question.value.text.localized_text, [])
 content {
 language_code = localized_text.value.language_code
 content = localized_text.value.content
 }
 }
 }

 dynamic "choice" {
 for_each = try(question.value.choice, [])
 content {
 actual_value = choice.value.actual_value

 display_value {
 default_text = choice.value.display_value.default_text

 dynamic "localized_text" {
 for_each = try(choice.value.display_value.localized_text, [])
 content {
 language_code = localized_text.value.language_code
 content = localized_text.value.content
 }
 }
 }
 }
 }
 }
 }
}

###############################################################################
# Resource associations
#
# Step 1 — link each resource into the catalog (catalog resource association).
# Step 2 — link the catalog resource into this package (package resource
# association). Step 2 references step 1's ID, so Terraform creates the
# catalog association first.
###############################################################################

resource "azuread_access_package_resource_catalog_association" "resource_catalog_associations" {
 for_each = var.resource_associations

 catalog_id = var.catalog_id
 resource_origin_id = each.value.resource_origin_id
 resource_origin_system = each.value.resource_origin_system
}

resource "azuread_access_package_resource_package_association" "resource_package_associations" {
 for_each = var.resource_associations

 access_package_id = azuread_access_package.this.id
 catalog_resource_association_id = azuread_access_package_resource_catalog_association.resource_catalog_associations[each.key].id
 access_type = each.value.access_type
}
