# ДЗ4 — Docker: Django, PostgreSQL, Nginx

## Мета і структура
- `Dockerfile`, `requirements.txt`: Django/Gunicorn, міграції й статичні файли.
- `docker-compose.yml`: три сервіси `web`, `db`, `nginx` і томи PostgreSQL та static.
- `nginx/nginx.conf`: HTTP на 80 → `web:8000`.
- `notes/`: застосунок нотаток і тести.

## Запуск
Потрібні Docker Engine і Compose. Скопіюйте `.env.example` у `.env`, налаштуйте локальні паролі до першого запуску; `.env` не комітьте. Зміна пароля в `.env` не змінює пароль вже створеної БД.
```bash
docker compose config --quiet
HOST_PORT=18080 docker compose up -d --build --wait
docker compose ps
```
Відкрийте http://localhost:18080. Nginx доступний лише на 127.0.0.1. Створіть нотатку, перезапустіть web та перевірте її збереження.
```bash
docker compose exec web python manage.py check
docker compose exec web python manage.py test notes
docker compose exec db pg_isready -U django -d docker_homework
docker compose restart web
HOST_PORT=18080 docker compose down
```
Якщо змінено користувача або БД, підставте власні значення. `down` зберігає дані; `down -v` видаляє томи, застосовуйте лише до непотрібних демонстраційних даних.
