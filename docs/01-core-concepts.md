# 01: Core Concepts

## What nginx is good at

| Role | What it does | Example in this repo |
|---|---|---|
| Web server | Serves static files very fast | `examples/01-static-site.conf` |
| Reverse proxy | Sits in front of apps and forwards requests | `nginx/conf.d/default.conf` |
| Load balancer | Spreads traffic over many backends | `examples/03-load-balancing.conf` |
| TLS terminator | Handles HTTPS so apps can speak plain HTTP | `examples/04-https-tls.conf` |
| Cache | Stores backend responses | `examples/06-caching.conf` |
| Gatekeeper | Rate limits, auth, IP rules, security headers | `examples/07`, `08`, `10` |

**Forward proxy** = acts for *clients* (hides the client). **Reverse proxy** = acts for *servers* (hides the servers). nginx is almost always used as a reverse proxy.

## Architecture in one picture

```
            ┌──────────── master process (root) ────────────┐
            │ reads config, binds ports, manages workers     │
            └───────┬──────────────┬──────────────┬──────────┘
                 worker         worker         worker      (worker_processes auto = 1 per CPU)
              event loop     event loop     event loop     (each handles thousands of connections)
```

- Workers are **event-driven and non-blocking**: one worker serves many connections at once. That's why nginx uses little memory under load.
- Max clients ≈ `worker_processes × worker_connections` (a proxied request uses 2 connections: client + upstream).
- `nginx -s reload` = master re-reads the config, starts **new** workers, and lets old ones finish their requests. **Zero downtime.** If the new config is invalid, the old one keeps running.

## Config structure (contexts)

```nginx
user nginx;                         # main context
worker_processes auto;

events { worker_connections 1024; }

http {                              # all HTTP config
    include mime.types;

    upstream api { server 10.0.0.1:3000; }   # backend group

    server {                        # virtual host = listen + server_name
        listen 80;
        server_name example.com;

        location / { ... }          # rules per URI
        location /api/ { proxy_pass http://api/; }
    }
}

stream { ... }                      # optional: raw TCP/UDP proxying
```

- A **directive** ends with `;`. A **block** uses `{ }`.
- **Inheritance**: inner blocks inherit from outer ones. **But** array-like directives (`add_header`, `proxy_set_header`, `error_page`...) are inherited **only if the inner block defines none of its own.** See [03-gotchas.md](03-gotchas.md).
- `include` pastes another file in place (globs allowed: `include conf.d/*.conf;`).

## How a request flows

1. **Pick the server block**: match the IP:port against `listen`, then the `Host` header against `server_name`
   (exact → `*.wildcard` prefix → `wildcard.*` suffix → regex in file order → `default_server`).
2. **Pick the location**: see the matching rules below.
3. **Run the phases**: rewrite → access (allow/deny, auth, limit_req) → content (serve a file, `proxy_pass`, `return`) → log.

## Location matching (memorize this)

| Modifier | Type | Example | Notes |
|---|---|---|---|
| `=` | exact | `location = /health` | Checked first. On a match, search stops. |
| `^~` | prefix, stops regex | `location ^~ /static/` | If it's the longest prefix, regexes are skipped |
| `~` | regex, case-sensitive | `location ~ \.php$` | Checked in **file order**, first match wins |
| `~*` | regex, case-insensitive | `location ~* \.(jpg\|png)$` | Same |
| (none) | prefix | `location /api/` | Longest prefix is remembered, used if no regex matches |
| `@name` | named | `location @fallback` | Only for internal redirects (`try_files`, `error_page`) |

**Algorithm:**
1. Exact `=` match? → use it, done.
2. Find the **longest matching prefix**. If it has `^~` → use it, done.
3. Try **regex** locations **in order**; the first match wins.
4. No regex matched → use the longest prefix from step 2.

```
location = /         { }   # only "/"
location /           { }   # everything (shortest prefix, the fallback)
location /images/    { }   # /images/...
location ^~ /images/icons/ { }   # beats the regex below for icons
location ~* \.(png|jpg)$  { }    # any png/jpg NOT under /images/icons/
```

## Variables you will use constantly

| Variable | Value for `https://shop.com:443/a/b?x=1` |
|---|---|
| `$host` | `shop.com` (Host header without port, lowercased) |
| `$http_host` | `shop.com:443` (Host header as sent) |
| `$request_uri` | `/a/b?x=1` (original, with args, **not** normalized) |
| `$uri` | `/a/b` (normalized, changes after rewrites) |
| `$args` / `$arg_x` | `x=1` / `1` |
| `$scheme` | `https` |
| `$remote_addr` | client IP (or the previous proxy's IP) |
| `$http_<name>` | any request header, e.g. `$http_user_agent`, `$http_x_api_key` |
| `$cookie_<name>` | a cookie value |
| `$upstream_addr` | backend that answered |
| `$upstream_status`, `$upstream_response_time` | backend status / timing |
| `$request_time` | total time spent on the request |
| `$request_id` | unique 32-hex id per request (great for tracing) |

`map` and `geo` create variables from other variables. They are evaluated lazily and are the clean alternative to `if`:

```nginx
map $http_user_agent $is_bot {
    default 0;
    ~*(googlebot|bingbot) 1;
}
```
