-- ============================================================================
-- Netflix Movies and TV Shows Data Analysis using SQL
-- File: sql/03_analysis_queries.sql
-- Purpose: Production-quality PostgreSQL queries for all 15 business problems.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. Count the number of Movies vs TV Shows (including percentage breakdown).
-- ----------------------------------------------------------------------------
SELECT
    type,
    COUNT(*) AS total_content,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS percentage_share
FROM netflix
GROUP BY type
ORDER BY total_content DESC;


-- ----------------------------------------------------------------------------
-- 2. Find the most common rating for Movies and TV Shows (CTE + RANK()).
-- ----------------------------------------------------------------------------
WITH rating_counts AS (
    SELECT
        type,
        rating,
        COUNT(*) AS rating_count,
        RANK() OVER (PARTITION BY type ORDER BY COUNT(*) DESC) AS rnk
    FROM netflix
    WHERE rating IS NOT NULL
    GROUP BY type, rating
)
SELECT
    type,
    rating AS most_common_rating,
    rating_count
FROM rating_counts
WHERE rnk = 1
ORDER BY type;


-- ----------------------------------------------------------------------------
-- 3. List all Movies released in 2020.
-- ----------------------------------------------------------------------------
SELECT
    show_id,
    title,
    director,
    country,
    release_year,
    rating,
    duration
FROM netflix
WHERE type = 'Movie'
  AND release_year = 2020
ORDER BY title;


-- ----------------------------------------------------------------------------
-- 4. Find the top 5 countries with the most content on Netflix.
-- ----------------------------------------------------------------------------
SELECT
    country_name,
    COUNT(*) AS total_content
FROM (
    SELECT TRIM(UNNEST(STRING_TO_ARRAY(country, ','))) AS country_name
    FROM netflix
    WHERE country IS NOT NULL
) AS unnested_countries
WHERE country_name <> ''
GROUP BY country_name
ORDER BY total_content DESC
LIMIT 5;


-- ----------------------------------------------------------------------------
-- 5. Identify the longest Movie.
-- ----------------------------------------------------------------------------
SELECT
    show_id,
    title,
    release_year,
    rating,
    duration,
    SPLIT_PART(duration, ' ', 1)::INT AS duration_minutes
FROM netflix
WHERE type = 'Movie'
  AND duration IS NOT NULL
ORDER BY duration_minutes DESC
LIMIT 1;


-- ----------------------------------------------------------------------------
-- 6. Find content added in the last 5 years.
-- Note: Anchored to the dataset's latest date_added (2021-09-25) rather than
-- CURRENT_DATE so the query remains reproducible across any execution year.
-- ----------------------------------------------------------------------------
WITH parsed_dates AS (
    SELECT
        show_id,
        type,
        title,
        director,
        country,
        TO_DATE(TRIM(date_added), 'Month DD, YYYY') AS added_date,
        release_year,
        rating
    FROM netflix
    WHERE date_added IS NOT NULL
      AND TRIM(date_added) <> ''
),
max_snapshot AS (
    SELECT MAX(added_date) AS latest_date
    FROM parsed_dates
)
SELECT
    p.show_id,
    p.type,
    p.title,
    p.added_date,
    p.release_year,
    p.rating
FROM parsed_dates p
CROSS JOIN max_snapshot m
WHERE p.added_date >= m.latest_date - INTERVAL '5 years'
ORDER BY p.added_date DESC, p.title;


-- ----------------------------------------------------------------------------
-- 7. Find all Movies/TV Shows by director 'Rajiv Chilaka'.
-- ----------------------------------------------------------------------------
SELECT
    show_id,
    type,
    title,
    director,
    release_year,
    rating,
    duration
FROM netflix
WHERE director IS NOT NULL
  AND EXISTS (
      SELECT 1
      FROM UNNEST(STRING_TO_ARRAY(director, ',')) AS d(name)
      WHERE TRIM(d.name) = 'Rajiv Chilaka'
  )
ORDER BY release_year DESC, title;


-- ----------------------------------------------------------------------------
-- 8. List all TV Shows with more than 5 seasons.
-- ----------------------------------------------------------------------------
SELECT
    show_id,
    title,
    release_year,
    rating,
    duration,
    SPLIT_PART(duration, ' ', 1)::INT AS seasons
