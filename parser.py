
from itertools import count
from re import T
import pandas as pd
from vk_api import VkApi
from dotenv import load_dotenv
import os
from datetime import datetime

def _init(access_token=None, env_path='.env'):
    load_dotenv(env_path)

    if not access_token:
        access_token = os.getenv("ACCESS_TOKEN")

    return VkApi(
        api_version="5.199",
        token=access_token
    )

def resolve_screen_name(page_id, access_token=None, env_path='.env'):
    #https://dev.vk.com/ru/utils.resolveScreenName
    vk_session = _init(
        access_token=access_token,
        env_path=env_path
    )
    
    vk = vk_session.get_api()
    posts = vk.utils.resolveScreenName(
        screen_name=page_id
    )
    return posts

def parse_page(page_id, limit=None, access_token=None, env_path='.env'):
    vk_session = _init(
        access_token=access_token,
        env_path=env_path
    )
    vk = vk_session.get_api()

    if limit is None:
        limit = float('inf')
    
    i = 0
    all_posts = list()
    while True:
        i+=1
        offset = (i-1)*100

        if limit - offset < 100:
            if limit - offset >= 0:
                posts_count = limit - offset
            else:
                posts_count = limit
        else:
            posts_count = 100

        if limit - offset == 0:
            break

        if posts_count == 0:
            break
        
        posts = vk.wall.get(
            owner_id=page_id,
            count=posts_count,
            offset=offset
        )
        
        limit = min(posts['count'], limit)
        all_posts.extend(posts['items'])

        if offset + 100 >= limit:
            break
    
    return all_posts

if __name__ == '__main__':
    pass