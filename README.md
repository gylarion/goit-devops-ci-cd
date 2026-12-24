# ДЗ8–9: Jenkins CI + Argo CD

## Схема CI/CD
```text
Source GitHub (lesson-8-9): Django + Dockerfile + Jenkinsfile
       │ коміт / pollSCM
       ▼
Jenkins controller (Helm) → Kubernetes ephemeral agent (Kaniko + Git)
       │ IRSA scoped to ECR        │ Git credential scoped to GitOps
       ▼                           ▼
ECR: SHA-build immutable tag      Separate GitOps repository main
                                   │ values.yaml image.tag changed
                                   ▼
                              Argo CD Application (auto sync)
                                   │ Helm chart
                                   ▼
                              EKS Django deployment + service + HPA
```
Terraform state ДЗ8–9 відокремлений від ДЗ5/7. Читає EKS і ECR з outputs ДЗ7. Модулі s3-backend/vpc/ecr збережені у структурі, але ними продовжують керувати попередні state. Не створювати їх повторно. Модуль eks додає IRSA для Kaniko та EBS CSI add-on + encrypted gp3 StorageClass. Jenkins і Argo CD встановлюються Terraform helm_release. Доступ до UI через локальний port-forward, без публічного Jenkins/Argo. Паролі не виводяться Terraform outputs, щоб не розширювати доступ до них у state.

## 1. Передумови та GitOps repo
Потрібні розгорнуті ДЗ5/7, AWS CLI, Terraform >=1.10, Helm 3, kubectl, Git, реальний окремий GitOps repo. AWS ресурси платні: EKS, EC2, NAT, EBS, NLB. Перед розгортанням перевірте бюджет і план. Якщо OIDC provider або EBS CSI вже існують, не дублюйте їх; імпортуйте відповідні ресурси в state після аудиту або виділіть їх у спільний модуль.

У папці gitops/ лежить кандидат на окремий репозиторій. В його charts/django-app/values.yaml задайте реальний ECR repository, тег реально завантаженого образу ДЗ7 (lesson-7-v1 або підтверджений), service.type (ClusterIP для безкоштовнішого тесту через port-forward або LoadBalancer з subnet ID і CIDR за ДЗ7). Використовуйте окремий GitOps репозиторій з гілкою main. У приватному репозиторії не зберігайте AWS keys/паролі; Argo CD потрібен read-only доступ через UI Settings → Repositories чи окремий Secret. Jenkins потрібен окремий fine-grained GitHub credential write на цей репозиторій; не використовуйте широкі PAT. Не дозволяйте запуск Jenkinsfile недовіреним PR.

## 2. Terraform
У корені lesson-8-9:
```bash
helm repo add jenkins https://charts.jenkins.io
helm repo add argo https://argoproj.github.io/argo-helm
helm repo update
helm search repo jenkins/jenkins --versions
helm search repo argo/argo-cd --versions
cp backend.hcl.example backend.hcl
cp terraform.tfvars.example terraform.tfvars
# Впишіть перевірені точні версії чартів, S3 bucket та URL GitOps repo.
terraform fmt -recursive
terraform init -backend-config=backend.hcl
terraform validate
terraform plan -out=lesson89.tfplan
# apply лише після затвердження плану/витрат:
terraform apply lesson89.tfplan
```
Версії зовнішніх чартів задаються явно, щоб не підтягувати неперевірений latest. Helm 2.x у Terraform означає API провайдера, не Helm CLI.
```bash
aws eks update-kubeconfig --region eu-north-1 --name "$(terraform output -raw cluster_name)"
kubectl get nodes
kubectl -n kube-system get pods -l app.kubernetes.io/name=aws-ebs-csi-driver
kubectl get storageclass lesson-8-9-gp3
kubectl -n jenkins get pods,pvc
kubectl -n argocd get pods,applications
```
Якщо після встановлення Jenkins/Argo не вистачає CPU/RAM, перегляньте pending pod events і поточну місткість ДЗ7 node group; не збільшуйте місткість понад бюджет.

