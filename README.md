# Nginx Basics: a hands-on reference

A working **nginx reverse-proxy lab** (Docker Compose + two Node.js APIs) plus a library of **annotated, tested configs** and **docs** you can come back to whenever you need to do something with nginx.

```
                    ┌────────────────────── docker network ──────────────────────┐
 client ── :8080 ──►│ nginx ──► /marvel/*  ──► marvel:8192  (scalable: --scale)  │
                    │       └─► /dc/*      ──► dc:8191                           │
                    │       └─► /, /health, /nginx_status  (served by nginx)     │
                    └────────────────────────────────────────────────────────────┘
```

## Quick start

```bash
docker compose up -d --build
curl localhost:8080/health
curl -X POST localhost:8080/marvel/get-hero -H 'Content-Type: application/json' -d '{"superhero":"spider"}'
curl -X POST localhost:8080/dc/get-hero     -H 'Content-Type: application/json' -d '{"superhero":"bat"}'
curl localhost:8080/marvel/whoami      # shows exactly what the backend received from nginx
```

Edit anything under `nginx/`, then apply it without restarting:

```bash
docker compose exec nginx nginx -t && docker compose exec nginx nginx -s reload
```

See load balancing:

```bash
docker compose up -d --scale marvel=3 && docker compose exec nginx nginx -s reload
for i in 1 2 3 4 5 6; do curl -sI localhost:8080/marvel/ | grep -i x-upstream; done
```

Stop: `docker compose down`

## What's in here

```
.
├── docker-compose.yml          # the lab: nginx + 2 APIs, healthchecks, live-mounted config
├── nginx/
│   ├── nginx.conf              # main config, every section explained (logs, gzip, perf)
│   ├── conf.d/default.conf     # the lab's server: routing, LB, rate limit, errors, metrics
│   ├── snippets/               # reusable includes (proxy headers, security headers)
│   ├── html/                   # static landing page
│   └── Dockerfile              # bakes config into an image (production style)
├── examples/                   # standalone, copy-paste-ready configs (all pass nginx -t)
│   ├── 01-static-site.conf         root/alias, try_files, asset caching, error pages
│   ├── 02-reverse-proxy.conf       proxy_pass URI rules, uploads, SSE, redirects
│   ├── 03-load-balancing.conf      round robin, weights, least_conn, ip_hash, hash, failover
│   ├── 04-https-tls.conf           HTTPS, HTTP→HTTPS, modern TLS, HSTS, HTTP/2, ACME
│   ├── 05-redirects-rewrites.conf  return vs rewrite, redirect maps, maintenance mode
│   ├── 06-caching.conf             proxy_cache, bypass, stale-while-revalidate, micro-caching
│   ├── 07-rate-limiting.conf       limit_req, burst/nodelay, allowlists, limit_conn, bandwidth
│   ├── 08-security-hardening.conf  headers, method limits, blocking scanners, catch-all server
│   ├── 09-websockets.conf          Upgrade headers, long-lived connections
│   ├── 10-access-control.conf      IP allow/deny, basic auth, satisfy any, auth_request (SSO)
│   ├── 11-spa-and-api.conf         React/Vue SPA + API on one domain
│   ├── 12-cors.conf                CORS allowlist + preflight
│   ├── 13-multi-site-subdomains.conf  virtual hosts, wildcards, regex server_name
│   └── 14-tcp-udp-stream.conf.example TCP/UDP proxying (databases, DNS)
├── docs/
│   ├── 01-core-concepts.md     architecture, contexts, request flow, location matching, variables
│   ├── 02-cheatsheet.md        commands, snippets, curl testing, Let's Encrypt, status codes
│   ├── 03-gotchas.md           the mistakes everyone makes (trailing slash, inheritance, DNS...)
│   ├── 04-troubleshooting.md   symptom → cause → fix for 502/504/403/404/413/loops
│   └── 05-exercises.md         graded hands-on exercises using the lab + quiz
├── scripts/test-configs.sh     validate the lab + every example with nginx -t (Docker only)
├── app1/                       DC heroes API (Express, port 8191)
└── app2/                       Marvel heroes API (Express, port 8192)
```

## Suggested learning path

1. Read [docs/01-core-concepts.md](docs/01-core-concepts.md) with `nginx/nginx.conf` and `nginx/conf.d/default.conf` open beside it.
2. Run the lab and do Levels 1–2 of [docs/05-exercises.md](docs/05-exercises.md).
3. Read [docs/03-gotchas.md](docs/03-gotchas.md). It will save you hours.
4. Go through `examples/` in order; do Levels 3–4 of the exercises.
5. Keep [docs/02-cheatsheet.md](docs/02-cheatsheet.md) and [docs/04-troubleshooting.md](docs/04-troubleshooting.md) for daily use.

## Lab endpoints

| URL | Served by | Notes |
|---|---|---|
| `GET /` | nginx | static `nginx/html/index.html` |
| `GET /health` | nginx | `{"status":"ok"}`, not logged |
| `GET /nginx_status` | nginx | `stub_status` metrics, private networks only |
| `/marvel/*` | marvel API | prefix stripped: `/marvel/get-hero` → `/get-hero` |
| `/dc/*` | dc API | same |
| `POST /{marvel,dc}/get-hero` | API | body `{"superhero":"..."}` |
| `GET /{marvel,dc}/whoami` | API | echoes method, path, client IP and headers received |
| `GET /{marvel,dc}/health` | API | used by Docker healthchecks |

Response headers to watch: `X-Upstream` (backend IP:port chosen by nginx), `X-Served-By` (container hostname).

## Validate configs

```bash
./scripts/test-configs.sh                  # everything
./scripts/test-configs.sh examples/04-*.conf
```

## What is a reverse proxy?

> A reverse proxy server is a type of proxy server that typically sits behind the firewall in a private network and directs client requests to the appropriate backend server. (NGINX docs)

Typical uses: **load balancing**, **web acceleration** (compression, caching, TLS offload), and **security** (hide backends, filter/limit traffic, one entry point for many services).

## Further reading

- Official docs, directive index: <https://nginx.org/en/docs/dirindex.html>
- Variables index: <https://nginx.org/en/docs/varindex.html>
- Admin guide: <https://docs.nginx.com/nginx/admin-guide/>
- Mozilla SSL config generator: <https://ssl-config.mozilla.org/>
