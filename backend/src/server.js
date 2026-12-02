require('dotenv').config();
const { createApp } = require('./app');
const { createPool } = require('./db');

// Load private configuration first, then inject the shared pool into the API.
const pool = createPool();
const app = createApp({ pool, env: process.env });
const port = Number(process.env.PORT || 3000);

const server = app.listen(port, () => {
  console.log(`Faculty scheduler API listening on port ${port}`);
});

async function shutdown() {
  // Stop accepting requests before releasing the pool's database connections.
  server.close(async () => {
    await pool.end();
    process.exit(0);
  });
}

process.on('SIGINT', shutdown);
process.on('SIGTERM', shutdown);
