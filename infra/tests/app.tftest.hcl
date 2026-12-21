# Unit tests: `terraform test` from this folder, against a mock provider.
mock_provider "google" {
  mock_resource "google_service_account" {
    defaults = {
      email  = "mock@acme-web.iam.gserviceaccount.com"
      member = "serviceAccount:mock@acme-web.iam.gserviceaccount.com"
      name   = "projects/acme-web/serviceAccounts/mock@acme-web.iam.gserviceaccount.com"
    }
  }
}

variables {
  project_id                 = "acme-web"
  github_repository_id       = 2222
  workload_identity_provider = "projects/123456789012/locations/global/workloadIdentityPools/github/providers/github"
  terraform_service_account  = "tf-apply@acme-web.iam.gserviceaccount.com"
}

run "deployer_is_main_only" {
  assert {
    condition     = google_service_account_iam_member.deployer_wif.member == "principalSet://iam.googleapis.com/projects/123456789012/locations/global/workloadIdentityPools/github/attribute.repository_ref/2222@refs/heads/main"
    error_message = "Only runs on main of this repository may impersonate the deployer."
  }
}

run "deployer_permissions_are_scoped" {
  assert {
    condition     = google_project_iam_member.deployer_run.role == "roles/run.developer"
    error_message = "The deployer's only project-level role is run.developer (the one bootstrap/ lets tf-apply grant)."
  }

  assert {
    condition     = google_artifact_registry_repository_iam_member.deployer_push.role == "roles/artifactregistry.writer" && google_artifact_registry_repository_iam_member.deployer_push.repository == google_artifact_registry_repository.apps.name
    error_message = "Image push is granted on the application repository, not project-wide."
  }

  assert {
    condition     = google_service_account_iam_member.deployer_acts_as_runtime.service_account_id == google_service_account.runtime.name
    error_message = "actAs is granted on the runtime account only."
  }
}

run "registry_keeps_history_and_refuses_moving_tags" {
  assert {
    condition     = google_artifact_registry_repository.apps.docker_config[0].immutable_tags
    error_message = "Tags must be immutable: the pipeline deploys commit-SHA tags by digest."
  }

  assert {
    condition     = contains([for p in google_artifact_registry_repository.apps.cleanup_policies : p.id if p.action == "KEEP"], "keep-recent")
    error_message = "A KEEP policy must protect recent images used for rollbacks."
  }
}

run "service_shape" {
  assert {
    condition     = google_cloud_run_v2_service.app.name == "web" && google_cloud_run_v2_service.app.location == "northamerica-northeast1"
    error_message = "Defaults must match the pipeline README (service `web`)."
  }

  assert {
    condition     = google_cloud_run_v2_service.app.deletion_protection
    error_message = "The service must be protected from accidental deletion."
  }

  assert {
    condition     = google_cloud_run_v2_service.app.template[0].service_account == google_service_account.runtime.email
    error_message = "The service must run as its dedicated runtime identity, not the default compute account."
  }

  assert {
    condition     = google_cloud_run_v2_service.app.template[0].scaling[0].max_instance_count == 10
    error_message = "Scaling must be capped."
  }

  assert {
    condition     = length(google_cloud_run_v2_service_iam_member.public) == 1
    error_message = "A public service grants run.invoker to allUsers."
  }
}

run "internal_service_is_not_public" {
  variables {
    public = false
  }

  assert {
    condition     = length(google_cloud_run_v2_service_iam_member.public) == 0
    error_message = "public = false must not grant allUsers."
  }
}

run "outputs_match_the_pipeline_contract" {
  assert {
    condition = toset(keys(output.github_variables)) == toset([
      "CLOUD_RUN_RUNTIME_SA", "CLOUD_RUN_SERVICE", "GAR_REPOSITORY", "GCP_DEPLOY_SA",
      "GCP_PROJECT_ID", "GCP_REGION", "GCP_WIF_PROVIDER",
    ])
    error_message = "github_variables must hold exactly the variables the delivery pipeline reads."
  }

  assert {
    condition     = output.image == "northamerica-northeast1-docker.pkg.dev/acme-web/apps/web"
    error_message = "The image path must be the one the pipeline pushes to."
  }
}

run "rejects_a_pool_name_in_place_of_a_provider" {
  command = plan

  variables {
    workload_identity_provider = "projects/123456789012/locations/global/workloadIdentityPools/github"
  }

  expect_failures = [var.workload_identity_provider]
}
