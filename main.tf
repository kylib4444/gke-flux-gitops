# 1. Модуль створення TLS ключів
module "tls_keys" {
  source = "github.com/den-vasyliev/tf-hashicorp-tls-keys"
}

# Активація необхідних API в Google Cloud
resource "google_project_service" "secretmanager_api" {
  project            = var.GOOGLE_PROJECT
  service            = "secretmanager.googleapis.com"
  disable_on_destroy = false
}

resource "google_project_service" "kms_api" {
  project            = var.GOOGLE_PROJECT
  service            = "cloudkms.googleapis.com"
  disable_on_destroy = false
}

resource "google_project_service" "resourcemanager_api" {
  project            = var.GOOGLE_PROJECT
  service            = "cloudresourcemanager.googleapis.com"
  disable_on_destroy = false
}

# 2. Створення інфраструктурного репозиторію в GitHub
module "github_repository" {
  source                   = "github.com/den-vasyliev/tf-github-repository"
  github_owner             = var.GITHUB_OWNER
  github_token             = var.GITHUB_TOKEN
  repository_name          = "flux-gitops-config"
  public_key_openssh       = module.tls_keys.public_key_openssh
  public_key_openssh_title = "flux-deploy-key"
}

# 3. Створення GKE кластера
module "gke_cluster" {
  source           = "../tf-google-gke-cluster"
  GOOGLE_REGION    = var.GOOGLE_REGION
  GOOGLE_PROJECT   = var.GOOGLE_PROJECT
  GKE_NUM_NODES    = var.GKE_NUM_NODES
  GKE_MACHINE_TYPE = "e2-medium"
}

# 4. Створення Секрету в GCP Secret Manager для сирого токена
resource "google_secret_manager_secret" "tele_token" {
  secret_id = "tele-token"
  replication {
    auto {}
  }
  depends_on = [google_project_service.secretmanager_api]
}

# 5. Нативні ресурси KMS (заміна застарілого модуля)
resource "google_kms_key_ring" "this" {
  name     = "flux-sops-keyring"
  location = var.GOOGLE_REGION
  project  = var.GOOGLE_PROJECT
  depends_on = [google_project_service.kms_api]
}

resource "google_kms_crypto_key" "this" {
  name     = "flux-sops-key"
  key_ring = google_kms_key_ring.this.id
  purpose  = "ENCRYPT_DECRYPT"
}

# 6. Нативний Workload Identity для Flux CD
resource "google_service_account" "flux_kms_sa" {
  account_id   = "flux-kustomize-kms-sa"
  display_name = "GCP Service Account for Flux Kustomize KMS"
}

resource "google_service_account_iam_member" "flux_wi_binding" {
  service_account_id = google_service_account.flux_kms_sa.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "serviceAccount:${var.GOOGLE_PROJECT}.svc.id.goog[flux-system/kustomize-controller]"
}

# 7. Надання Flux права encrypter/decrypter на KMS ключ (посилання змінено на нативний ресурс)
resource "google_kms_crypto_key_iam_member" "flux_kms_user" {
  crypto_key_id = google_kms_crypto_key.this.id
  role          = "roles/cloudkms.cryptoKeyEncrypterDecrypter"
  member        = "serviceAccount:${google_service_account.flux_kms_sa.email}"
}

# 8. Налаштування Workload Identity Federation для GitHub Actions Пайплайну
resource "google_iam_workload_identity_pool" "github_pool" {
  workload_identity_pool_id = "github-actions-pool"
}

resource "google_iam_workload_identity_pool_provider" "github_provider" {
  workload_identity_pool_id          = google_iam_workload_identity_pool.github_pool.workload_identity_pool_id
  workload_identity_pool_provider_id = "github-provider"
  attribute_mapping = {
    "google.subject"       = "assertion.subject"
    "attribute.repository" = "assertion.repository"
    "attribute.actor"      = "assertion.actor"
  }

  attribute_condition = "attribute.repository == '${var.GITHUB_OWNER}/kbot_my'"

  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }
}

resource "google_service_account" "github_actions_sa" {
  account_id   = "github-actions-sa"
  display_name = "Service Account for GitHub Actions Automation"
}

resource "google_service_account_iam_member" "github_actions_sa_binding" {
  service_account_id = google_service_account.github_actions_sa.name
  role               = "roles/iam.serviceAccountTokenCreator"
  member             = "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.github_pool.name}/attribute.repository/${var.GITHUB_OWNER}/kbot"
}

resource "google_project_iam_member" "github_secret_accessor" {
  project = var.GOOGLE_PROJECT
  role    = "roles/secretmanager.secretAccessor"
  member  = "serviceAccount:${google_service_account.github_actions_sa.email}"
}

# Права для GitHub на KMS ключ (посилання змінено на нативний ресурс)
resource "google_kms_crypto_key_iam_member" "github_kms_user" {
  crypto_key_id = google_kms_crypto_key.this.id
  role          = "roles/cloudkms.cryptoKeyEncrypterDecrypter"
  member        = "serviceAccount:${google_service_account.github_actions_sa.email}"
}

# 9. Вихідні дані (посилання змінено на нативний ресурс)
output "workload_identity_provider" {
  value = google_iam_workload_identity_pool_provider.github_provider.name
}
output "github_actions_service_account" {
  value = google_service_account.github_actions_sa.email
}
output "kms_key_id" {
  value = google_kms_crypto_key.this.id
}