// Minimal JSON logger: one object per line on stdout, which CloudWatch Logs stores as-is
// and Logs Insights can query by field.
export function createLogger({ service = 'notify-svc', write = (line) => process.stdout.write(line) } = {}) {
  const log = (level, msg, fields = {}) => {
    write(`${JSON.stringify({ time: new Date().toISOString(), level, service, msg, ...fields })}\n`);
  };

  return {
    info: (msg, fields) => log('info', msg, fields),
    warn: (msg, fields) => log('warn', msg, fields),
    error: (msg, fields) => log('error', msg, fields),
  };
}
