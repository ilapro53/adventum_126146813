
---------- [ Подготовка данных ] ----------



-- Просмотр исходной таблицы с данными о постах, загруженных с помощью утилиты 'posts2pg' (согласно README).
-- Таблица 'vk_export.users_posts' должна содержать как минимум: user_id, post_id, post_date, likes_count.
SELECT * FROM vk_export.users_posts;



-- Подготовка новых признаков
DROP TABLE IF EXISTS vk_export.users_posts_analysis;
CREATE TABLE vk_export.users_posts_analysis AS SELECT
    user_id,
    post_id,
    post_date,
    likes_count,
    MOD(EXTRACT(DOW FROM post_date) + 6, 7) + 1 AS post_dow, -- День недели публикации
    EXTRACT(HOUR FROM post_date) AS post_hour, -- Час публикации (от 0 до 23)
    post_date::TIME AS post_time, -- Время публикации
    EXTRACT(EPOCH FROM post_date::TIME) AS post_time_sec, -- Время публикации в секундах
    post_date - LAG(post_date) OVER (ORDER BY post_date) AS post_interval, -- Интервал между публикациями
    EXTRACT(EPOCH FROM (post_date - LAG(post_date) OVER (ORDER BY post_date))) AS post_interval_sec -- Интервал между публикациями в секундах
FROM vk_export.users_posts
    WHERE user_id = 302262930; -- Анализ только одного пользователя
-- Удаление первой записи для каждого пользователя, так как у нее нет предыдущего поста
DELETE FROM vk_export.users_posts_analysis 
WHERE post_interval IS NULL;
-- SELECT * FROM vk_export.users_posts_analysis LIMIT 10000;

-- Удаление выбросов с помощью межквартильного размаха
WITH
-- Вычисление статистик для признака 'post_interval_sec'
stats_post_interval_sec AS (
    SELECT
        3 AS n_iqr, -- Коэффициент для расчета границ (обычно 1.5, но увеличиваен для менее строгого отсечения выбросов).
                    -- Далее - аналогично.
        PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY post_interval_sec) AS q25, -- 0.25 квантиль
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY post_interval_sec) AS q50, -- 0.5 квантиль (медиана)
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY post_interval_sec) AS q75 -- 0.75 квантиль
    FROM vk_export.users_posts_analysis
),
-- Вычисление границ для признака 'post_interval_sec'
boundaries_post_interval_sec AS (
    SELECT
        q25 - n_iqr * (q75 - q25) AS lower, -- Нижняя граница
        q25 + n_iqr * (q75 - q25) AS upper -- Верхняя граница
                                           -- Далее - аналогично.
    FROM stats_post_interval_sec
),
-- Вычисление статистик для признака 'post_hour'
stats_post_hour AS (
    SELECT
        2 AS n_iqr, -- Коэффициент для расчета границ
        PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY post_hour) AS q25, -- 0.25 квантиль
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY post_hour) AS q50, -- 0.5 квантиль (медиана)
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY post_hour) AS q75 -- 0.75 квантиль
    FROM vk_export.users_posts_analysis
),
-- Вычисление границ для признака 'post_hour'
boundaries_post_hour AS (
    SELECT
        q25 - n_iqr * (q75 - q25) AS lower,
        q25 + n_iqr * (q75 - q25) AS upper
    FROM stats_post_hour
),
-- Вычисление статистик для признака 'post_dow'
stats_post_dow AS (
    SELECT
        2 AS n_iqr, -- Коэффициент для расчета границ
        PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY post_dow) AS q25, -- 0.25 квантиль
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY post_dow) AS q50, -- 0.5 квантиль (медиана)
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY post_dow) AS q75 -- 0.75 квантиль
    FROM vk_export.users_posts_analysis
),
-- Вычисление границ для признака 'post_dow'
boundaries_post_dow AS (
    SELECT
        q25 - n_iqr * (q75 - q25) AS lower,
        q25 + n_iqr * (q75 - q25) AS upper
    FROM stats_post_dow
),
-- Вычисление статистик для признака 'likes_count'
stats_likes_count AS (
    SELECT
        2 AS n_iqr, -- Коэффициент для расчета границ
        PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY likes_count) AS q25, -- 0.25 квантиль
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY likes_count) AS q50, -- 0.5 квантиль (медиана)
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY likes_count) AS q75 -- 0.75 квантиль
    FROM vk_export.users_posts_analysis
),
-- Вычисление границ для признака 'likes_count'
boundaries_likes_count AS (
    SELECT
        q25 - n_iqr * (q75 - q25) AS lower,
        q25 + n_iqr * (q75 - q25) AS upper
    FROM stats_likes_count
)
-- Удаление выбросов
DELETE FROM vk_export.users_posts_analysis
USING
    boundaries_post_interval_sec as bi,
    boundaries_post_hour as bt,
    boundaries_post_dow as bd,
    boundaries_likes_count as bl
WHERE
    post_interval_sec < bi.lower OR post_interval_sec > bi.upper OR
    post_hour < bt.lower OR post_hour > bt.upper OR
    post_dow < bd.lower OR post_dow > bd.upper OR
    likes_count < bl.lower OR likes_count > bl.upper
;
-- SELECT * FROM vk_export.users_posts_analysis LIMIT 100000;
-- SELECT COUNT(*) FROM vk_export.users_posts_analysis;


/*
 * СОЗДАНИЕ ЦИКЛИЧЕСКИХ ПРИЗНАКОВ для времени и дня недели
 * 
 * Теоритическая проблема: время и дни недели имеют циклическую природу (23:59 близко к 00:01,
 * воскресенье близко к понедельнику)

 * Решение: преобразование в синус и косинус
 */
