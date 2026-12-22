# ---------------------------------------------------------------------------
# Resource hierarchy
# ---------------------------------------------------------------------------

resource "google_folder" "environment" {
  for_each = var.environment_folders

  display_name = each.key
  parent       = local.org_parent
}

resource "google_folder_iam_member" "folder_admin" {
  for_each = var.folder_admin_group == null ? toset([]) : var.environment_folders

  folder = google_folder.environment[each.key].name
  role   = "roles/resourcemanager.folderAdmin"
  member = "group:${var.folder_admin_group}"
}
