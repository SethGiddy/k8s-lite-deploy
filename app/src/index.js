const express = require('express');
const client = require('prom-client');
const os = require('os');

const app = express();
const PORT = process.env.PORT || 8080;
const SERVICE_NAME = process.env.SERVICE_NAME || 'klite-service';
const VERSION = process.env.APP_VERSION || '1.0.0';

// ---- Prometheus metrics setup ----
const register = new client.Registry();
client.collectDefaultMetrics({ register, prefix: 'kliteservice_' });

const httpRequestDuration = new client.Histogram({
  name: 'kliteservice_http_request_duration_seconds',
  help: 'Duration of HTTP requests in seconds',
  labelNames: ['method', 'route', 'status_code'],
  buckets: [0.01, 0.05, 0.1, 0.3, 0.5, 1, 2, 5],
});
const httpRequestsTotal = new client.Counter({
  name: 'kliteservice_http_requests_total',
  help: 'Total number of HTTP requests',
  labelNames: ['method', 'route', 'status_code'],
});
register.registerMetric(httpRequestDuration);
register.registerMetric(httpRequestsTotal);

app.use(express.json());

// ---- Request timing / metrics middleware ----
app.use((req, res, next) => {
  const end = httpRequestDuration.startTimer();
  res.on('finish', () => {
    const route = req.route ? req.route.path : req.path;
    const labels = { method: req.method, route, status_code: res.statusCode };
    end(labels);
    httpRequestsTotal.inc(labels);
  });
  next();
});

// ---- Simulated CPU-bound work, useful for HPA / scaling demos ----
function doWork(iterations) {
  let acc = 0;
  for (let i = 0; i < iterations; i++) {
    acc += Math.sqrt(i) * Math.sin(i);
  }
  return acc;
}

// ---- Routes ----
app.get('/', (req, res) => {
  res.json({
    service: SERVICE_NAME,
    version: VERSION,
    message: 'Hello from Kubernetes-Lite Deploy!',
    hostname: os.hostname(),
    timestamp: new Date().toISOString(),
  });
});

// Liveness probe: is the process alive?
app.get('/healthz', (req, res) => {
  res.status(200).json({ status: 'ok' });
});

// Readiness probe: is the process ready to serve traffic?
app.get('/readyz', (req, res) => {
  res.status(200).json({ status: 'ready' });
});

// Simple work endpoint to generate CPU load for scaling demos
app.get('/work', (req, res) => {
  const iterations = Math.min(parseInt(req.query.n) || 2_000_000, 20_000_000);
  const start = Date.now();
  const result = doWork(iterations);
  res.json({
    hostname: os.hostname(),
    iterations,
    result,
    durationMs: Date.now() - start,
  });
});

// Prometheus scrape endpoint
app.get('/metrics', async (req, res) => {
  res.set('Content-Type', register.contentType);
  res.end(await register.metrics());
});

app.use((req, res) => {
  res.status(404).json({ error: 'not found' });
});

// Only bind a port when run directly (node src/index.js), not when required by tests.
if (require.main === module) {
  const server = app.listen(PORT, () => {
    console.log(`${SERVICE_NAME} v${VERSION} listening on port ${PORT}`);
  });

  // ---- Graceful shutdown (important for smooth rolling updates in k8s) ----
  function shutdown(signal) {
    console.log(`Received ${signal}, shutting down gracefully...`);
    server.close(() => {
      console.log('HTTP server closed.');
      process.exit(0);
    });
    // Force exit if not closed in time
    setTimeout(() => process.exit(1), 10_000).unref();
  }

  process.on('SIGTERM', () => shutdown('SIGTERM'));
  process.on('SIGINT', () => shutdown('SIGINT'));
}

module.exports = app;
