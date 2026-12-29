variable "region" {
  type    = string
  default = "us-east-1"
}

variable "name" {
  description = "Prefix for every resource. The app repo's pipeline expects this name too."
  type        = string
  default     = "ecommerce"
}

variable "kubernetes_version" {
  type    = string
  default = "1.36"
}

variable "node_instance_type" {
  type    = string
  default = "t3.medium"
}

variable "db_instance_class" {
  type    = string
  default = "db.t4g.micro"
}

variable "app_repo" {
  description = "The GitHub repo that may push images and deploy. The number is GitHub's fixed ID for your account."
  type        = string
  default     = "bkrrajmali@24952643/ecommerce-app"
}

variable "admin_arn" {
  description = "Your own IAM user or role, so you can use kubectl. Empty = only the pipeline has access."
  type        = string
  default     = ""
}
