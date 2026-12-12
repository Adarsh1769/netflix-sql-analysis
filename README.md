# Netflix Movies and TV Shows Data Analysis using SQL

![PostgreSQL](https://img.shields.io/badge/PostgreSQL-19-336791?logo=postgresql&logoColor=white)
![SQL](https://img.shields.io/badge/Language-SQL-blue)
![Status](https://img.shields.io/badge/Status-Verified-brightgreen)

## Overview

An end-to-end PostgreSQL data analysis project exploring Netflix's catalog of **8,807 Movies and TV Shows** (up through September 2021). Using string normalization (`STRING_TO_ARRAY` + `UNNEST`), safe date parsing (`TO_DATE`), conditional aggregation (`FILTER`), Common Table Expressions (CTEs), and window functions (`RANK()`, `SUM() OVER ()`), this project answers 15 business questions about content strategy, regional production, genre distribution, talent networks, and content themes.

### Objectives
- Design a clean relational schema for raw CSV ingestion and data-quality auditing.
- Handle real-world data edge cases such as comma-separated multi-value fields (`director`, `casts`, `country`, `listed_in`), leading whitespace in `date_added`, missing metadata (`NULL`s), and case-insensitive text matching.
- Extract actionable catalog insights using production-grade PostgreSQL queries.

### Dataset
- **Source:** [Netflix Movies and TV Shows — Kaggle](https://www.kaggle.com/datasets/shivamb/netflix-shows)
- **Local Path:** `data/netflix_titles.csv`
- **Volume:** 8,807 rows, 12 columns

---

## Project Structure

```text
netflix-sql-analysis/
├── data/
│   └── netflix_titles.csv        # Raw Kaggle dataset (8,807 records)
├── sql/
│   ├── 01_schema.sql             # Drops and creates the netflix table
│   ├── 02_load_data.sql          # Imports CSV via \copy and audits row/NULL counts
│   └── 03_analysis_queries.sql   # Solutions for all 15 business problems
└── README.md                     # Project documentation and verified insights
```

---

## Database Schema

Defined in [`sql/01_schema.sql`](sql/01_schema.sql):

```sql
DROP TABLE IF EXISTS netflix;

CREATE TABLE netflix (
    show_id      VARCHAR(10)  PRIMARY KEY,
    type         VARCHAR(10)  NOT NULL,
    title        VARCHAR(250) NOT NULL,
    director     VARCHAR(250),
    casts        TEXT,
    country      VARCHAR(250),
    date_added   VARCHAR(50),
    release_year INT          NOT NULL,
    rating       VARCHAR(15),
    duration     VARCHAR(20),
    listed_in    VARCHAR(150) NOT NULL,
    description  TEXT         NOT NULL
);
```

> **Note:** The source CSV column `cast` is mapped to `casts` in PostgreSQL to avoid colliding with the SQL reserved keyword `CAST`, and `date_added` is stored as `VARCHAR(50)` during ingestion so leading whitespace and `NULL`s can be safely normalized with `TO_DATE(TRIM(date_added), 'Month DD, YYYY')`.

---

## Step-by-Step Setup Instructions

1. **Ensure PostgreSQL is running** on `localhost`, port `5432` (default user: `postgres`).
2. **Clone or open the repository** and navigate to the project root:
   ```powershell
   cd d:\netflix-sql-analysis
   ```
3. **Create the database** (`netflix_db`):
   ```powershell
   psql -h localhost -p 5432 -U postgres -c "CREATE DATABASE netflix_db;"
   ```
   *(If `psql` is not in `PATH` on Windows, invoke `"C:\Program Files\PostgreSQL\19\bin\psql.exe"` directly.)*
4. **Create the table schema:**
   ```powershell
   psql -h localhost -p 5432 -U postgres -d netflix_db -v ON_ERROR_STOP=1 -f sql/01_schema.sql
   ```
5. **Load the CSV and run data-quality checks:**
   ```powershell
   psql -h localhost -p 5432 -U postgres -d netflix_db -v ON_ERROR_STOP=1 -f sql/02_load_data.sql
   ```
   Verified load output: `8,807` rows imported (`NULL` counts: `director` = 2,634, `casts` = 825, `country` = 831, `date_added` = 10, `rating` = 4, `duration` = 3; `0` NULLs in all remaining columns).
6. **Run all 15 analysis queries:**
   ```powershell
   psql -h localhost -p 5432 -U postgres -d netflix_db -v ON_ERROR_STOP=1 -f sql/03_analysis_queries.sql
   ```

---

## Business Problems & SQL Solutions

### 1. Count the number of Movies vs TV Shows (including percentage breakdown)
```sql
SELECT
    type,
    COUNT(*) AS total_content,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS percentage_share
FROM netflix
GROUP BY type
ORDER BY total_content DESC;
```

### 2. Find the most common rating for Movies and TV Shows (CTE + `RANK()`)
```sql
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
```

### 3. List all Movies released in 2020
```sql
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
```

### 4. Find the top 5 countries with the most content on Netflix
```sql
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
```

### 5. Identify the longest Movie
```sql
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
```

### 6. Find content added in the last 5 years
*(Anchored to the dataset's latest `date_added`, `2021-09-25`, so the 5-year window remains reproducible regardless of execution year.)*
```sql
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
```

### 7. Find all Movies/TV Shows by director 'Rajiv Chilaka'
```sql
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
```

### 8. List all TV Shows with more than 5 seasons
```sql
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
```

### 9. Count the number of content items in each genre
```sql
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
```

### 10. Find each year and the percentage of content released in India on Netflix (top 5 years by share)
```sql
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
```

### 11. List all Movies that are Documentaries
```sql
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
```

### 12. Find all content without a director
```sql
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
```

### 13. Count how many Movies actor 'Salman Khan' appeared in over the last 10 years
*(Anchored to the dataset's latest `release_year`, `2021`, covering `2011–2021`.)*
```sql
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
```

### 14. Find the top 10 actors who have appeared in the highest number of Movies produced in India
```sql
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
```

### 15. Categorize content as 'Bad' ('kill' or 'violence' in description) vs 'Good'
```sql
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
```

---

## Key Findings & Insights

All numbers below are directly verified from executing `sql/03_analysis_queries.sql` against `netflix_db` (`8,807` total rows):

1. **Movies Dominate the Catalog:** Movies account for **6,131 titles (69.62%)**, more than double the **2,676 TV Shows (30.38%)** on the platform.
2. **Mature-Rated Content Leads Both Formats:** `TV-MA` is the single most common rating for both Movies (**2,062 titles**) and TV Shows (**1,145 titles**).
3. **2020 Movie Volume:** **517 Movies** in the catalog were released in 2020.
4. **Top Content-Producing Countries:** After unnesting multi-country co-productions, the top 5 contributing countries are:
   - **United States:** 3,690 titles
   - **India:** 1,046 titles
   - **United Kingdom:** 806 titles
   - **Canada:** 445 titles
   - **France:** 393 titles
5. **Longest Movie:** Interactive special *Black Mirror: Bandersnatch* (2018, `TV-MA`) is the longest Movie entry at **312 minutes**.
6. **Rapid Recent Catalog Expansion:** **8,422 titles** (over 95% of the `8,797` records with valid `date_added` values) were added during the 5-year window from `2016-09-25` to `2021-09-25`.
7. **Director Spotlight — Rajiv Chilaka:** Indian animation director Rajiv Chilaka is credited on **22 Movies** (including solo and co-directed *Chhota Bheem* and *Mighty Raju* titles).
8. **Long-Running TV Series:** **99 TV Shows** exceed 5 seasons, topped by *Grey's Anatomy* (**17 Seasons**), *NCIS* (**15 Seasons**), *Supernatural* (**15 Seasons**), and *COMEDIANS of the world* (**13 Seasons**).
9. **Top Genres:** Across **42 distinct genres**, the leading categories are:
   - **International Movies:** 2,752 titles
   - **Dramas:** 2,427 titles
   - **Comedies:** 1,674 titles
   - **International TV Shows:** 1,351 titles
   - **Documentaries:** 869 titles *(also matching the **869 Documentary Movies** found in Query 11)*
10. **India's Annual Release Share:** Earlier catalog years with small total counts hold the highest percentage share of Indian releases: **1959** (`100.00%`, 1/1), **1966** (`100.00%`, 1/1), **1969** (`50.00%`, 1/2), **1964** (`50.00%`, 1/2), and **1972** (`40.00%`, 2/5; tied with 1971 at 2/5).
11. **Missing Director Metadata:** **2,634 titles** (~29.9% of the catalog) have `director IS NULL`, heavily concentrated in TV Shows and unscripted/documentary programming.
12. **Actor & Regional Cast Insights:**
    - **Salman Khan** appeared in **5 Movies** over the dataset's final 10-year release window (2011–2021).
    - Top 10 most frequent actors in Indian-produced Movies: **Anupam Kher (40)**, **Shah Rukh Khan (34)**, **Naseeruddin Shah (31)**, **Akshay Kumar (29)**, **Om Puri (29)**, **Amitabh Bachchan (28)**, **Paresh Rawal (28)**, **Boman Irani (27)**, **Kareena Kapoor (25)**, and **Ajay Devgn (21)**.
13. **Content Description Screening:** **342 titles (3.88%)** contain `'kill'` or `'violence'` in their description (`Bad`), while **8,465 titles (96.12%)** do not (`Good`).

### Conclusion
This analysis provides a structured, data-backed view of Netflix's catalog—highlighting its strong tilt toward feature films (`69.62%`), mature-rated content (`TV-MA`), international growth led by the United States and India, and rapid recent expansion (`8,422` titles added in the final 5-year window).

---

## Author - Adarsh Patil

This project is part of my data analytics portfolio, showcasing practical PostgreSQL skills—including CTEs, window functions, string normalization, date parsing, and data-quality auditing—essential for data analyst roles. If you have feedback or would like to collaborate, feel free to connect!

- **Name:** Adarsh Patil
- **GitHub:** [github.com/Adarsh1769](https://github.com/Adarsh1769)
- **Email:** [adarshspatil777@gmail.com](mailto:adarshspatil777@gmail.com)
- **LinkedIn:** [linkedin.com/in/your-profile](https://www.linkedin.com/in/your-profile)
