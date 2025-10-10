import os

from dotenv import load_dotenv
import pandas as pd
from psycopg2.extras import execute_values
from sqlalchemy import create_engine

from parser import parse_page


def _init(
        postgres_host=None,
        postgres_port=None,
        postgres_database=None,
        postgres_user=None,
        postgres_password=None,
        env_path='.env'
):
    load_dotenv(env_path)

    if postgres_host is None:
        postgres_host = os.getenv("POSTGRES_HOST")
    if postgres_port is None:
        postgres_port = os.getenv("POSTGRES_PORT")
    if postgres_database is None:
        postgres_database = os.getenv("POSTGRES_DATABASE")
    if postgres_user is None:
        postgres_user = os.getenv("POSTGRES_USER")
    if postgres_password is None:
        postgres_password = os.getenv("POSTGRES_PASSWORD")

    engine = create_engine(
        f'postgresql+psycopg2://{postgres_user}:{postgres_password}@{postgres_host}:{postgres_port}/{postgres_database}'
    )

    conn = engine.raw_connection()
    cursor = conn.cursor()

    return engine, conn, cursor


def read_file(path):
    with open(path, "r") as f:
        content = f.read()
    return content


def prep_data(posts, vk_page_id):
    fields_filter = ['id', 'date', 'likes']
    df = pd.DataFrame(posts)
    df['date'] = pd.to_datetime(df['date'], unit='s')
    df = df.loc[:, fields_filter]
    df['likes'] = df['likes'].apply(lambda x: x['count'])
    df['user_id'] = vk_page_id
    df = df.rename(
        {
            'id': 'post_id',
            'date': 'post_date',
            'likes': 'likes_count'
        },
        axis=1
    )
    df = df[['user_id', 'post_id', 'post_date', 'likes_count']]
    return df


def posts2postgres(
        vk_page_id: int,
        posts_limit=None,
        vk_access_token=None,
        postgres_host=None,
        postgres_port=None,
        postgres_database=None,
        postgres_user=None,
        postgres_password=None,
        env_path='.env',
        log_level=1,
        drop=False
):
    try:
        if log_level >= 1:
            print(f'Подключение к postgres...')

        engine, conn, cursor = _init(
            postgres_host=postgres_host,
            postgres_port=postgres_port,
            postgres_database=postgres_database,
            postgres_user=postgres_user,
            postgres_password=postgres_password,
            env_path=env_path
        )

        if log_level >= 1:
            print(f'Парсинг страницы {vk_page_id}...')

        posts = parse_page(
            vk_page_id,
            access_token=vk_access_token,
            env_path=env_path,
            limit=posts_limit
        )

        posts = prep_data(posts, vk_page_id=vk_page_id)

        if log_level >= 1:
            print(f'Запись {len(posts)} постов в таблицу...')

        # ------ [ Чтение скриптов ] ------

        if log_level >= 1:
            print('Чтение скриптов...')

        sql_queries = dict()
        sql_queries['loading'] = dict()
        sql_queries['processing'] = dict()
        sql_queries['export'] = dict()

        # загрузка
        sql_queries['loading']['drop'] = read_file(
            'sql_scripts/loading/1_load/1_1_drop.sql'
        )
        sql_queries['loading']['create'] = read_file(
            'sql_scripts/loading/1_load/1_2_create.sql'
        )
        sql_queries['loading']['fill.template'] = read_file(
            'sql_scripts/loading/1_load/1_3_fill.template.sql'
        )

        # ------ [ Загрузка таблицы в БД ] ------ 

        if log_level >= 1:
            print(f'Загрузка таблицы в БД...')

        # Удаление старой таблицы
        if drop:
            if log_level >= 1:
                print('\tУдаление старой таблицы...')
            cursor.execute(sql_queries['loading']['drop'])

        # Создание новой таблицы
        if log_level >= 1:
            print('\tСоздание новой таблицы...')
        cursor.execute(sql_queries['loading']['create'])

        # Заполение таблицы
        if log_level >= 1:
            print('\tЗаполение таблицы...')
        lst_posts = posts.apply(lambda x: x.to_list(), axis=1).to_list()
        fill_template_query = sql_queries['loading']['fill.template']
        execute_values(cursor, fill_template_query, lst_posts)

        if log_level >= 1:
            print(f'Закрытие соединения с postgres...')

        conn.commit()
        conn.close()
        engine.dispose()

        if log_level >= 1:
            print(f'Успешно')
    except Exception as e:
        try:
            # noinspection PyUnboundLocalVariable
            if conn:
                # noinspection PyUnboundLocalVariable
                conn.close()
        except UnboundLocalError:
            pass

        try:
            # noinspection PyUnboundLocalVariable
            if engine:
                # noinspection PyUnboundLocalVariable
                engine.dispose()
        except UnboundLocalError:
            pass

        raise e


if __name__ == '__main__':
    pass