## 3. Jenkins
```bash
kubectl -n jenkins port-forward svc/jenkins 8080:8080
```
Адмін login/password беріть із Secret Jenkins chart (імена/ключі фактичного релізу перевірити через helm get notes jenkins -n jenkins; не публікувати). Відкрити локально http://localhost:8080. У Jenkins Credentials додати Username with password, ID gitops-write (користувач GitHub, fine-grained token окремого GitOps repo). Для приватного source repo окремий read-only credential.
Створити Pipeline → Pipeline script from SCM → Git → source repo → branch lesson-8-9 → script path Jenkinsfile. Запустити Build with Parameters: ECR_REPOSITORY з terraform output, GITOPS_URL окремого repo. У Manage Jenkins → System → Global properties → Environment variables задайте GOIT_ECR_REPOSITORY (реальний ECR URL з Terraform output) та GOIT_GITOPS_URL (HTTPS URL окремого GitOps repo із .git). Це несекретні URL. Явний непорожній параметр Build with Parameters має пріоритет; якщо параметр порожній (зокрема під час pollSCM), Jenkinsfile бере глобальне значення і перевіряє його формат. Не вводьте токени в глобальні змінні; credentials залишаються окремими. Pipeline використовує checkout SCM, Kaniko debug executor, ECR credential helper/IRSA, унікальний тег SHA+BUILD_NUMBER, оновлення image.tag у main без force push. Якщо main branch має branch protection, використовуйте контрольований merge без послаблення захисту. Політика ECR не дозволяє overwrite того самого тега. Kaniko upstream архівовано, використано версію з навчальної вимоги; перед експлуатацією перевірка вразливостей і міграція на підтримуваний builder. Git agent використовує alpine/git:latest для демо; зафіксувати перевірений digest для production.

## 4. Argo CD
```bash
kubectl -n argocd port-forward svc/argocd-server 8443:443
```
У UI https://localhost:8443 використайте довірений TLS або налаштуйте TLS на своєму домені; не вимикайте перевірку безпеки. Пароль початкового admin зберігається в argocd-initial-admin-secret (прочитати лише локально, не публікувати). Terraform створює Application django, source GitOps main/charts/django-app, destination namespace lesson-8-9, auto sync/prune/selfHeal. Якщо приватний GitOps, додайте read-only credential до Argo CD. Створіть у destination namespace Secret django-secrets з POSTGRES_PASSWORD і DJANGO_SECRET_KEY (команда з README ДЗ7 із заміною namespace на lesson-8-9); поки Secret відсутній, Deployment не healthy. Демо PostgreSQL має тимчасове сховище; для реальних даних використовуйте зовнішню БД.
```bash
kubectl -n argocd get application django -o yaml
kubectl -n lesson-8-9 get deploy,svc,hpa,pods
kubectl -n lesson-8-9 rollout status deployment/django-django
kubectl -n lesson-8-9 get deploy django-django -o jsonpath='{.spec.template.spec.containers[0].image}'
aws ecr describe-images --region eu-north-1 --repository-name lesson-7-django
# Якщо ClusterIP:
kubectl -n lesson-8-9 port-forward svc/django-django 8000:80
```
Локально http://localhost:8000. Порівняти тег Jenkins console log, опис ECR, gitops main, Deployment image та ArgoCD Synced/Healthy. Створити окремий тестовий коміт Django і підтвердити автоматичний новий rollout.

## Прибирання
Призупиніть CI, видаліть `Application django` та контрольовано його demo resources, збережіть потрібні дані Jenkins. Перевірте EBS/PVC/NLB. `terraform plan -destroy` → `terraform destroy` для ДЗ8–9; потім ДЗ7 і лише останнім ДЗ5. Перевірте ECR, S3 state та AWS Billing.

## Локальний запуск Django
У каталозі `django/` скопіюйте `.env.example` у `.env`, установіть власні навчальні значення до першого запуску. Не додавайте `.env` до Git.
```bash
cd django
HOST_PORT=18080 docker compose up -d --build --wait
docker compose ps
docker compose exec web python manage.py test notes
```
Відкрийте http://localhost:18080, створіть нотатку, перевірте її після `docker compose restart web`. `HOST_PORT=18080 docker compose down` зупиняє сервіси; `-v` видаляє дані томів. Цей локальний Compose з PostgreSQL і Nginx не є хмарним Helm deployment.
