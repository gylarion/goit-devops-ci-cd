#!/usr/bin/env bash
set -Eeuo pipefail

# Встановлює відсутні інструменти розробки у підтримуваних версіях Ubuntu/Debian.
# Якщо Django відсутній, встановлює його у віртуальне середовище користувача.

log() { printf '%s\n' "$*"; }
die() { printf 'Error: %s\n' "$*" >&2; exit 1; }

[[ $(uname -s) == Linux ]] || die 'This script requires Linux (Ubuntu or Debian).'
[[ -r /etc/os-release ]] || die 'Cannot identify the Linux distribution.'
# shellcheck disable=SC1091
. /etc/os-release
case "${ID:-}" in
  ubuntu|debian) distro=$ID ;;
  *) die 'Only Ubuntu and Debian are supported.' ;;
esac
[[ -n ${VERSION_CODENAME:-} ]] || die 'Missing VERSION_CODENAME in /etc/os-release.'
command -v apt-get >/dev/null || die 'apt-get is required.'

as_root() {
  if (( EUID == 0 )); then
    "$@"
  else
    command -v sudo >/dev/null || die 'Install sudo or run this script as root.'
    sudo "$@"
  fi
}

pkg_installed() {
  [[ $(dpkg-query -W -f='${db:Status-Status}' "$1" 2>/dev/null || true) == installed ]]
}

pkg_has_candidate() {
  apt-cache policy "$1" 2>/dev/null | grep -Eq 'Candidate: [^()]'
}

apt_updated=0
apt_update() {
  if (( ! apt_updated )); then
    as_root apt-get update
    apt_updated=1
  fi
}

python_ok() {
  command -v python3 >/dev/null &&
    python3 -c 'import sys; sys.exit(sys.version_info < (3, 9))' >/dev/null 2>&1
}

if ! python_ok; then
  log 'Installing Python 3 and venv support...'
  apt_update
  as_root apt-get install -y python3 python3-venv
  python_ok || die 'The distribution Python is older than 3.9. Use a supported release with Python 3.9+.'
else
  log "Python already installed: $(python3 --version)"
fi

docker_ok() { command -v docker >/dev/null && docker --version >/dev/null 2>&1; }
compose_ok() {
  { docker_ok && docker compose version >/dev/null 2>&1; } ||
    { command -v docker-compose >/dev/null && docker-compose version >/dev/null 2>&1; }
}

setup_docker_repo() {
  if [[ -f /etc/apt/sources.list.d/docker.sources && -f /etc/apt/keyrings/docker.asc ]]; then
    return
  fi
  apt_update
  as_root apt-get install -y ca-certificates curl
  as_root install -m 0755 -d /etc/apt/keyrings
  as_root curl -fsSL "https://download.docker.com/linux/${distro}/gpg" \
    -o /etc/apt/keyrings/docker.asc
  as_root chmod a+r /etc/apt/keyrings/docker.asc
  as_root tee /etc/apt/sources.list.d/docker.sources >/dev/null <<EOF
Types: deb
URIs: https://download.docker.com/linux/${distro}
Suites: ${VERSION_CODENAME}
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
EOF
  as_root apt-get update
  apt_updated=1
}

if ! docker_ok; then
  # Не видаляє та не замінює інше контейнерне середовище автоматично.
  for package in docker.io docker-doc docker-compose podman-docker containerd runc; do
    if pkg_installed "$package"; then
      die "Existing or conflicting package $package. Repair existing Docker or reconcile packages using the official installation documentation."
    fi
  done
  setup_docker_repo
  log 'Installing Docker Engine...'
  as_root apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin
else
  log "Docker already available: $(docker --version)"
fi

if ! compose_ok; then
  log 'Installing Docker Compose...'
  if pkg_installed docker.io; then
    # Зберігає наявний Docker Engine, яким керує дистрибутив.
    apt_update
    if pkg_has_candidate docker-compose-v2; then
      as_root apt-get install -y docker-compose-v2
    elif pkg_has_candidate docker-compose; then
      as_root apt-get install -y docker-compose
    else
      die 'No compatible Compose package found. Follow Docker Compose installation instructions.'
    fi
  else
    setup_docker_repo
    as_root apt-get install -y docker-compose-plugin
  fi
else
  log 'Docker Compose already available.'
fi
docker_ok || die 'Docker CLI verification failed.'
compose_ok || die 'Docker Compose verification failed.'

if python3 -m django --version >/dev/null 2>&1; then
  log "Django already installed for python3: $(python3 -m django --version)"
else
  venv_dir="${HOME}/.local/share/dev-tools/venv"
  if [[ ! -x ${venv_dir}/bin/python ]]; then
    log "Creating Django environment at ${venv_dir}..."
    # Команда venv --help може працювати без ensurepip в Ubuntu/Debian.
    if [[ $(command -v python3) == /usr/bin/python3 ]] && ! pkg_installed python3-venv; then
      apt_update
      as_root apt-get install -y python3-venv
    fi
    python3 -m venv "$venv_dir" || die 'Could not create a venv; install the matching python3-venv package.'
  fi
  if ! "${venv_dir}/bin/python" -m pip --version >/dev/null 2>&1; then
    "${venv_dir}/bin/python" -m ensurepip --upgrade || die 'pip is unavailable in the existing virtual environment.'
  fi
  if ! "${venv_dir}/bin/python" -m django --version >/dev/null 2>&1; then
    log 'Installing Django with pip in the virtual environment...'
    "${venv_dir}/bin/python" -m pip install Django
  else
    log 'Django already installed in the virtual environment.'
  fi
  "${venv_dir}/bin/python" -m django --version
  log "Use Django with: ${venv_dir}/bin/python -m django"
fi

log "Docker: $(docker --version)"
if docker compose version >/dev/null 2>&1; then
  docker compose version
else
  docker-compose version
fi
log "Python: $(python3 --version)"
if ! docker info >/dev/null 2>&1; then
  log 'Docker CLI is available, but daemon access was not verified. Check systemctl status docker and sudo docker info on the Linux host.'
fi
log 'Installation checks complete.'
