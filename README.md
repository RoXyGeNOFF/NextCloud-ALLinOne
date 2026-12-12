# Nextcloud All-in-One — скрипт установки

[![CI](https://github.com/RoXyGeNOFF/NextCloud-ALLinOne/actions/workflows/ci.yml/badge.svg)](https://github.com/RoXyGeNOFF/NextCloud-ALLinOne/actions/workflows/ci.yml)

Однофайловый bash-скрипт: ставит Docker (если его нет) и поднимает mastercontainer
Nextcloud All-in-One одной командой. Дальше Nextcloud настраивается через веб-интерфейс AIO.

## Что ставится

| Компонент | Образ / источник | Версия |
|---|---|---|
| Docker | `curl -fsSL https://get.docker.com \| sh` | последняя стабильная, не фиксируется |
| Nextcloud AIO mastercontainer | `ghcr.io/nextcloud-releases/all-in-one:latest` | тег `latest`, не запинен |

Остальные контейнеры (Apache, PostgreSQL, Redis, Collabora, Talk, Imaginary и т.д.)
разворачивает сам mastercontainer из веб-интерфейса — скрипт их не трогает.

## Требования

- Linux x86_64 с systemd (Debian/Ubuntu/CentOS — то, что поддерживает get.docker.com)
- root или пользователь в группе `docker`
- Свободные порты 80, 8080, 8443
- ~2 ГБ RAM минимум, реально — от 4 ГБ

## Быстрый старт

```bash
git clone https://github.com/RoXyGeNOFF/NextCloud-ALLinOne.git
cd NextCloud-ALLinOne
cp .env.example .env
nano .env          # при необходимости поправить BIND_IP
chmod +x install.sh
sudo ./install.sh
```

Затем открыть админку AIO: `https://127.0.0.1:8080` (или `https://<BIND_IP>:8080`).
При `BIND_IP=127.0.0.1` с другой машины — через SSH-туннель:

```bash
ssh -L 8080:127.0.0.1:8080 user@server
```

Сертификат самоподписанный — исключение в браузере подтверждается вручную.

## Что делает скрипт по шагам

1. Проверяет наличие `.env`, ставит на него права `600`.
2. Проверяет права: root либо доступный `docker info`.
3. Загружает `.env`, подставляет значения по умолчанию для незаданных переменных.
4. Ставит Docker, если `docker` не найден в `PATH`.
5. Запускает `nextcloud-aio-mastercontainer` с `--restart always`, томом
   `nextcloud_aio_mastercontainer` и прокинутым read-only `docker.sock`.
6. Ждёт ответа админки и печатает её адрес. Если админка не поднялась, показывает лог и завершается с ошибкой.

Повторный запуск безопасен: существующий контейнер не пересоздаётся.

## Переменные .env

| Переменная | По умолчанию | Что делает |
|---|---|---|
| `BIND_IP` | `127.0.0.1` | IP, на котором слушает админка AIO (8080/8443) |
| `APACHE_IP_BINDING` | `0.0.0.0` | IP, на котором слушает сам Nextcloud (контейнер Apache, 443) |
| `NEXTCLOUD_UPLOAD_LIMIT` | `10G` | Максимальный размер загружаемого файла |
| `NEXTCLOUD_MEMORY_LIMIT` | `1024M` | PHP memory limit |

Логин, пароль админа и домен в `.env` **не задаются** — mastercontainer AIO такие
переменные не читает. Passphrase генерируется автоматически при первом запуске и
показывается в веб-интерфейсе AIO на `:8080`; домен вводится там же.

## Ограничения и безопасность

- **Порты 8080/8443 — это админка AIO, а не Nextcloud.** Выставлять их в интернет нельзя:
  оттуда управляются все контейнеры и бэкапы. По умолчанию биндинг на `127.0.0.1`.
- Порт 80 биндится на все интерфейсы — он нужен для ACME-проверки при выпуске
  Let's Encrypt-сертификата.
- Контейнеру прокинут `/var/run/docker.sock` (пусть и `:ro`) — это фактически права root
  на хосте. Так устроен AIO, иначе он не умеет.
- Тег образа `latest` и версия Docker не зафиксированы: повторный запуск скрипта на другой
  машине может дать другую версию.
- Скрипт рассчитан на чистый сервер. Имена контейнера `nextcloud-aio-mastercontainer` и тома
  `nextcloud_aio_mastercontainer` менять нельзя, их ждёт сам AIO.
- `.env` в репозиторий коммитить не нужно.

## Удаление

```bash
sudo docker stop nextcloud-aio-mastercontainer
sudo docker rm nextcloud-aio-mastercontainer
# контейнеры, которые создал сам AIO
sudo docker ps -a --filter "name=nextcloud-aio" -q | xargs -r sudo docker rm -f
# ВНИМАНИЕ: удаляет все данные Nextcloud безвозвратно
sudo docker volume ls --filter "name=nextcloud_aio" -q | xargs -r sudo docker volume rm
sudo docker network rm nextcloud-aio 2>/dev/null
```

---

## 💖 Поддержать разработчика (USDT TRC20)

Адрес: `TDb2rmYkYGoX2o322JmPR12oAUJbkgtaWg`

![QR-код для доната](donate_qr.jpeg)
