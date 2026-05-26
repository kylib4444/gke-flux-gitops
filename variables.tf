variable "GOOGLE_PROJECT" {
  type        = string
  description = "ID вашого проєкту в Google Cloud"
}

variable "GOOGLE_REGION" {
  type        = string
  description = "Регіон Google Cloud"
  default     = "us-central1"
}

variable "GKE_NUM_NODES" {
  type        = number
  description = "Кількість нод на кожну зону"
  default     = 2
}

variable "GITHUB_TOKEN" {
  type        = string
  description = "Персональний токен доступу GitHub (PAT) з правами на створення репозиторіїв"
  sensitive   = true
}

variable "GITHUB_OWNER" {
  type        = string
  description = "Ваш логін (username) на GitHub"
}