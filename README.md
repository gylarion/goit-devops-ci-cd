# Final DevOps — AWS / Terraform / CI/CD

## Архітектура
    bootstrap (S3 versioned/encrypted, DynamoDB)
      → infrastructure state: VPC (3 public / 3 private, IGW/NAT)
        → EKS private nodes + Metrics Server (HPA)
        → ECR scanned immutable images
        → RDS PostgreSQL / Aurora PostgreSQL private encrypted
      → platform state: EBS CSI + IRSA; Jenkins, Argo CD, Prometheus, Grafana
    Source Git → Jenkins Kaniko → ECR → GitOps main → Argo CD → Helm Django → RDS
                                           Prometheus → Grafana CPU/RAM/HPA/Pods
Три state розділені, бо Kubernetes/Helm provider залежить від уже створеного EKS. Незалежна інфраструктура, не запускайте паралельно з навчальними ДЗ. Один NAT Gateway — дешевше, не production HA; DB default single-AZ. AWS EKS, EC2, NAT, EBS, DB, backups, ECR, Secrets Manager платні.

## 1. Підготовка та bootstrap
Потрібні AWS CLI v2, Terraform >=1.10, Helm 3, kubectl, Git, Docker buildx, openssl; IAM permissions для S3/DynamoDB/VPC/EC2/EKS/RDS/ECR/Secrets Manager. Спочатку перевірити бюджет. Унікальний state bucket та надійна локальна копія bootstrap state (не Git).

    terraform -chdir=bootstrap init
    terraform -chdir=bootstrap plan -var='bucket_name=YOUR-UNIQUE-BUCKET' -out=bootstrap.tfplan
    # Після перевірки плану та бюджету:
    terraform -chdir=bootstrap apply bootstrap.tfplan

Скопіювати backend.hcl.example → backend.hcl, terraform.tfvars.example → terraform.tfvars. Вказати bucket та свій IP /32.

    terraform fmt -recursive
    terraform init -backend-config=backend.hcl
    terraform validate
    terraform plan -out=infra.tfplan
    # Після перевірки плану та бюджету:
    terraform apply infra.tfplan
    aws eks update-kubeconfig --region eu-north-1 --name "$(terraform output -raw cluster_name)"
    kubectl get nodes
    kubectl top nodes

## 2. Database і Docker image
RDS endpoint і master secret ARN в Terraform outputs. Підключитися з дозволеної мережі (наприклад через тимчасовий адміністративний psql pod у своєму EKS, з AWS RDS CA та sslmode=verify-full). Створити окрему app role (не master) з дозволами CREATE/USAGE on public schema у docker_homework, CONNECT on database. Пароль задати через psql \password, не SQL literal в логах. Приклад SQL:

    CREATE ROLE django_app LOGIN;
    GRANT CONNECT ON DATABASE docker_homework TO django_app;
    GRANT USAGE, CREATE ON SCHEMA public TO django_app;

Останній GRANT виконати в docker_homework. У namespace final-devops створити Secret django-secrets з POSTGRES_PASSWORD і DJANGO_SECRET_KEY, із тимчасового локального файлу umask 077. Не комітити secrets. WhiteNoise обслуговує статичні файли. TLS verify-full і CA bundle з офіційного HTTPS RDS URL у Dockerfile.

    REPO=$(terraform output -raw ecr_repository_url)
    TAG=final-initial-v1
    aws ecr get-login-password --region eu-north-1 | docker login --username AWS --password-stdin "${REPO%%/*}"
    docker buildx build --platform linux/amd64 --load -t "$REPO:$TAG" ./django
    docker push "$REPO:$TAG"

Створити окремий GitOps repo з папки gitops/. Налаштувати charts/django-app/values.yaml: image.repository=REPO, image.tag=TAG, config.POSTGRES_HOST=database_endpoint (без порту), POSTGRES_USER=django_app, postgres.enabled=false, service.type=ClusterIP. Для публічного NLB: service.type=LoadBalancer, subnet IDs та обмежені sourceRanges з ДЗ7, фактичний DNS у allowed hosts. Не публікувати приватні дані. GitOps main налаштовуйте в окремому приватному репозиторії.

## 3. Platform
    helm repo add jenkins https://charts.jenkins.io
    helm repo add argo https://argoproj.github.io/argo-helm
    helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
    helm repo update
    helm search repo jenkins/jenkins --versions
    helm search repo argo/argo-cd --versions
    helm search repo prometheus-community/kube-prometheus-stack --versions
    cp platform/backend.hcl.example platform/backend.hcl
    cp platform/terraform.tfvars.example platform/terraform.tfvars

