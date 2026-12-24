# ДЗ3 — Linux адміністрування

## Мета і структура
`install_dev_tools.sh` автоматизує інсталяцію Docker Engine, Docker Compose, Python ≥3.9 і Django на Ubuntu/Debian та пропускає наявні компоненти при повторному запуску.

## Вимоги та запуск
Ubuntu 22.04+ або Debian 11+, інтернет, `sudo` або root. Docker встановлюється з офіційного APT-репозиторію. Django через pip у `~/.local/share/dev-tools/venv`, якщо не доступний системному Python. Скрипт не замінює робочий Docker і не додає користувача до групи docker.
```bash
chmod u+x install_dev_tools.sh
bash -n install_dev_tools.sh
./install_dev_tools.sh
./install_dev_tools.sh
docker --version
docker compose version
python3 --version
~/.local/share/dev-tools/venv/bin/python -m django --version
```
Якщо Django системний, використовуйте `python3 -m django --version`. Для повної перевірки daemon у Linux VM: `sudo docker info`, `sudo docker run --rm hello-world`.
