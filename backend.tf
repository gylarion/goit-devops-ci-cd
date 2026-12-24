terraform {
  backend "s3" {
    key            = "final-project/infrastructure.tfstate"
    region         = "eu-north-1"
    encrypt        = true
    use_lockfile   = true
    dynamodb_table = "final-devops-locks"
  }
}
