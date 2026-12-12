-- ============================================================================
-- Netflix Movies and TV Shows Data Analysis using SQL
-- File: sql/02_load_data.sql
-- Purpose: Import data/netflix_titles.csv via \copy and verify row/NULL counts.
-- Run from the project root directory (d:\netflix-sql-analysis).
-- ============================================================================

TRUNCATE TABLE netflix;

\copy netflix (show_id, type, title, director, casts, country, date_added, release_year, rating, duration, listed_in, description) FROM 'data/netflix_titles.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');

-- Verification 1: Total imported row count
SELECT COUNT(*) AS total_rows_loaded
FROM netflix;

-- Verification 2: Check NULL counts across all columns
SELECT
    COUNT(*) FILTER (WHERE show_id IS NULL)      AS null_show_id,
    COUNT(*) FILTER (WHERE type IS NULL)         AS null_type,
    COUNT(*) FILTER (WHERE title IS NULL)        AS null_title,
    COUNT(*) FILTER (WHERE director IS NULL)     AS null_director,
    COUNT(*) FILTER (WHERE casts IS NULL)        AS null_casts,
    COUNT(*) FILTER (WHERE country IS NULL)      AS null_country,
    COUNT(*) FILTER (WHERE date_added IS NULL)   AS null_date_added,
    COUNT(*) FILTER (WHERE release_year IS NULL) AS null_release_year,
    COUNT(*) FILTER (WHERE rating IS NULL)       AS null_rating,
    COUNT(*) FILTER (WHERE duration IS NULL)     AS null_duration,
    COUNT(*) FILTER (WHERE listed_in IS NULL)    AS null_listed_in,
    COUNT(*) FILTER (WHERE description IS NULL)  AS null_description
FROM netflix;
