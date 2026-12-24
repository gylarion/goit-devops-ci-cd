# ДЗ5 — IaC (Terraform)

## Мета і структура
Terraform створює зашифрований S3 backend зі збереженням версій і DynamoDB lock, VPC та ECR у `eu-north-1`.
| Модуль | Ресурси |
|---|---|
| `modules/s3-backend` | S3 SSE-S3, versioning, block public access, DynamoDB LockID |
| `modules/vpc` | VPC, 3 public + 3 private subnet у трьох AZ, IGW, EIP, NAT, route tables |
| `modules/ecr` | Private ECR, immutable tags, scan on push, encryption, pull policy |

`main.tf` підключає модулі; `backend.tf`, `versions.tf`, `outputs.tf`, `*.example` — backend, версії, виходи та локальні приклади. Один NAT знижує витрати, але не є production HA.

## Вимоги і запуск
Terraform ≥1.10 із підтримкою DynamoDB locking, AWS CLI, профіль із правами на S3/DynamoDB/VPC/EIP/NAT/ECR. Перевірте Free plan, кредити, регіон та план: NAT і інші ресурси можуть коштувати грошей. S3 bucket має бути унікальним глобально, таблиця `terraform-locks` — вільною. Вкажіть однаковий bucket у двох локальних файлах; credentials не комітьте.
```bash
terraform fmt -check -recursive
terraform init -backend=false
terraform validate
```
Для реального розгортання використайте чистий каталог:
```bash
cp terraform.tfvars.example terraform.tfvars
cp backend.hcl.example backend.hcl
# Вкажіть унікальний bucket у двох файлах.
mv backend.tf backend.tf.disabled
terraform init
terraform plan -target=module.s3_backend -out=bootstrap.tfplan
terraform apply bootstrap.tfplan
mv backend.tf.disabled backend.tf
terraform init -migrate-state -backend-config=backend.hcl
terraform state list
terraform plan -out=lesson5.tfplan
terraform apply lesson5.tfplan
terraform output
```
Застосовуйте тільки перевірений план. Не губіть локальний state до підтвердження міграції; не створюйте backend повторно. S3 lockfile та DynamoDB використовуються одночасно за навчальною вимогою; DynamoDB backend locking deprecated.

## Прибирання
Спочатку видаліть залежні стеки. Не видаляйте S3 bucket, доки в ньому активний state. Збережіть приватну резервну копію та мігруйте до локального backend:
```bash
mv backend.tf backend.tf.disabled
terraform init -migrate-state
terraform state list
terraform plan -destroy
terraform destroy
```
Якщо bucket містить старі версії, після перевірки локального state видаліть лише версії/маркери цього навчального bucket; це незворотно. Очистіть лише власні ECR images. Перевірте AWS Billing, NAT/EIP, VPC, ECR, S3/DynamoDB. Для нового запуску відновіть `backend.tf`.
