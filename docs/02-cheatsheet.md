# 02: Cheatsheet

## CLI

```bash
nginx -t                    # test config (ALWAYS before reload)
nginx -T                    # test + print the full merged config (all includes)
nginx -s reload             # graceful reload, no downtime
nginx -s quit               # graceful stop (finish requests)
nginx -s stop               # fast stop
nginx -V                    # version + compiled modules/flags
nginx -c /path/nginx.conf   # use another main config

# systemd hosts
sudo nginx -t && sudo systemctl reload nginx
systemctl status nginx
journalctl -u nginx -f
```

### In Docker (this repo)

```bash
docker compose up -d --build                    # start the lab
docker compose exec nginx nginx -t              # test config inside the container
docker compose exec nginx nginx -s reload       # apply edits from ./nginx (mounted)
docker compose exec nginx nginx -T | less       # see the effective config
docker compose logs -f nginx                    # access + error logs
docker compose up -d --scale marvel=3           # more backends (then reload nginx)
./scripts/test-configs.sh                       # validate all configs in the repo
```

## File locations

| | Debian/Ubuntu package | Official Docker image |
|---|---|---|
| Main config | `/etc/nginx/nginx.conf` | same |
| Site configs | `/etc/nginx/sites-available/` + symlink in `sites-enabled/` | `/etc/nginx/conf.d/*.conf` |
| Default web root | `/var/www/html` | `/usr/share/nginx/html` |
| Logs | `/var/log/nginx/{access,error}.log` | symlinked to stdout/stderr |

Enable a site on Debian/Ubuntu: `ln -s /etc/nginx/sites-available/app /etc/nginx/sites-enabled/ && nginx -t && systemctl reload nginx`

## Copy-paste snippets

```nginx
# Reverse proxy
location / {
    proxy_pass http://127.0.0.1:3000;
    proxy_http_version 1.1;
    proxy_set_header Host              $host;
    proxy_set_header X-Real-IP         $remote_addr;
    proxy_set_header X-Forwarded-For   $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
}

# Redirect HTTP -> HTTPS
server { listen 80; server_name example.com; return 301 https://$host$request_uri; }

# SPA fallback
location / { try_files $uri $uri/ /index.html; }

# Quick text/JSON response
location = /ping { default_type text/plain; return 200 "pong\n"; }

# Custom header with the backend used
add_header X-Upstream $upstream_addr always;

# Bigger uploads (fixes 413)
client_max_body_size 50m;

# Block a path
location ^~ /private/ { deny all; }

# Real client IP behind a load balancer / Cloudflare (ngx_http_realip_module)
set_real_ip_from 10.0.0.0/8;
real_ip_header   X-Forwarded-For;
real_ip_recursive on;
```

## HTTPS with Let's Encrypt (on a real server)

```bash
sudo apt install certbot python3-certbot-nginx
sudo certbot --nginx -d example.com -d www.example.com   # gets the cert + edits nginx config
sudo certbot renew --dry-run                             # renewal is automatic (systemd timer)
```

Check your TLS config: <https://www.ssllabs.com/ssltest/>. Generate one: <https://ssl-config.mozilla.org/>.

## Testing requests with curl

```bash
curl -I http://localhost:8080/                    # headers only
curl -v http://localhost:8080/                    # full exchange
curl -H "Host: blog.example.com" http://localhost/ # test a vhost without DNS
curl --resolve example.com:443:127.0.0.1 https://example.com/  # test TLS + SNI locally
curl -k https://localhost/                        # ignore self-signed cert
curl -s -o /dev/null -w "%{http_code} %{time_total}s\n" http://localhost:8080/
curl -H "Accept-Encoding: gzip" -I http://localhost:8080/   # is gzip on?
for i in $(seq 30); do curl -s -o /dev/null -w "%{http_code} " localhost:8080/dc/; done  # rate limit
```

## HTTP status codes you'll see from nginx

| Code | Usually means |
|---|---|
| 301/302 | your `return`/`rewrite` (or a trailing-slash redirect on a directory) |
| 400 | bad request, header too big, or plain HTTP sent to an SSL port |
| 403 | `deny`, no `index` file and `autoindex off`, or file permissions |
| 404 | the file doesn't exist under `root`/`alias` (check the path!) |
| 405 | POST to a static file |
| 413 | body bigger than `client_max_body_size` |
| 429 | `limit_req`/`limit_conn` (when `*_status 429` is set) |
| 444 | nginx-only: close the connection without a response |
| 499 | nginx-only (logs): client closed the connection before the response |
| 502 | backend down/refused/crashed, or an invalid response |
| 503 | rate limited (default status) or no healthy upstreams |
| 504 | backend too slow (`proxy_read_timeout`) |
