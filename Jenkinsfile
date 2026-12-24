pipeline {
  agent {
    kubernetes {
      yaml '''
apiVersion: v1
kind: Pod
spec:
  serviceAccountName: kaniko-agent
  containers:
  - name: kaniko
    image: gcr.io/kaniko-project/executor:v1.23.2-debug
    command: ["/busybox/cat"]
    tty: true
    env:
    - name: AWS_SDK_LOAD_CONFIG
      value: "true"
    - name: AWS_EC2_METADATA_DISABLED
      value: "true"
    - name: AWS_REGION
      value: eu-north-1
    resources:
      requests:
        cpu: 200m
        memory: 256Mi
      limits:
        cpu: 1000m
        memory: 1024Mi
  - name: git
    image: alpine/git:latest
    command: ["/bin/sh", "-c", "cat"]
    tty: true
    securityContext:
      runAsUser: 1000
      runAsGroup: 1000
    env:
    - name: HOME
      value: /tmp
'''
    }
  }
  options {
    skipDefaultCheckout(true)
    disableConcurrentBuilds()
    timeout(time: 40, unit: 'MINUTES')
  }
  triggers { pollSCM('H/5 * * * *') }
  parameters {
    string(name: 'ECR_REPOSITORY', defaultValue: '', description: 'ECR URL у eu-north-1 (або GOIT_ECR_REPOSITORY)')
    string(name: 'GITOPS_URL', defaultValue: '', description: 'HTTPS GitOps URL (або GOIT_GITOPS_URL)')
  }
  stages {
    stage('Checkout') {
      steps {
        checkout scm
        script {
          // Ручні параметри мають пріоритет; pollSCM використовує налаштовані глобальні URL.
          def ecrRepository = params.ECR_REPOSITORY?.trim() ?: env.GOIT_ECR_REPOSITORY?.trim() ?: ''
          def gitopsUrl = params.GITOPS_URL?.trim() ?: env.GOIT_GITOPS_URL?.trim() ?: ''
          if (!(ecrRepository ==~ /[0-9]{12}\.dkr\.ecr\.eu-north-1\.amazonaws\.com\/[a-z0-9][a-z0-9._\/-]+/)) {
            error('Set a valid eu-north-1 ECR_REPOSITORY or GOIT_ECR_REPOSITORY')
          }
          if (!(gitopsUrl ==~ /https:\/\/github\.com\/[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+\.git/)) {
            error('Set a valid GitOps GITOPS_URL or GOIT_GITOPS_URL (HTTPS .git)')
          }
          env.ECR_REPOSITORY = ecrRepository
          env.GITOPS_URL = gitopsUrl
          env.IMAGE_TAG = sh(script: 'git rev-parse --short=12 HEAD', returnStdout: true).trim() + '-' + env.BUILD_NUMBER
        }
      }
    }
    stage('Build and push to ECR') {
      steps {
        container(name: 'kaniko', shell: '/busybox/sh') {
          sh '''#!/busybox/sh
set -eu
registry=${ECR_REPOSITORY%%/*}
mkdir -p /kaniko/.docker
printf '{"credHelpers":{"%s":"ecr-login"}}\\n' "$registry" > /kaniko/.docker/config.json
/kaniko/executor --context "dir://$WORKSPACE/django" --dockerfile "$WORKSPACE/django/Dockerfile" --destination "$ECR_REPOSITORY:$IMAGE_TAG"
'''
        }
      }
    }
    stage('Update GitOps main') {
      steps {
        container('git') {
          withCredentials([usernamePassword(credentialsId: 'gitops-write', usernameVariable: 'GIT_USER', passwordVariable: 'GIT_TOKEN')]) {
            sh '''#!/bin/sh
set +x
set -eu
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cat > "$tmp/askpass" <<'ASK'
#!/bin/sh
case "$1" in
  *Username*) printf '%s\\n' "$GIT_USER" ;;
  *) printf '%s\\n' "$GIT_TOKEN" ;;
esac
ASK
chmod 700 "$tmp/askpass"
export GIT_ASKPASS="$tmp/askpass" GIT_TERMINAL_PROMPT=0 LC_ALL=C
git -c credential.helper= clone --branch main --single-branch "$GITOPS_URL" "$tmp/repo"
cd "$tmp/repo"
# Змінюємо лише тег образу в окремому GitOps-репозиторії.
sh "$WORKSPACE/scripts/update-image-tag.sh" charts/django-app/values.yaml "$IMAGE_TAG"
git diff --check
git diff --quiet && exit 0
git config user.name "Jenkins CI"
git config user.email "jenkins-ci@example.invalid"
git add charts/django-app/values.yaml
git commit -m "Deploy Django image $IMAGE_TAG"
git -c credential.helper= push origin HEAD:main
'''
          }
        }
      }
    }
  }
}
