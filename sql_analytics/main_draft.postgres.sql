
---------- [ Подготовка данных ] ----------

SELECT * FROM vk_export.users_posts;

-- SELECT
--     MOD(day_of_week_number + 6, 7) + 1
-- FROM (
--         SELECT EXTRACT(DOW FROM '2025-10-06 12:00:00.000000'::TIMESTAMP) AS day_of_week_number
--         UNION ALL
--         SELECT EXTRACT(DOW FROM '2025-10-07 12:00:00.000000'::TIMESTAMP)
--         UNION ALL
--         SELECT EXTRACT(DOW FROM '2025-10-08 12:00:00.000000'::TIMESTAMP)
--         UNION ALL
--         SELECT EXTRACT(DOW FROM '2025-10-09 12:00:00.000000'::TIMESTAMP)
--         UNION ALL
--         SELECT EXTRACT(DOW FROM '2025-10-10 12:00:00.000000'::TIMESTAMP)
--         UNION ALL
--         SELECT EXTRACT(DOW FROM '2025-10-11 12:00:00.000000'::TIMESTAMP)
--         UNION ALL
--         SELECT EXTRACT(DOW FROM '2025-10-12 12:00:00.000000'::TIMESTAMP)
--      ) as w
-- ;

-- Подготовка новых признаков
DROP TABLE IF EXISTS vk_export.users_posts_analysis;
CREATE TABLE vk_export.users_posts_analysis AS SELECT
    user_id,
    post_id,
    post_date,
    likes_count,
    MOD(EXTRACT(DOW FROM post_date) + 6, 7) + 1 AS post_dow,
    EXTRACT(HOUR FROM post_date) AS post_hour,
    post_date::TIME AS post_time,
    EXTRACT(EPOCH FROM post_date::TIME) AS post_time_sec,
    post_date - LAG(post_date) OVER (ORDER BY post_date) AS post_interval,
    EXTRACT(EPOCH FROM (post_date - LAG(post_date) OVER (ORDER BY post_date))) AS post_interval_sec
FROM vk_export.users_posts;
DELETE FROM vk_export.users_posts_analysis
WHERE post_interval IS NULL
    AND user_id = 302262930;
SELECT * FROM vk_export.users_posts_analysis LIMIT 10000;

-- Уделение выбросов
WITH
stats_post_interval_sec AS (
    SELECT
        1.5 AS n_iqr,
        MIN(post_interval_sec) AS mn,
        PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY post_interval_sec) AS q25,
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY post_interval_sec) AS q50,
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY post_interval_sec) AS q75,
        MAX(post_interval_sec) AS mx
    FROM vk_export.users_posts_analysis
),
boundaries_post_interval_sec AS (
    SELECT
        q25 - n_iqr * (q75 - q25) AS lower,
        q25 + n_iqr * (q75 - q25) AS upper
    FROM stats_post_interval_sec
),
stats_post_hour AS (
    SELECT
        1.5 AS n_iqr,
        MIN(post_hour) AS mn,
        PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY post_hour) AS q25,
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY post_hour) AS q50,
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY post_hour) AS q75,
        MAX(post_hour) AS mx
    FROM vk_export.users_posts_analysis
),
boundaries_post_hour AS (
    SELECT
        q25 - n_iqr * (q75 - q25) AS lower,
        q25 + n_iqr * (q75 - q25) AS upper
    FROM stats_post_hour
),
stats_post_dow AS (
    SELECT
        1.5 AS n_iqr,
        MIN(post_dow) AS mn,
        PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY post_dow) AS q25,
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY post_dow) AS q50,
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY post_dow) AS q75,
        MAX(post_dow) AS mx
    FROM vk_export.users_posts_analysis
),
boundaries_post_dow AS (
    SELECT
        q25 - n_iqr * (q75 - q25) AS lower,
        q25 + n_iqr * (q75 - q25) AS upper
    FROM stats_post_dow
),
stats_likes_count AS (
    SELECT
        1.5 AS n_iqr,
        MIN(likes_count) AS mn,
        PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY likes_count) AS q25,
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY likes_count) AS q50,
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY likes_count) AS q75,
        MAX(likes_count) AS mx
    FROM vk_export.users_posts_analysis
),
boundaries_likes_count AS (
    SELECT
        q25 - n_iqr * (q75 - q25) AS lower,
        q25 + n_iqr * (q75 - q25) AS upper
    FROM stats_likes_count
)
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
SELECT * FROM vk_export.users_posts_analysis;


