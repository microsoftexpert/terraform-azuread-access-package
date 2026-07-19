###############################################################################
# tf_mod_azuread_access_package — outputs
#
# Primary output is object_id (the universal azuread key). Per-collection maps
# are keyed by the same caller-supplied for_each keys used as input, so callers
# can correlate outputs back to their input map entries.
###############################################################################

output "object_id" {
 description = "The object ID of the access package in Azure AD. Primary key consumed by assignments, reporting, and downstream governance wiring."
 value = azuread_access_package.this.id
}

output "id" {
 description = "The ID of the access package (identical to object_id for this resource)."
 value = azuread_access_package.this.id
}

output "display_name" {
 description = "The display name of the access package."
 value = azuread_access_package.this.display_name
}

output "catalog_id" {
 description = "The object ID of the catalog this access package belongs to."
 value = azuread_access_package.this.catalog_id
}

output "assignment_policy_ids" {
 description = "Map of assignment policy IDs keyed by the caller-supplied assignment_policies map keys."
 value = { for k, v in azuread_access_package_assignment_policy.assignment_policies: k => v.id }
}

output "resource_catalog_association_ids" {
 description = "Map of catalog resource association IDs keyed by the caller-supplied resource_associations map keys. Each ID is {catalog_id}/{resource_origin_id}."
 value = { for k, v in azuread_access_package_resource_catalog_association.resource_catalog_associations: k => v.id }
}

output "resource_package_association_ids" {
 description = "Map of package resource association IDs keyed by the caller-supplied resource_associations map keys."
 value = { for k, v in azuread_access_package_resource_package_association.resource_package_associations: k => v.id }
}
