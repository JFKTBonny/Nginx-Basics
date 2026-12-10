# 03: Gotchas (the stuff that actually bites)

## 1. The `proxy_pass` trailing slash

Whether `proxy_pass` has a **URI part** (anything after host:port, even just `/`) changes the path sent upstream.

| location | proxy_pass | Request | Backend receives |
|---|---|---|---|
| `/api/` | `http://app:3000` | `/api/users` | `/api/users` (unchanged) |
| `/api/` | `http://app:3000/` | `/api/users` | `/users` (prefix replaced) |
| `/api/` | `http://app:3000/v2/` | `/api/users` | `/v2/users` |
| `/api`  | `http://app:3000/` | `/api/users` | `//users` (double slash!) |
| `/api`  | `http://app:3000/` | `/apiary` | `/ary` (oops) |

**Rule of thumb:** use a trailing slash on both or on neither. Test with the lab's `/whoami` endpoint:
`curl localhost:8080/marvel/whoami` shows `originalUrl` as the backend saw it.

With **regex locations** or **variables** in `proxy_pass`, nginx can't replace the prefix. Build the URI yourself:
```nginx
location ~ ^/api/(.*)$ { proxy_pass http://app:3000/$1$is_args$args; }
```

## 2. `add_header` / `proxy_set_header` inheritance

```nginx
server {
    add_header X-Frame-Options DENY;
    location /api/ {
        add_header X-Cache $upstream_cache_status;   # X-Frame-Options is now GONE here
    }
}
```
These directives are inherited **only if the current block defines none**. Fix: put shared headers in a snippet and `include` it in every block that adds its own. That's why this repo has `nginx/snippets/`.

Also: `add_header` only applies to 200, 201, 204, 206, 301, 302, 303, 304, 307 and 308 responses **unless** you add `always`.

## 3. Duplicate directives after `include`

```nginx
location /slow/ {
    include snippets/proxy-params.conf;   # sets proxy_read_timeout 60s
    proxy_read_timeout 300s;              # [emerg] directive is duplicate
}
```
Keep snippets free of the values you expect to override, and set those at server level.

## 4. `root` vs `alias`

```nginx
location /static/ { root  /var/www; }        # /static/a.css -> /var/www/static/a.css
location /static/ { alias /var/www/assets/; } # /static/a.css -> /var/www/assets/a.css
```
`alias` with mismatched trailing slashes is a classic **path traversal** hole:
`location /img { alias /data/img/; }` lets `/img../secret` read `/data/secret`. Always use `location /img/` with `alias /data/img/`.

## 5. "If is evil" (inside location)

`if` in a location creates a hidden nested location; anything other than `return` or `rewrite ... last` inside it can behave unexpectedly. Prefer:
- `map` to compute values,
- `try_files` for file existence,
- separate `server` blocks for host-based logic.

## 6. DNS is resolved once

`proxy_pass http://backend:3000;` resolves `backend` **at startup/reload**. If the container gets a new IP, nginx keeps calling the old one (→ 502). Also, nginx **won't start** if the name doesn't resolve yet.
Fixes: `depends_on` + healthcheck (this repo), `resolver 127.0.0.11` with a variable in `proxy_pass`, or `server backend resolve;` in an upstream with a `zone` (nginx ≥ 1.27.3). See `examples/03-load-balancing.conf`.

## 7. `localhost` inside a container

In Docker, `proxy_pass http://localhost:3000` points at the **nginx container itself**. Use the compose service name (`http://marvel:8192`), or `host.docker.internal` to reach the host.

## 8. The `Host` header

By default nginx sends `Host: <upstream name>` (e.g. `marvel_api`). Many frameworks rely on Host for redirects, absolute URLs and virtual hosting → always `proxy_set_header Host $host;`.

## 9. HTTPS behind the proxy

The app sees plain HTTP. Without `X-Forwarded-Proto $scheme` (and the app trusting it, e.g. Express `app.set('trust proxy', true)`), you get redirect loops, `http://` links and insecure cookies.

## 10. `$uri` vs `$request_uri`

`$request_uri` is the raw original (with query string). `$uri` is decoded/normalized and changes after rewrites. For redirects use `$request_uri`. Never put `$uri` in a `return` without thinking about decoded characters (`%0d%0a` → header injection).

## 11. Order of `server_name` regex and `location` regex matters

The first match **in file order** wins. Put specific regexes before generic ones.

## 12. Big headers / cookies → 400 or 502

- `400 Request Header Or Cookie Too Large` → `large_client_header_buffers 4 16k;`
- `upstream sent too big header` (502) → `proxy_buffer_size 16k; proxy_buffers 8 16k;`

## 13. Logs fill up the disk

On bare-metal installs, logrotate handles `/var/log/nginx`. If you add custom log paths, add them to `/etc/logrotate.d/nginx`. Skip health-check noise with `access_log ... if=$loggable;` (see `nginx/nginx.conf`).