ALTER TABLE vk_export.users_posts_analysis
ADD COLUMN IF NOT EXISTS hour_sin DOUBLE PRECISION,
ADD COLUMN IF NOT EXISTS hour_cos DOUBLE PRECISION,
ADD COLUMN IF NOT EXISTS time_sin DOUBLE PRECISION,
ADD COLUMN IF NOT EXISTS time_cos DOUBLE PRECISION,
ADD COLUMN IF NOT EXISTS dow_sin DOUBLE PRECISION,
ADD COLUMN IF NOT EXISTS dow_cos DOUBLE PRECISION;
UPDATE vk_export.users_posts_analysis t
SET
  time_sin = sin(2 * pi() * post_time_sec / 86400.0),
  time_cos = cos(2 * pi() * post_time_sec / 86400.0),
  hour_sin = sin(2 * pi() * post_hour / 24.0),
  hour_cos = cos(2 * pi() * post_hour / 24.0),
  dow_sin  = sin(2 * pi() * post_dow / 7.0),
  dow_cos  = cos(2 * pi() * post_dow / 7.0)
WHERE
    t.time_sin IS NULL OR
    t.time_cos IS NULL OR
    t.hour_sin IS NULL OR
    t.hour_cos IS NULL OR
    t.dow_sin IS NULL OR
    t.dow_cos IS NULL
;
-- SELECT * FROM vk_export.users_posts_analysis LIMIT 100000;



---------- [ Обзор данных ] ----------


-- Метрики по дням недели
SELECT
    post_dow,
    ROUND(AVG(likes_count), 2) AS avg_likes_count,
    PERCENTILE_CONT(0.5) WITHIN GROUP(ORDER BY likes_count) AS median_likes_count,
    COUNT(*) AS posts_count
FROM vk_export.users_posts_analysis
GROUP BY post_dow
ORDER BY post_dow;

-- Метрики по часам
SELECT
    post_hour,
    ROUND(AVG(likes_count), 2) AS avg_likes_count,
    PERCENTILE_CONT(0.5) WITHIN GROUP(ORDER BY likes_count) AS median_likes_count,
    COUNT(*) AS posts_count
FROM vk_export.users_posts_analysis
GROUP BY post_hour
ORDER BY post_hour;




---------- [ Корреляционный анализ и итоговый отчет ] ----------


-- ПОЛНЫЙ КОРРЕЛЯЦИОННЫЙ АНАЛИЗ всех признаков
WITH corrs AS (
    SELECT
        -- сырые
        corr(likes_count, post_dow) AS dow_corr,
        corr(likes_count, post_hour) AS hour_corr,
        corr(likes_count, post_time_sec) AS time_corr,
        corr(likes_count, post_interval_sec) AS interval_corr,
        -- цикличные
        corr(likes_count, time_sin) AS time_sin_corr,
        corr(likes_count, time_cos) AS time_cos_corr,
        corr(likes_count, hour_sin) AS hour_sin_corr,
        corr(likes_count, hour_cos) AS hour_cos_corr,
        corr(likes_count, dow_sin) AS dow_sin_corr,
        corr(likes_count, dow_cos) AS dow_cos_corr
    FROM vk_export.users_posts_analysis
)
SELECT l.*
FROM corrs
    CROSS JOIN lateral (
    VALUES ('dow_corr', dow_corr, ABS(dow_corr)),
         ('hour_corr', hour_corr, ABS(hour_corr)),
         ('time_corr', time_corr, ABS(time_corr)),
         ('time_sin_corr', time_sin_corr, ABS(time_sin_corr)),
         ('time_cos_corr', time_cos_corr, ABS(time_cos_corr)),
         ('hour_sin_corr', hour_sin_corr, ABS(hour_sin_corr)),
         ('hour_cos_corr', hour_cos_corr, ABS(hour_cos_corr)),
         ('dow_sin_corr', dow_sin_corr, ABS(dow_sin_corr)),
         ('dow_cos_corr', dow_cos_corr, ABS(dow_cos_corr)),
         ('interval_corr', interval_corr, ABS(interval_corr))
    ) AS l(stat, val, abs_val)
ORDER BY abs_val DESC;



-- ИТОГОВЫЙ ОТЧЕТ с наиболее значимыми корреляциями
-- (исключаем циклические признаки т.к. они не показали значимых результатов)
DROP TABLE IF EXISTS vk_export.report;
CREATE TABLE vk_export.report AS
WITH corrs AS (
    SELECT
        corr(likes_count, post_dow) AS dow_corr,
        corr(likes_count, post_time_sec) AS time_corr,
        corr(likes_count, post_interval_sec) AS interval_corr
    FROM vk_export.users_posts_analysis
)
SELECT l.*
FROM corrs
  CROSS JOIN lateral (
     VALUES ('dow_corr', dow_corr, ABS(dow_corr)),
             ('time_corr', time_corr, ABS(time_corr)),
             ('interval_corr', interval_corr, ABS(interval_corr))
  ) AS l(stat, val, abs_val)
ORDER BY abs_val DESC;
SELECT * FROM vk_export.report;


-- Результат: таблица 'report' с признаками корреляции и их абсолютными значениями
-- Отчет показывает, какие признаки наиболее сильно коррелируют с 'likes_count'
-- и их значение корреляции в порядке убывания по абсолютному значению.
-- Таблица экспортирована в файл 'report.csv'
