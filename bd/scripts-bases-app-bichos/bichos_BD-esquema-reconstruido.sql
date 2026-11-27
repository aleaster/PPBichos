-- Esquema compatible con app/integraciones/postgis.py.
-- Aplicar a una base PostgreSQL vacía con PostGIS disponible.
-- Tipos y restricciones inferidos del código. No incluye filas originales.
BEGIN;

CREATE EXTENSION IF NOT EXISTS postgis;

CREATE TABLE public.reportes_espaciales (
    id_reporte text PRIMARY KEY,
    uid_usuario text NOT NULL,
    id_bitacora text,
    altura double precision,
    clima text,
    geom geometry(Point, 4326) NOT NULL
);

COMMIT;
