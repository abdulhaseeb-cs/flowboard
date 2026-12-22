# FlowBoard database: PostgreSQL with the schema baked into the image.
# Scripts in /docker-entrypoint-initdb.d run once, on an empty data volume.
FROM postgres:16-alpine

LABEL org.opencontainers.image.title="flowboard-db" \
      org.opencontainers.image.description="PostgreSQL 16 with the FlowBoard schema"

COPY init/ /docker-entrypoint-initdb.d/

EXPOSE 5432

HEALTHCHECK --interval=10s --timeout=3s --start-period=10s --retries=10 \
  CMD pg_isready -U "$POSTGRES_USER" -d "$POSTGRES_DB" || exit 1
