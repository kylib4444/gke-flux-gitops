terraform {
  required_version = ">= 1.3.0"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 4.47.0"
    }
    github = {
      source  = "integrations/github"
      version = ">= 5.0.0"
    }
    flux = {
      source  = "fluxcd/flux"
      version = ">= 1.0.0"
    }
    tls = {
      source  = "hashicorp/tls"
      version = ">= 4.0.0"
    }
  }
}

provider "google" {
  project = var.GOOGLE_PROJECT
  region  = var.GOOGLE_REGION
}

provider "github" {
  token = var.GITHUB_TOKEN
  owner = var.GITHUB_OWNER
}

# Спрощений провайдер Kubernetes — бере конфіг безпосередньо з файлу
provider "kubernetes" {
  config_path = "~/.kube/config"
}

# Спрощений провайдер Flux — теж використовує локальний файл конфігу кластера
provider "flux" {
  kubernetes = {
    config_path = "~/.kube/config"
  }
  git = {
    url = "ssh://git@github.com/${var.GITHUB_OWNER}/flux-gitops-config.git"
    ssh = {
      username    = "git"
      private_key = module.tls_keys.private_key_pem
    }
  }
}