-- Стандартизация интервала между постами
ALTER TABLE vk_export.users_posts_analysis
ADD COLUMN std_post_interval DOUBLE PRECISION;
WITH stats_post_interval_sec AS (
    SELECT
        MIN(post_interval_sec) FILTER (WHERE post_interval_sec IS NOT NULL) AS min_interval,
        MAX(post_interval_sec) FILTER (WHERE post_interval_sec IS NOT NULL) AS max_interval,
        AVG(post_interval_sec) FILTER (WHERE post_interval_sec IS NOT NULL) AS avg_interval,
        STDDEV(post_interval_sec) FILTER (WHERE post_interval_sec IS NOT NULL) AS stddev_interval
    FROM vk_export.users_posts_analysis
)
UPDATE vk_export.users_posts_analysis AS t
SET std_post_interval =
    CASE
        WHEN t.post_interval_sec IS NULL THEN NULL
        ELSE (post_interval_sec - si.avg_interval) / si.stddev_interval
    END
FROM stats_post_interval_sec AS si;
SELECT * FROM vk_export.users_posts_analysis
ORDER BY std_post_interval
LIMIT 100000;


-- Стандартизация лайков
ALTER TABLE vk_export.users_posts_analysis
ADD COLUMN std_likes_count DOUBLE PRECISION;
WITH stats_likes_count AS (
    SELECT
        MIN(likes_count) FILTER (WHERE likes_count IS NOT NULL) AS min_likes,
        MAX(likes_count) FILTER (WHERE likes_count IS NOT NULL) AS max_likes,
        AVG(likes_count) FILTER (WHERE likes_count IS NOT NULL) AS avg_likes,
        STDDEV(likes_count) FILTER (WHERE likes_count IS NOT NULL) AS stddev_likes
    FROM vk_export.users_posts_analysis
)
UPDATE vk_export.users_posts_analysis AS t
SET std_likes_count =
    CASE
        WHEN t.likes_count IS NULL THEN NULL
        ELSE (likes_count - si.avg_likes) / si.stddev_likes
    END
FROM stats_likes_count AS si;
SELECT * FROM vk_export.users_posts_analysis
ORDER BY std_likes_count
LIMIT 100000;


-- Циклические признаки часа и дня недели
ALTER TABLE vk_export.users_posts_analysis
ADD COLUMN IF NOT EXISTS hour_sin DOUBLE PRECISION,
ADD COLUMN IF NOT EXISTS hour_cos DOUBLE PRECISION,
ADD COLUMN IF NOT EXISTS time_sin DOUBLE PRECISION,
ADD COLUMN IF NOT EXISTS time_cos DOUBLE PRECISION,
ADD COLUMN IF NOT EXISTS dow_sin DOUBLE PRECISION,
ADD COLUMN IF NOT EXISTS dow_cos DOUBLE PRECISION;
UPDATE vk_export.users_posts_analysis
SET
  time_sin = sin(2 * pi() * post_time_sec / 86400),
  time_cos = cos(2 * pi() * post_time_sec / 86400),
  hour_sin = sin(2 * pi() * post_hour / 24.0),
  hour_cos = cos(2 * pi() * post_hour / 24.0),
  dow_sin  = sin(2 * pi() * post_dow / 7.0),
  dow_cos  = cos(2 * pi() * post_dow / 7.0);
SELECT * FROM vk_export.users_posts_analysis LIMIT 100000;



