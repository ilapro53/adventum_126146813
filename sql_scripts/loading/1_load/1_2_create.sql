
CREATE SCHEMA IF NOT EXISTS vk_export;
CREATE TABLE IF NOT EXISTS vk_export.users_posts (
    user_id INT,
    post_id INT,
    post_date TIMESTAMP,
    likes_count INT,
    UNIQUE (user_id, post_id)
);