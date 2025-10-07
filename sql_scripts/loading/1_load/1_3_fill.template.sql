INSERT INTO vk_export.users_posts (
    user_id,
    post_id,
    post_date,
    likes_count
)
VALUES %s
ON CONFLICT (user_id, post_id) DO UPDATE
    SET post_date = EXCLUDED.post_date,
        likes_count = EXCLUDED.likes_count