-- -- Посчитаем корреляции между likes_count и целевыми признаками
-- SELECT
--     corr(likes_count, post_dow) AS dow_corr,
--     corr(likes_count, post_time_sec) AS time_corr,
--     corr(likes_count, post_interval_sec) AS interval_corr
-- FROM vk_export.users_posts_analysis;

-- Метрики дням недели #GROUP
SELECT
    post_dow,
    ROUND(AVG(likes_count), 2) AS avg_likes_count,
    PERCENTILE_CONT(0.5) WITHIN GROUP(ORDER BY likes_count) AS median_likes_count,
    COUNT(*) AS posts_count
FROM vk_export.users_posts_analysis
GROUP BY post_dow
ORDER BY post_dow;

-- Метрики по часам #GROUP
SELECT
    post_hour,
    ROUND(AVG(likes_count), 2) AS avg_likes_count,
    PERCENTILE_CONT(0.5) WITHIN GROUP(ORDER BY likes_count) AS median_likes_count,
    COUNT(*) AS posts_count
FROM vk_export.users_posts_analysis
GROUP BY post_hour
ORDER BY post_hour;

-- -- Min-Max нормализация интервала между постами [0, 1]
-- ALTER TABLE vk_export.users_posts_analysis
-- ADD COLUMN scaled_post_interval DOUBLE PRECISION;
-- WITH GlobalIntervalStats AS (
--     SELECT
--         MIN(EXTRACT(EPOCH FROM post_interval)) FILTER (WHERE post_interval IS NOT NULL) AS min_interval,
--         MAX(EXTRACT(EPOCH FROM post_interval)) FILTER (WHERE post_interval IS NOT NULL) AS max_interval
--     FROM vk_export.users_posts_analysis
-- )
-- UPDATE vk_export.users_posts_analysis AS t
-- SET scaled_post_interval =
--     CASE
--         WHEN t.post_interval IS NULL THEN NULL
--         ELSE (EXTRACT(EPOCH FROM t.post_interval) - gis.min_interval) / (gis.max_interval - gis.min_interval)
--     END
-- FROM GlobalIntervalStats AS gis;
-- SELECT * FROM vk_export.users_posts_analysis
-- ORDER BY scaled_post_interval
-- LIMIT 100000;

-- Разделение на 11 групп по интералу
ALTER TABLE vk_export.users_posts_analysis
ADD COLUMN IF NOT EXISTS post_interval_bins INT;
UPDATE vk_export.users_posts_analysis AS t
SET post_interval_bins = FLOOR(t2.std_post_interval * 10)
FROM vk_export.users_posts_analysis AS t2
WHERE t.post_id = t2.post_id;
SELECT * FROM vk_export.users_posts_analysis
ORDER BY post_interval_bins
LIMIT 100000;

-- Группировка по бинам интервала #GROUP
SELECT
    post_interval_bins,
    ROUND(AVG(likes_count), 2) AS avg_likes_count,
    PERCENTILE_CONT(0.5) WITHIN GROUP(ORDER BY likes_count) AS median_likes_count,
    COUNT(*) AS posts_count
FROM vk_export.users_posts_analysis
GROUP BY post_interval_bins
ORDER BY posts_count;


