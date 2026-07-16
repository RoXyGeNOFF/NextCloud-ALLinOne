#!/usr/bin/env bash
set -euo pipefail

# Проверка на наличие .env
if [ ! -f ".env" ]; then
    echo "❌ Файл .env не найден! Скопируйте .env.example и заполните свои значения:"
    echo "cp .env.example .env"
    exit 1
fi

# .env отдаётся докеру через --env-file, посторонним его читать незачем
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

# Запускаем Nextcloud AIO
# Логин админа, пароль и доверенные домены здесь НЕ задаются: mastercontainer их не читает.
# Passphrase генерируется им самим при первом запуске и показывается в веб-интерфейсе на :8080.
# Порты 8080/8443 — это админка AIO, наружу её выставлять нельзя (см. BIND_IP).
docker run \
  --sig-proxy=false \
  --name nextcloud-aio-mastercontainer \
  --restart always \
  --env-file .env \
  -p 80:80 \
  -p "$BIND_IP":8080:8080 \
  -p "$BIND_IP":8443:8443 \
  -e APACHE_IP_BINDING="$APACHE_IP_BINDING" \
  -e NEXTCLOUD_UPLOAD_LIMIT="$NEXTCLOUD_UPLOAD_LIMIT" \
  -e NEXTCLOUD_MEMORY_LIMIT="$NEXTCLOUD_MEMORY_LIMIT" \
  -v nextcloud_aio_mastercontainer:/mnt/docker-aio-config \
  -v /var/run/docker.sock:/var/run/docker.sock:ro \
  ghcr.io/nextcloud-releases/all-in-one:latest

echo "✅ Nextcloud запущен!"
echo "🌐 Открой в браузере: https://$BIND_IP:8443"
echo "🔑 Пароль (passphrase) AIO сгенерирован автоматически — он показан на этой странице при первом входе, сохрани его."
if [ "$BIND_IP" = "127.0.0.1" ]; then
    echo "ℹ️  Админка доступна только с самого сервера. С другой машины — через SSH-туннель:"
    echo "    ssh -L 8443:127.0.0.1:8443 user@server"
fi
echo "⚠️ Если сертификат не доверенный — просто подтверди исключение (для локальной сети это нормально)."

echo ""
echo "💖 Поддержать разработчика (USDT TRC20)"
echo "Адрес: TDb2rmYkYGoX2o322JmPR12oAUJbkgtaWg"
echo "QR-код сохранён в файле donate_qr.jpeg"

# Попробовать открыть QR-код автоматически
if command -v xdg-open &> /dev/null; then
    xdg-open donate_qr.jpeg
elif command -v open &> /dev/null; then
    open donate_qr.jpeg
fi
