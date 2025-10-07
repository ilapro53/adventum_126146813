
Оглавление
- [Использование CLI](#использование-cli)
  - [Параметры CLI и .env](#параметры-cli-и-env)
- [Скрипты SQL](#скрипты-sql)
  - [Скрипты SQL для работы программы](#скрипты-sql-для-работы-программы)

## Использование CLI

Чтобы использовать CLI, нужно запустить скрипт `cli.py` с нужными аргументами. 

Утилиты CLI:
- `posts2pg` - парсить страницу VK и загрузить в postgres данные: id поста, дата, кол-во лайков

Параметры `posts2pg`:
```
options:
  -h, --help            show this help message and exit
  -i VK_PAGE_ID, --vk_page_id VK_PAGE_ID
                        ID страницы VK
  -l POSTS_LIMIT, --posts_limit POSTS_LIMIT
                        Лимит постов для парсинга (по умолчанию None - парсить все посты)
  -t VK_ACCESS_TOKEN, -at VK_ACCESS_TOKEN, --vk_access_token VK_ACCESS_TOKEN
                        Access token VK (по умолчанию None - использовать переменную окружения VK_ACCESS_TOKEN)
  -ph POSTGRES_HOST, --postgres_host POSTGRES_HOST
                        Имя хоста postgres
  -po POSTGRES_PORT, --postgres_port POSTGRES_PORT
                        Порт postgres
  -pd POSTGRES_DATABASE, --postgres_database POSTGRES_DATABASE
                        Имя базы данных postgres
  -pu POSTGRES_USER, --postgres_user POSTGRES_USER
                        Имя пользователя postgres
  -pw POSTGRES_PASSWORD, --postgres_password POSTGRES_PASSWORD
                        Пароль postgres
  -ll LOG_LEVEL, --log_level LOG_LEVEL
                        Уровень логирования (0 - DEFAULT, 1 - INFO)
  -e ENV, --env ENV     Путь к файлу с переменными окружения (по умолчанию .env)
  -d, --drop            Удалить таблицу, если она существует
```

CLI может брать аргументы из `.env` файла, если они не указаны в CLI и файл `.env` существует. Путь к файлу `*.env` можно указать с помощью параметра `-e` или `--env`. Путь по умолчанию - `.env` (`./.env`).

Пример `.env` файла:

```
ACCESS_TOKEN=myverylongaccesstoken01234567890123456789abcdefghijklmnopqrstuvw012345
POSTGRES_HOST=127.0.0.1
POSTGRES_PORT=9432
POSTGRES_DATABASE=postgres
POSTGRES_USER=postgres
POSTGRES_PASSWORD=mysecretpassword
```

### Параметры CLI и .env

Параметры CLI и .env файла могут дублироваться. В этом случае приоритет имеет аргумент CLI.

Таблица соответствия параметров CLI и .env файла:
| Описание | Параметр CLI | Параметр .env |
|----------|--------------|---------------|
| access_token VK | -t, -at, --access_token          | ACCESS_TOKEN |
| Хост PostgreSQL | -ph, --postgres_host          | POSTGRES_HOST |
| Порт PostgreSQL | -po, --postgres_port          | POSTGRES_PORT |
| База данных PostgreSQL | -pd, --postgres_database          | POSTGRES_DATABASE |
| Пользователь PostgreSQL | -pu, --postgres_user          | POSTGRES_USER |
| Пароль PostgreSQL | -pw, --postgres_password          | POSTGRES_PASSWORD |


## Скрипты SQL

### Скрипты SQL для работы программы

В папке `sql` находятся скрипты SQL, которые могут быть использованы для работы с PostgreSQL.

В подпапке `sql/loading` находятся скрипты SQL, которые используются для загрузки данных в PostgreSQL.

