#!/usr/bin/env bash
set -euo pipefail

# Проверка на наличие .env
if [ ! -f ".env" ]; then
    echo "❌ Файл .env не найден! Скопируйте .env.example и заполните свои значения:"
    echo "cp .env.example .env"
    exit 1
fi

chmod 600 .env

# Скрипт ставит Docker и запускает контейнеры — нужен root либо группа docker
if [ "$(id -u)" -ne 0 ] && ! docker info >/dev/null 2>&1; then
    echo "❌ Запустите через sudo или добавьте пользователя в группу docker"
    exit 1
fi

# Загружаем переменные из .env
source .env

# Значения по умолчанию, если в .env их нет (иначе set -u уронит скрипт)
BIND_IP="${BIND_IP:-127.0.0.1}"
APACHE_IP_BINDING="${APACHE_IP_BINDING:-0.0.0.0}"
NEXTCLOUD_UPLOAD_LIMIT="${NEXTCLOUD_UPLOAD_LIMIT:-10G}"
NEXTCLOUD_MEMORY_LIMIT="${NEXTCLOUD_MEMORY_LIMIT:-1024M}"

echo "🚀 Установка Nextcloud All-in-One..."
echo "ℹ️  Админка AIO будет слушать на $BIND_IP:8080 и $BIND_IP:8443"

# Устанавливаем Docker, если не установлен
if ! command -v docker &> /dev/null; then
    echo "📦 Устанавливаю Docker..."
    curl -fsSL https://get.docker.com | sh
fi

# Повторный запуск не должен падать на занятом имени контейнера
NAME=nextcloud-aio-mastercontainer
if docker container inspect "$NAME" >/dev/null 2>&1; then
    echo "ℹ️  Контейнер $NAME уже существует, запускаю его без изменений."
    echo "   Чтобы применить новые значения из .env: docker rm -f $NAME && ./install.sh (данные останутся в томе)"
    docker start "$NAME" >/dev/null
else
    # Логин админа, пароль и доверенные домены здесь НЕ задаются: mastercontainer их не читает.
    # Passphrase он генерирует сам и показывает в веб-интерфейсе на :8080.
    # Порты 8080/8443 — это админка AIO, наружу её выставлять нельзя (см. BIND_IP).
    docker run -d \
      --init \
      --sig-proxy=false \
      --name "$NAME" \
      --restart always \
      -p 80:80 \
      -p "$BIND_IP":8080:8080 \
      -p "$BIND_IP":8443:8443 \
      -e APACHE_IP_BINDING="$APACHE_IP_BINDING" \
      -e NEXTCLOUD_UPLOAD_LIMIT="$NEXTCLOUD_UPLOAD_LIMIT" \
      -e NEXTCLOUD_MEMORY_LIMIT="$NEXTCLOUD_MEMORY_LIMIT" \
      -v nextcloud_aio_mastercontainer:/mnt/docker-aio-config \
      -v /var/run/docker.sock:/var/run/docker.sock:ro \
      ghcr.io/nextcloud-releases/all-in-one:latest >/dev/null
fi

echo "⏳ Жду, пока поднимется админка..."
for _ in $(seq 60); do
    # Без -f: запросам не из браузера AIO отвечает 403, это тоже «поднялась»
    if curl -ksS -o /dev/null "https://$BIND_IP:8080" 2>/dev/null; then READY=1; break; fi
    sleep 2
done
if [ -z "${READY:-}" ]; then
    echo "❌ Админка не ответила за 2 минуты. Последние строки лога:" >&2
    docker logs --tail 20 "$NAME" >&2
    exit 1
fi

echo "✅ Готово. Откройте https://$BIND_IP:8080"
echo "🔑 Сохраните passphrase с этой страницы: он показывается один раз."
if [ "$BIND_IP" = "127.0.0.1" ]; then
    echo "ℹ️  С другого компьютера: ssh -L 8080:127.0.0.1:8080 user@server"
fi
echo "⚠️  Браузер предупредит о самоподписанном сертификате, для :8080 это нормально."
