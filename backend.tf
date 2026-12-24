terraform {
  # Бакет і таблиця мають існувати до ініціалізації віддаленого стану.
  # Вкажіть глобально унікальну назву бакета в backend.hcl (див. README).
  backend "s3" {
    dynamodb_table = "terraform-locks"
    key            = "lesson-8-9/terraform.tfstate"
    region         = "eu-north-1"
    encrypt        = true
    use_lockfile   = true
  }
}
