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
    string(name: 'ECR_REPOSITORY', defaultValue: '', description: 'Full lesson-7 ECR repository URL')
    string(name: 'GITOPS_URL', defaultValue: '', description: 'Separate HTTPS GitOps GitHub repository')
  }
  stages {
    stage('Checkout') {
      steps {
        checkout scm
        script {
          if (!(params.ECR_REPOSITORY ==~ /[0-9]{12}\.dkr\.ecr\.eu-north-1\.amazonaws\.com\/[a-z0-9][a-z0-9._\/-]+/)) {
            error('Set a valid lesson-7 ECR repository URL')
          }
          if (!(params.GITOPS_URL ==~ /https:\/\/github\.com\/[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+\.git/)) {
            error('Set the separate HTTPS GitHub GitOps repository URL')
          }
          env.ECR_REPOSITORY = params.ECR_REPOSITORY
          env.GITOPS_URL = params.GITOPS_URL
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
