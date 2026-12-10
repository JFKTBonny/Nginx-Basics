const os = require('os');
const express = require('express');
const app = express();

const PORT = process.env.PORT || 8192;

// Trust the X-Forwarded-* headers set by nginx so req.ip / req.protocol
// reflect the real client, not the proxy.
app.set('trust proxy', true);

app.use(express.json({ limit: '1mb' }));
app.use(express.urlencoded({ extended: true, limit: '1mb' }));

// Tag every response with the container that served it.
// Hit the API several times through nginx to watch load balancing happen.
app.use((req, res, next) => {
  res.set('X-Served-By', os.hostname());
  next();
});

const { getMarvelHeroes } = require('./heroes-api');

app.get('/', (req, res) => res.send('MARVEL API is up. POST /get-hero with {"superhero":"..."}'));

// Used by the Docker healthcheck (and by nginx depends_on: service_healthy).
app.get('/health', (req, res) => res.json({ status: 'ok' }));

// Debug endpoint: shows what the backend actually received from nginx.
// Use it to learn how proxy_pass rewrites paths and which headers get forwarded.
app.all('/whoami', (req, res) =>
  res.json({
    service: 'MARVEL',
    container: os.hostname(),
    method: req.method,
    originalUrl: req.originalUrl,
    clientIp: req.ip,
    protocol: req.protocol,
    headers: req.headers,
  })
);

app.post('/get-hero', getMarvelHeroes);

app.listen(PORT, () => console.log('MARVEL API listening on port', PORT));

module.exports = app;
