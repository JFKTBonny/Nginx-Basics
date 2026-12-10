# 04: Troubleshooting Playbook

## The universal first steps

```bash
nginx -t                          # 1. is the config valid?
nginx -T | grep -n "server_name"  # 2. is the config you THINK is loaded actually loaded?
tail -f /var/log/nginx/error.log  # 3. the error log tells you almost everything
curl -v http://localhost/path     # 4. reproduce from the server itself
```
Docker: `docker compose logs -f nginx` and `docker compose exec nginx nginx -T`.

Temporarily raise verbosity: `error_log /var/log/nginx/error.log info;` (`debug` needs a `--with-debug` build; the official image ships an `nginx-debug` binary).

## Symptom → cause → fix

### 502 Bad Gateway
| Error log says | Cause | Fix |
|---|---|---|
| `connect() failed (111: Connection refused)` | backend not running / wrong port | check the app, `ss -ltnp`, the port in `proxy_pass` |
| `... while connecting to upstream, upstream: "http://127.0.0.1:..."` in Docker | `localhost` = nginx container | use the service name |
| `host not found in upstream "x"` (startup) | DNS name doesn't resolve | start order (`depends_on: service_healthy`), typo in the name, same docker network? |
| `upstream prematurely closed connection` | app crashed / killed the request | app logs |
| `upstream sent too big header` | huge cookies/headers from the app | `proxy_buffer_size 16k;` |
| `no live upstreams` | every server marked failed | backends unhealthy, `max_fails` |
| `(13: Permission denied) while connecting` (RHEL/CentOS) | SELinux | `setsebool -P httpd_can_network_connect 1` |

### 504 Gateway Timeout
The backend took longer than `proxy_read_timeout` (60s default). Raise it for that location, or fix the slow endpoint. Check `urt=` in the lab's access log format.

### 404 Not Found (static files)
Error log shows the **exact path** tried: `open() "/usr/share/nginx/html/foo" failed (2: No such file or directory)`. Compare it with your `root`/`alias` (see gotcha #4).

### 403 Forbidden
- `directory index of "/x/" is forbidden` → no `index.html` and `autoindex off`.
- `(13: Permission denied)` → the nginx user can't read the file **or traverse a parent dir**: `namei -l /path/to/file`.
- A `deny` rule matched.

### 413 Request Entity Too Large
`client_max_body_size 50m;` in http, server or location.

### Redirect loop (ERR_TOO_MANY_REDIRECTS)
- HTTP→HTTPS redirect behind a TLS-terminating load balancer/Cloudflare: nginx sees `http` every time. Use `$http_x_forwarded_proto` or redirect at the LB.
- The app redirects to HTTPS but doesn't know it's behind TLS → send `X-Forwarded-Proto`.

### Changes don't apply
- Forgot `nginx -s reload`, or reload failed (look for `[emerg]` in the error log).
- The file isn't included (check `nginx -T`), or another `server` block wins (duplicate `server_name` → `conflicting server name` warning).
- Browser cache, especially for **301s, which browsers cache permanently**. Test with curl or a private window. Use 302 while experimenting.

### Address already in use
`bind() to 0.0.0.0:80 failed (98: Address already in use)` → `sudo ss -ltnp | grep :80` to find the other process (Apache? another nginx? a container?).

### Wrong server block answers
`curl -H "Host: name" ...` and check `server_name` + `default_server`. Unknown hosts go to the default server, so add a catch-all that `return 444;`.

### WebSocket connects then drops after 60s
Missing `Upgrade`/`Connection` headers, or `proxy_read_timeout` too short (see `examples/09-websockets.conf`).

## Useful one-liners

```bash
# Top requested URLs
awk '{print $7}' access.log | sort | uniq -c | sort -rn | head
# Status code distribution
awk '{print $9}' access.log | sort | uniq -c | sort -rn
# Top client IPs
awk '{print $1}' access.log | sort | uniq -c | sort -rn | head
# All 5xx
awk '$9 ~ /^5/' access.log | tail
# Slowest requests (using the lab's rt= field)
grep -o 'rt=[0-9.]*' access.log | sort -t= -k2 -rn | head
# Connections per state
ss -tan | awk '{print $1}' | sort | uniq -c
```