FROM netflix
WHERE type = 'TV Show'
  AND duration IS NOT NULL
  AND SPLIT_PART(duration, ' ', 1)::INT > 5
ORDER BY seasons DESC, title;


-- ----------------------------------------------------------------------------
-- 9. Count the number of content items in each genre.
-- ----------------------------------------------------------------------------
SELECT
    genre,
    COUNT(*) AS total_content
FROM (
    SELECT TRIM(UNNEST(STRING_TO_ARRAY(listed_in, ','))) AS genre
    FROM netflix
    WHERE listed_in IS NOT NULL
) AS unnested_genres
WHERE genre <> ''
GROUP BY genre
ORDER BY total_content DESC;


-- ----------------------------------------------------------------------------
-- 10. Find each year and the percentage of content released in India on Netflix;
--     return the top 5 years with the highest share (including co-productions).
-- ----------------------------------------------------------------------------
WITH yearly_stats AS (
    SELECT
        release_year,
        COUNT(*) AS total_releases,
        COUNT(*) FILTER (WHERE country ILIKE '%India%') AS india_releases
    FROM netflix
    GROUP BY release_year
)
SELECT
    release_year,
    india_releases,
    total_releases,
    ROUND(india_releases * 100.0 / total_releases, 2) AS india_share_pct
FROM yearly_stats
WHERE india_releases > 0
ORDER BY india_share_pct DESC, india_releases DESC
LIMIT 5;


-- ----------------------------------------------------------------------------
-- 11. List all Movies that are Documentaries.
-- ----------------------------------------------------------------------------
SELECT
    show_id,
    title,
    director,
    country,
    release_year,
    duration,
    listed_in
FROM netflix
WHERE type = 'Movie'
  AND listed_in ILIKE '%Documentaries%'
ORDER BY release_year DESC, title;


-- ----------------------------------------------------------------------------
-- 12. Find all content without a director.
-- ----------------------------------------------------------------------------
SELECT
    show_id,
    type,
    title,
    country,
    release_year,
    rating
FROM netflix
WHERE director IS NULL
ORDER BY release_year DESC, title;


-- ----------------------------------------------------------------------------
-- 13. Count how many Movies actor 'Salman Khan' appeared in over the last 10 years.
-- Note: Anchored to the dataset's latest release_year (2021), covering 2011-2021.
-- ----------------------------------------------------------------------------
WITH max_year AS (
    SELECT MAX(release_year) AS latest_year
    FROM netflix
)
SELECT
    COUNT(*) AS salman_khan_movies_last_10_years
FROM netflix n
CROSS JOIN max_year m
WHERE n.type = 'Movie'
  AND n.release_year >= m.latest_year - 10
  AND n.casts IS NOT NULL
  AND EXISTS (
      SELECT 1
      FROM UNNEST(STRING_TO_ARRAY(n.casts, ',')) AS c(actor)
      WHERE TRIM(c.actor) = 'Salman Khan'
  );


-- ----------------------------------------------------------------------------
-- 14. Find the top 10 actors who have appeared in the highest number of
--     Movies produced in India.
-- ----------------------------------------------------------------------------
SELECT
    actor_name,
    COUNT(*) AS total_movies
FROM (
    SELECT TRIM(UNNEST(STRING_TO_ARRAY(casts, ','))) AS actor_name
    FROM netflix
    WHERE type = 'Movie'
      AND country ILIKE '%India%'
      AND casts IS NOT NULL
) AS indian_movie_actors
WHERE actor_name <> ''
GROUP BY actor_name
ORDER BY total_movies DESC, actor_name
LIMIT 10;


-- ----------------------------------------------------------------------------
-- 15. Categorize content as 'Bad' if description contains 'kill' or 'violence'
--     (case-insensitive) and 'Good' otherwise, then count items per category.
-- ----------------------------------------------------------------------------
WITH categorized_content AS (
    SELECT
        show_id,
        CASE
            WHEN description ILIKE '%kill%'
              OR description ILIKE '%violence%'
            THEN 'Bad'
            ELSE 'Good'
        END AS content_category
    FROM netflix
)
SELECT
    content_category,
    COUNT(*) AS total_content,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS percentage_share
FROM categorized_content
GROUP BY content_category
ORDER BY total_content DESC;
