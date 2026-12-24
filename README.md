# ДЗ7. Kubernetes/EKS та Helm (DevOps CI/CD)

## Архітектура
- Terraform читає результати ДЗ5 із S3 remote state: VPC та її підмережі. Не створює повторно VPC чи S3/DynamoDB (модулі з ДЗ5 залишено у структурі для повторного використання, вони керуються ДЗ5).
- modules/eks: EKS у приватних підмережах, managed node group, IAM, Metrics Server для HPA; API доступний тільки з визначеної IPv4 /32 та з приватної мережі.
- modules/ecr: окремий репозиторій із незмінними тегами, скануванням образів і політикою IAM.
- django/: адаптація власного застосунку з ДЗ4 (WhiteNoise для статичних файлів, ініціалізація схеми із PostgreSQL advisory lock). Початковий ДЗ4 не змінено.
- charts/django-app: Deployment, public NLB LoadBalancer Service, ConfigMap, HPA 2–6 / 70% CPU, додатковий внутрішній PostgreSQL для демо. Дані демо PostgreSQL у emptyDir НЕ зберігаються при видаленні пода; для постійних даних встановіть postgres.enabled=false і використовуйте зовнішню PostgreSQL у своїй мережі. Це не production-архітектура.
- Паролі та DJANGO_SECRET_KEY передаються Kubernetes Secret, не ConfigMap. ConfigMap містить несекретні змінні середовища з ДЗ4.

## Передумови
Linux/macOS із Terraform >=1.10, Docker із buildx, AWS CLI v2, kubectl сумісної версії, Helm 3+, openssl; AWS обліковий запис із дозволами на S3, DynamoDB, IAM, EKS, EC2, ECR. Потрібно спочатку реально розгорнути ДЗ5 (S3 state з виходами VPC, NAT). AWS EKS, EC2, NAT, NLB, ECR і трафік коштують грошей. Перевірте ціни, eligibility типу EC2 та бюджет ДО запуску. Для навчального Free plan використовуйте m7i-flex.large лише якщо AWS API підтверджує доступність у регіоні. ДЗ5 має окремий стейт; не видаляйте ДЗ5, поки працює ДЗ7.

## 1. Terraform
У корені lesson-7 скопіюйте приклади й впишіть назву реального S3-бакета ДЗ5 та зовнішню IPv4 /32 для kubectl. Не додавайте файл із реальними параметрами до Git.
```bash
cp backend.hcl.example backend.hcl
cp terraform.tfvars.example terraform.tfvars
terraform fmt -recursive
terraform init -backend-config=backend.hcl
terraform validate
terraform plan -out=lesson7.tfplan
# Лише після перевірки плану, бюджету та дозволу:
terraform apply lesson7.tfplan
aws eks update-kubeconfig --region eu-north-1 --name "$(terraform output -raw cluster_name)"
kubectl get nodes
kubectl get deployment metrics-server -n kube-system
kubectl top nodes
```
Kubernetes API: створювач кластера отримує bootstrap admin; не розширюйте його до всіх IP.

## 2. Побудова образу і ECR
Залишайтеся в lesson-7. ECR URL та registry визначаються з Terraform output, образ зібраний для amd64 (вузли m7i-flex.large за замовчуванням). Для наступних білдів застосовуйте новий тег, оскільки ECR immutable.
```bash
REPO=$(terraform output -raw ecr_repository_url)
REGISTRY=${REPO%%/*}
TAG=lesson-7-v1
aws ecr get-login-password --region eu-north-1 | docker login --username AWS --password-stdin "$REGISTRY"
docker buildx build --platform linux/amd64 --load -t "$REPO:$TAG" ./django
docker push "$REPO:$TAG"
aws ecr describe-images --region eu-north-1 --repository-name "${REPO#*/}"
```
Перед push потрібні IAM permissions (не додані автоматично користувачеві).

## 3. Helm
Підставте реальний IP /32 для дозволеного зовнішнього доступу до демо, після тесту можна змінити sourceRanges свідомо. Не публікуйте персональні дані у демо. EKS legacy cloud provider створить NLB, зазначено публічні підмережі з ДЗ5. AWS Load Balancer Controller у цьому проєкті не встановлюється.
```bash
kubectl create namespace lesson-7
# Одноразове створення секрету; тимчасовий файл з обмеженими правами.
(
  umask 077
  secret_file=$(mktemp)
  trap 'rm -f "$secret_file"' EXIT
  printf 'POSTGRES_PASSWORD=%s\nDJANGO_SECRET_KEY=%s\n' "$(openssl rand -hex 24)" "$(openssl rand -hex 32)" > "$secret_file"
  kubectl -n lesson-7 create secret generic django-secrets --from-env-file="$secret_file"
)
helm lint charts/django-app -f charts/django-app/values-test.yaml
helm template django charts/django-app -f charts/django-app/values-test.yaml
SUBNETS=$(terraform output -json public_subnet_ids | python3 -c 'import sys,json; print(",".join(json.load(sys.stdin)))')
# Впишіть свій реальний IP /32; значення нижче лише приклад.
MY_CIDR=192.0.2.10/32
# Helm --set-string розділяє коми: для subnet ID використати --set-json.
helm upgrade --install django charts/django-app -n lesson-7 \
  --set-string image.repository="$REPO" --set-string image.tag="$TAG" \
  --set-json "service.publicSubnets=\"$SUBNETS\"" \
  --set-json "service.sourceRanges=[\"$MY_CIDR\"]" --wait --timeout 15m
kubectl -n lesson-7 get pods,svc,hpa,configmap
```
AWS видає DNS NLB, а не обов'язково окрему IP-адресу. Зачекайте появи hostname, додайте його в DJANGO_ALLOWED_HOSTS (без схеми/порту, без wildcard) і повторіть upgrade. Readiness probe використовує Host localhost.
```bash
HOST=$(kubectl -n lesson-7 get svc django-django -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')
test -n "$HOST"
helm upgrade django charts/django-app -n lesson-7 --reuse-values \
  --set-json "config.DJANGO_ALLOWED_HOSTS=\"localhost,127.0.0.1,$HOST\"" --wait
curl -f "http://$HOST/"
kubectl -n lesson-7 rollout status deployment/django-django
kubectl -n lesson-7 describe hpa django-django
kubectl -n lesson-7 top pods
```
Перевірте додавання нотатки у браузері. Для тесту HPA генеруйте тільки дозволене навантаження на власний демо (наприклад, у кількох паралельних вкладках/процесах HTTP GET) і спостерігайте `kubectl -n lesson-7 get hpa -w` (2–6 подів). Додаткове Ingress/TLS не вимагається, у цьому варіанті відсутнє.

## Прибирання
Видаліть `helm uninstall django -n lesson-7`, дочекайтесь видалення NLB. Очистіть тільки власні ECR images; перевірте `terraform plan -destroy` і виконайте `terraform destroy`. ДЗ5 видаляється після ДЗ7. Перевірте AWS Billing, EC2/NAT/NLB/ECR.

## Локальний запуск Django
У каталозі `django/` скопіюйте `.env.example` у `.env`, установіть власні навчальні значення до першого запуску. Не додавайте `.env` до Git.
```bash
cd django
HOST_PORT=18080 docker compose up -d --build --wait
docker compose ps
docker compose exec web python manage.py test notes
```
Відкрийте http://localhost:18080, створіть нотатку, перевірте її після `docker compose restart web`. `HOST_PORT=18080 docker compose down` зупиняє сервіси; `-v` видаляє дані томів. Цей локальний Compose з PostgreSQL і Nginx не є хмарним Helm deployment.
