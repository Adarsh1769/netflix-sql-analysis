-- ============================================================================
-- Netflix Movies and TV Shows Data Analysis using SQL
-- File: sql/01_schema.sql
-- Purpose: Drop and recreate the `netflix` table with appropriate PostgreSQL types.
-- ============================================================================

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
