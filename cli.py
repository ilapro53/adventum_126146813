from argparse import ArgumentParser
from pathlib import Path

from posts2postgres import posts2postgres

arg_parser = ArgumentParser(
    prog='vk_page_parser',
    description='Парсит посты со страницы VK'
)
subparsers = arg_parser.add_subparsers(required=True)
arg_subparser_p2pg = subparsers.add_parser(
    'posts2pg',
    help='Парсить страницу VK и загрузить в postgres данные: id поста, дата, кол-во лайков'
)
arg_subparser_p2pg.set_defaults(func=posts2postgres)

arg_subparser_p2pg.add_argument(
    '-i', '--vk_page_id', type=int, required=True, help='ID страницы VK'
)
# arg_subparser_p2pg.add_argument('-tn', '--table_name', type=str, required=True)
arg_subparser_p2pg.add_argument(
    '-l', '--posts_limit', type=int, default=None,
    help='Лимит постов для парсинга (по умолчанию None - парсить все посты)'
)
arg_subparser_p2pg.add_argument(
    '-t', '-at', '--vk_access_token', type=str, default=None,
    help='Access token VK (по умолчанию None - использовать переменную окружения VK_ACCESS_TOKEN)'
)

arg_subparser_p2pg.add_argument('-ph', '--postgres_host', type=str, help='Имя хоста postgres')
arg_subparser_p2pg.add_argument('-po', '--postgres_port', type=int, help='Порт postgres')
arg_subparser_p2pg.add_argument('-pd', '--postgres_database', type=str, help='Имя базы данных postgres')
arg_subparser_p2pg.add_argument('-pu', '--postgres_user', type=str, help='Имя пользователя postgres')
arg_subparser_p2pg.add_argument('-pw', '--postgres_password', type=str, help='Пароль postgres')

arg_subparser_p2pg.add_argument(
    '-ll', '--log_level', type=int, default=1, help='Уровень логирования (0 - DEFAULT, 1 - INFO)'
)

arg_subparser_p2pg.add_argument(
    '-e', '--env', type=Path, default='.env',
    help='Путь к файлу с переменными окружения (по умолчанию .env)'
)
arg_subparser_p2pg.add_argument(
    '-d', '--drop', action='store_true', help='Удалить таблицу, если она существует'
)


def main():
    args = arg_parser.parse_args()
    args.func(
        vk_page_id=args.vk_page_id,
        # table_name=args.table_name,
        posts_limit=args.posts_limit,
        vk_access_token=args.vk_access_token,
        postgres_host=args.postgres_host,
        postgres_port=args.postgres_port,
        postgres_database=args.postgres_database,
        postgres_user=args.postgres_user,
        postgres_password=args.postgres_password,
        log_level=args.log_level,
        env_path=args.env,
        drop=args.drop
    )


if __name__ == '__main__':
    main()
