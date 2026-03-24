terraform {
  backend "s3" {
    bucket       = "sharedlabs-tfstate"
    key          = "ec2-waf/terraform.tfstate"
    region       = "eu-central-1"
    use_lockfile = true
  }
}
