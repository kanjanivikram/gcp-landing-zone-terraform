# One folder per environment, with an optional Folder Admin group.

resource "google_folder" "environment" {
  for_each = var.names

  display_name        = each.key
  parent              = var.parent
  deletion_protection = var.deletion_protection
}

resource "google_folder_iam_member" "admin" {
  for_each = var.admin_group == null ? toset([]) : var.names

  folder = google_folder.environment[each.key].name
  role   = "roles/resourcemanager.folderAdmin"
  member = "group:${var.admin_group}"
}