WITH corrs AS (
    SELECT
        corr(std_likes_count, post_dow) AS dow_corr,
        corr(std_likes_count, post_hour) AS hour_corr,
        corr(std_likes_count, post_time_sec) AS time_corr,
        -- цикличные
        corr(std_likes_count, time_sin) AS time_sin_corr,
        corr(std_likes_count, time_cos) AS time_cos_corr,
        corr(std_likes_count, hour_sin) AS hour_sin_corr,
        corr(std_likes_count, hour_cos) AS hour_cos_corr,
        corr(std_likes_count, dow_sin) AS dow_sin_corr,
        corr(std_likes_count, dow_cos) AS dow_cos_corr,
        -- нормированные
        corr(std_likes_count, std_post_interval) AS interval_corr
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



DROP TABLE IF EXISTS vk_export.report;
CREATE TABLE vk_export.report AS
WITH corrs AS (
    SELECT
        corr(std_likes_count, post_dow) AS dow_corr,
        corr(std_likes_count, post_hour) AS hour_corr,
        corr(std_likes_count, post_time_sec) AS time_corr,
        -- цикличные
        corr(std_likes_count, time_sin) AS time_sin_corr,
        corr(std_likes_count, time_cos) AS time_cos_corr,
        corr(std_likes_count, hour_sin) AS hour_sin_corr,
        corr(std_likes_count, hour_cos) AS hour_cos_corr,
        corr(std_likes_count, dow_sin) AS dow_sin_corr,
        corr(std_likes_count, dow_cos) AS dow_cos_corr,
        -- нормированные
        corr(std_likes_count, std_post_interval) AS interval_corr
    FROM vk_export.users_posts_analysis
)
SELECT l.*
FROM corrs
  CROSS JOIN lateral (
     VALUES ('max_abs_dow_corr', GREATEST(ABS(dow_corr), ABS(dow_sin_corr), ABS(dow_cos_corr))),
             ('max_abs_time_corr', GREATEST(ABS(time_corr), ABS(time_sin_corr), ABS(time_cos_corr))),
             ('max_abs_interval_corr', GREATEST(ABS(interval_corr)))
  ) AS l(stat, max_abs_val)
ORDER BY max_abs_val DESC;
SELECT * FROM vk_export.report;

-- WITH corrs AS (
--   SELECT
--     corr(std_likes_count, hour_sin) AS c_hour_sin,
--     corr(std_likes_count, hour_cos) AS c_hour_cos,
--     corr(std_likes_count, dow_sin)  AS c_dow_sin,
--     corr(std_likes_count, dow_cos)  AS c_dow_cos,
--     corr(std_likes_count, std_post_interval) AS c_interval
--   FROM vk_export.users_posts_analysis
-- )
-- SELECT
--   SQRT(c_hour_sin^2 + c_hour_cos^2) AS hour_effect,
--   SQRT(c_dow_sin^2 + c_dow_cos^2)   AS dow_effect,
--   c_interval AS interval_effect
-- FROM corrs;
--


-- --- Коэффициент Спирмена ---
--
--
-- WITH
-- cte1 AS ( SELECT std_likes_count,
--                  time_cos as y,
--                  CAST(RANK() OVER(ORDER BY std_likes_count) AS DOUBLE PRECISION) as ranked_x,
--                  CAST(RANK() OVER(ORDER BY time_cos) AS DOUBLE PRECISION) as ranked_y
--           FROM vk_export.users_posts_analysis ),
-- cte2 AS ( SELECT std_likes_count,
--                  y,
--                  ranked_x,
--                  ranked_y,
--                  ranked_x - ranked_y AS di,
--                  (ranked_x - ranked_y) * (ranked_x - ranked_y) as di2
--           FROM cte1 )
-- SELECT 1 - 6 * SUM(di2) / COUNT(*) / (COUNT(*) * COUNT(*) - 1) AS srcc
-- FROM cte2;
--
--
-- SELECT std_likes_count, time_cos, post_time FROM vk_export.users_posts_analysis;
--
--
-- WITH
-- cte1 AS ( SELECT std_likes_count,
--                  std_post_interval as y,
--                  CAST(RANK() OVER(ORDER BY std_likes_count) AS DOUBLE PRECISION) as ranked_x,
--                  CAST(RANK() OVER(ORDER BY std_post_interval) AS DOUBLE PRECISION) as ranked_y
--           FROM vk_export.users_posts_analysis ),
-- cte2 AS ( SELECT std_likes_count,
--                  y,
--                  ranked_x,
--                  ranked_y,
--                  ranked_x - ranked_y AS di,
--                  (ranked_x - ranked_y) * (ranked_x - ranked_y) as di2
--           FROM cte1 )
-- SELECT 1 - 6 * SUM(di2) / COUNT(*) / (COUNT(*) * COUNT(*) - 1) AS srcc
-- FROM cte2;