Вказати той самий bucket, точні перевірені версії чартів та GitOps URL.

    terraform -chdir=platform init -backend-config=backend.hcl
    terraform -chdir=platform validate
    terraform -chdir=platform plan -out=platform.tfplan
    # Після перевірки плану та бюджету:
    terraform -chdir=platform apply platform.tfplan
    kubectl get all -n jenkins
    kubectl get all -n argocd
    kubectl get all -n monitoring

Jenkins UI: Pipeline from SCM → source repo branch final-project, Jenkinsfile, credentials gitops-write (scope окремого repo), ECR_REPOSITORY та GITOPS_URL params. У Manage Jenkins → System → Global properties → Environment variables задайте GOIT_ECR_REPOSITORY (реальний ECR URL з Terraform output) та GOIT_GITOPS_URL (HTTPS URL окремого GitOps repo із .git). Це несекретні URL. Явний непорожній параметр Build with Parameters має пріоритет; якщо параметр порожній (зокрема під час pollSCM), Jenkinsfile бере глобальне значення і перевіряє його формат. Не вводьте токени в глобальні змінні; credentials залишаються окремими. Argo private repo read-only credential. Паролі admin з фактичних Helm Secrets тільки локально (не логувати).
В окремих терміналах:

    kubectl port-forward svc/jenkins 8080:8080 -n jenkins
    kubectl port-forward svc/argocd-server 8081:443 -n argocd
    kubectl port-forward svc/grafana 3000:80 -n monitoring
    kubectl port-forward svc/monitoring-kube-prometheus-prometheus 9090:9090 -n monitoring
    kubectl port-forward svc/django-django 8000:80 -n final-devops

Argo TLS не вимикати, довірений сертифікат налаштувати. Jenkins/Argo/Grafana UI локально. Django localhost:8000. Якщо pod pending, перевірити events, не збільшувати EC2 витрати понад бюджет.

## 4. Виконати реальні тести
- Terraform validate/plan/apply, VPC, EKS nodes, DB доступ із Django.
- Jenkins build log, новий ECR immutable image tag, GitOps commit, Argo Synced/Healthy та ідентичний Deployment image.
- Grafana Dashboard Final DevOps – EKS/Django/HPA, стандартні cluster dashboards, Prometheus targets UP.
- kubectl -n final-devops get hpa,pods; kubectl -n final-devops top pods; навантажувати тільки власне demo, перевірити 2–6 pods.
- Відкрити notes, створити нотатку й підтвердити її збереження після CI/CD rollout.
- helm lint charts/django-app -f charts/django-app/values-test.yaml; helm template з тим самим values.

## 5. Cleanup
Призупинити Jenkins, видалити Argo Application та його ресурси у final-devops (перевірити NLB); backup потрібних Jenkins/Grafana/PVC даних. Перевірити plan -destroy та destroy platform. Підтвердити видалення EBS/NLB. Перед infrastructure destroy перевірити DB backup, deletion protection і ECR images: очищати лише непотрібні навчальні дані. Далі state bucket/DynamoDB останні після backup state; очищати тільки версії власного навчального bucket після перевірки state. Перевірити Billing і залишкові RDS snapshot/EBS.

## Обмеження AWS Free plan
EKS: 2 AMD64 m7i-flex.large (min/desired 2, max 3). Перед запуском перевірте eligibility типу m7i-flex.large в регіоні. RDS PostgreSQL 17.12 Single-AZ db.t4g.micro, encrypted gp3 20 GiB, backup retention 1 доба; доступність і обмеження перевірте перед apply. Aurora та Multi-AZ можуть коштувати більше. Перевірте eligibility, кредитний бюджет і не переходьте на Paid задля тесту. Deletion protection увімкнено, final snapshot зберігається за замовчуванням; вимикайте тільки для утилізації одноразових синтетичних даних. Kaniko upstream архівовано; для production слід обрати підтримуваний builder та перевірити вразливості.

## Локальний запуск Django
У каталозі `django/` скопіюйте `.env.example` у `.env`, установіть власні навчальні значення до першого запуску. Не додавайте `.env` до Git.
```bash
cd django
HOST_PORT=18080 docker compose up -d --build --wait
docker compose ps
docker compose exec web python manage.py test notes
```
Відкрийте http://localhost:18080, створіть нотатку, перевірте її після `docker compose restart web`. `HOST_PORT=18080 docker compose down` зупиняє сервіси; `-v` видаляє дані томів. Цей локальний Compose з PostgreSQL і Nginx не є хмарним Helm deployment.
