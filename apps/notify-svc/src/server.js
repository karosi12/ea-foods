import { createApp } from './app.js';
import { createLogger } from './logger.js';

const logger = createLogger();
const port = Number(process.env.PORT ?? 3000);

const server = createApp({ logger }).listen(port, () => {
  logger.info('listening', { port });
});

// ECS sends SIGTERM before stopping a task: finish in-flight requests, then exit.
for (const signal of ['SIGTERM', 'SIGINT']) {
  process.on(signal, () => {
    logger.info('shutting down', { signal });
    server.close(() => process.exit(0));
    setTimeout(() => process.exit(1), 10_000).unref();
  });
}
