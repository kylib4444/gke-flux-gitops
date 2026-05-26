# 1. Модуль створення TLS ключів
module "tls_keys" {
  source = "github.com/den-vasyliev/tf-hashicorp-tls-keys"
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