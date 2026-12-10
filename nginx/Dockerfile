# Bakes the config into the image (what you would ship to production).
# docker-compose.yml ALSO bind-mounts these folders so local edits apply after
# `docker compose exec nginx nginx -s reload`, with no rebuild needed.
FROM nginx:1.27-alpine

COPY nginx.conf          /etc/nginx/nginx.conf
COPY snippets/           /etc/nginx/snippets/
COPY conf.d/             /etc/nginx/conf.d/
COPY html/               /usr/share/nginx/html/

EXPOSE 8080

HEALTHCHECK --interval=10s --timeout=3s --retries=3 \
  CMD wget -qO- http://127.0.0.1:8080/health || exit 1
