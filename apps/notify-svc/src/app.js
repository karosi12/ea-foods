import express from 'express';

export function createApp({ logger }) {
  const app = express();
  app.disable('x-powered-by');

  // One log line per request, written when the response finishes.
  app.use((req, res, next) => {
    const start = process.hrtime.bigint();
    res.on('finish', () => {
      logger.info('request', {
        method: req.method,
        path: req.path,
        status: res.statusCode,
        durationMs: Number(process.hrtime.bigint() - start) / 1e6,
      });
    });
    next();
  });

  app.get('/health', (_req, res) => {
    res.json({ status: 'ok' });
  });

  // The ALB sends /notify and /notify/* here.
  app.get(['/notify', '/notify/*rest'], (req, res) => {
    logger.info('notification received', { path: req.path });
    res.json({ message: 'notification logged' });
  });

  app.use((_req, res) => {
    res.status(404).json({ error: 'not found' });
  });

  // eslint-disable-next-line no-unused-vars -- Express needs all four arguments
  app.use((err, _req, res, _next) => {
    logger.error('unhandled error', { error: err.message });
    res.status(500).json({ error: 'internal error' });
  });

  return app;
}
