# ДЗ10. Універсальний RDS/Aurora Terraform-модуль

## Архітектура
Модуль modules/rds має два взаємовиключні режими: RDS instance або Aurora cluster + writer (+ reader для multi_az). Створює DB Subnet Group, Security Group із дозволом доступу тільки з обраних SG, DB Parameter Group (для Aurora також Cluster Parameter Group). PostgreSQL параметри max_connections, log_statement, work_mem; для MySQL підтримуються відповідні параметри max_connections, general_log, sort_buffer_size (PostgreSQL-назви для MySQL несумісні). Обидва режими приватні, шифровані, із AWS Secrets Manager managed password, automated backup, deletion protection за замовчуванням. Попередні модулі/код з ДЗ8–9 залишені у структурі, але керуються своїми state; цей root створює тільки RDS, використовуючи наявний VPC з ДЗ5 та EKS SG із ДЗ7.

## Приклад повторного використання
```hcl
module "rds" {
  source                     = "./modules/rds"
  name                       = "project-db"
  use_aurora                 = false
  engine                     = "postgres"
  engine_version             = null
  instance_class             = "db.t4g.micro"
  multi_az                   = false
  vpc_id                     = "vpc-REPLACE"
  subnet_ids                 = ["subnet-REPLACE-A", "subnet-REPLACE-B"]
  allowed_security_group_ids = ["sg-REPLACE"]
}
```
Для Aurora PostgreSQL: use_aurora=true, engine=postgres, instance_class=null (типова db.r6g.large) або сумісний клас. Для MySQL: engine=mysql. Якщо multi_az=true: звичайна RDS має standby; Aurora додає reader у другій AZ, а writer залишається в першій. Це збільшує вартість. engine_version=null бере актуальну AWS default; для відтворюваності задайте перевірену точну версію. Зміна engine або use_aurora може вимагати заміни БД, це не міграція даних.

## Змінні модуля
| Ім'я | Тип | Default / значення |
|---|---|---|
| name | string | обов'язкове, унікальний ID |
| use_aurora | bool | false |
| engine | string | postgres; mysql |
| engine_version | string | null, AWS default; або точна доступна версія |
| instance_class | string | null, db.t4g.medium / db.r6g.large |
| multi_az | bool | false |
| vpc_id | string | обов'язковий |
| subnet_ids | list(string) | обов'язково, приватні з ≥2 AZ |
| allowed_security_group_ids | set(string) | обов'язкові клієнтські SG |
| database_name | string | docker_homework |
| master_username | string | dbadmin |
| allocated_storage | number | 20 GiB, RDS only |
| max_connections | number | 100, tune per class |
| log_statement | string | ddl, postgres only |
| work_mem | number | 4096 KiB, postgres only |
| deletion_protection | bool | true |
| skip_final_snapshot | bool | false |
| backup_retention_period | number | 7 днів |

## Як перевірити
Передумови: Terraform >=1.10, AWS CLI, AWS permissions, вже розгорнуті ДЗ5+7; перевірте доступність engine+class у eu-north-1 (aws rds describe-db-engine-versions та aws rds describe-orderable-db-instance-options). RDS/Aurora, backups, secret, NAT коштують грошей. Перед запуском перевірте бюджет. Для Free plan перевірте клас db.t4g.micro, single-AZ і допустимий backup retention; універсальні defaults можуть вимагати іншого тарифу.
```bash
cp backend.hcl.example backend.hcl
cp terraform.tfvars.example terraform.tfvars
# Впишіть наявний bucket ДЗ5.
terraform fmt -recursive
terraform init -backend-config=backend.hcl
terraform validate
terraform plan -out=database.tfplan
# Після перевірки плану та бюджету:
terraform apply database.tfplan
terraform output
```
Для перевірки структури без AWS: `terraform init -backend=false`, `terraform validate` у чистому каталозі.

Після реального apply перевірте: terraform plan/apply без секретів, AWS RDS describe-db-instances, describe-db-clusters, DB subnet/parameter groups, доступ із власного EKS. Для Django використовувати тільки postgres/aurora-postgresql; перенести застосунок на реальний endpoint (ConfigMap з POSTGRES_HOST, POSTGRES_USER, POSTGRES_DB, POSTGRES_PORT; postgres.enabled=false), створити окрему роль БД для застосунку та зберігати пароль у Kubernetes Secret. Не виводити master password в Terraform/state чи Git. Налаштувати TLS до RDS і актуальний rds-ca bundle для реального використання. MYSQL підтримується модулем, але Django з ДЗ4 використовує PostgreSQL.
Для тесту другого режиму рекомендовано окремий state/name або чисте середовище після безпечної утилізації першого; не перемикайте живу БД без резервного копіювання/міграції.

## Cleanup
Перш ніж видаляти БД, зберегти необхідні дані. Default deletion_protection=true; її відключення і skip_final_snapshot=true лише для одноразових даних після перевірки резервної копії. За повторних експериментів перевірити ім'я final snapshot (може вже існувати). Перевірити terraform plan -destroy та вартість snapshot, Secrets Manager, інші ресурси. ДЗ5/7 не видаляти першими.

## Локальний запуск Django
У каталозі `django/` скопіюйте `.env.example` у `.env`, установіть власні навчальні значення до першого запуску. Не додавайте `.env` до Git.
```bash
cd django
HOST_PORT=18080 docker compose up -d --build --wait
docker compose ps
docker compose exec web python manage.py test notes
```
Відкрийте http://localhost:18080, створіть нотатку, перевірте її після `docker compose restart web`. `HOST_PORT=18080 docker compose down` зупиняє сервіси; `-v` видаляє дані томів. Цей локальний Compose з PostgreSQL і Nginx не є хмарним Helm deployment.
