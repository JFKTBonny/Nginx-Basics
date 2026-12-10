# 05: Hands-on Exercises

Start the lab first: `docker compose up -d --build`, then open <http://localhost:8080>.
After every config edit run: `docker compose exec nginx nginx -t && docker compose exec nginx nginx -s reload`

## Level 1: Basics

1. **See the proxy at work.** `curl localhost:8080/marvel/whoami` and read `originalUrl` and `headers`. Which headers did nginx add?
2. **Break the trailing slash.** In `nginx/conf.d/default.conf` change `proxy_pass http://marvel_api/;` to `proxy_pass http://marvel_api;`. Reload, call `/marvel/whoami` again. What path does the backend get now and why? Put it back.
3. **Add a route.** Make `GET /ping` return `pong` directly from nginx (hint: `location =` + `return 200`).
4. **Custom 404.** Create `nginx/html/404.html` and make nginx use it for unknown paths.

## Level 2: Proxy & Load Balancing

5. **Scale.** `docker compose up -d --scale marvel=3`, reload nginx, then run
   `for i in 1 2 3 4 5 6; do curl -sI localhost:8080/marvel/ | grep X-Served-By; done`. Change the upstream to `least_conn` and then `ip_hash`. What changes?
6. **Kill a backend.** `docker stop nginx-basics-marvel-2` while looping requests. Do clients notice? Look at the error log.
7. **Backend down page.** `docker compose stop dc` and call `/dc/`. You should get the JSON from `@backend_down`. Restart it.
8. **Headers.** Remove `include snippets/proxy-params.conf;` from `/dc/`, reload, call `/dc/whoami`. Compare the `host` header before and after.

## Level 3: Protection

9. **Rate limit.** Fire 40 requests in a loop (see the cheatsheet) and count the 429s. Change `burst`, remove `nodelay`, and observe the difference (timing with `-w "%{time_total}"`).
10. **Basic auth.** Protect `/dc/` with a password (`examples/10-access-control.conf`). Create the htpasswd file with
    `docker run --rm httpd:alpine htpasswd -nbB admin secret > nginx/.htpasswd` and mount it.
11. **Security headers.** Use <https://securityheaders.com>-style reasoning: what does each header in `snippets/security-headers.conf` prevent?

## Level 4: Production skills

12. **HTTPS locally.** Generate a self-signed cert (command in `examples/04-https-tls.conf`), mount it, add a `listen 8443 ssl` server, publish port 8443, and test with `curl -k https://localhost:8443/marvel/`.
13. **Caching.** Add a `proxy_cache` to `/marvel/` (`examples/06-caching.conf`), call it twice and watch `X-Cache-Status` go `MISS` → `HIT`. Why is POST `/get-hero` never cached?
14. **JSON logs.** Switch `access_log` to the `json` format defined in `nginx.conf` and pipe the logs into `jq`: `docker compose logs nginx --no-log-prefix | jq -R 'fromjson? // empty'` (the filter skips non-JSON error-log lines)
15. **Validate everything.** Make a deliberate typo in an example and run `./scripts/test-configs.sh`. Read the error. Wire the script into CI (GitHub Actions: `run: ./scripts/test-configs.sh`).

## Quiz (answers at the bottom)

1. A request for `/images/logo.png` with `location /images/ {}` and `location ~* \.png$ {}`: which wins?
2. Same, but the first is `location ^~ /images/ {}`?
3. What's the difference between `nginx -s reload` and restarting the container?
4. Why does `add_header` in a location make the server-level security headers disappear?
5. What status do you get when the backend takes 90s with default settings?

<details><summary>Answers</summary>

1. The regex (`~*`): regexes beat plain prefixes.
2. `^~ /images/`: it disables regex checking when it's the longest prefix.
3. Reload is graceful (in-flight requests finish, invalid config is rejected and the old one keeps running); a restart drops connections and fails hard on a bad config.
4. `add_header` is inherited only when the inner block has none of its own.
5. 504 Gateway Timeout (`proxy_read_timeout` defaults to 60s).
</details>
