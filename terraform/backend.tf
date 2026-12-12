terraform {
  backend "s3" {
    bucket       = "bootcamp2026aziman-964291632888-ap-southeast-1-an"
    key          = "final-project/terraform.tfstate"
    region       = "ap-southeast-1"
    use_lockfile = true
  }
}
