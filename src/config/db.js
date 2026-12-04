import pg from 'pg';
import { config } from './env.js';

const { Pool } = pg;

// TODO 1 completado: Pool usando la URL de conexión de la plataforma.
// - ssl: obligatorio en la nube (Render/Railway); en local se desactiva con PGSSL=false.
// - max: 5 conexiones (el plan gratuito admite pocas).
// - connectionTimeoutMillis: 10 s para no quedarse esperando si la base no responde.
export const pool = new Pool({
  connectionString: config.databaseUrl,
  ssl: config.usarSsl ? { rejectUnauthorized: false } : false,
  max: 5,
  connectionTimeoutMillis: 10000,
});

// TODO 2 completado: registrar errores inesperados del pool.
pool.on('error', (err) => {
  console.error('Error inesperado en el pool:', err.message);
});
