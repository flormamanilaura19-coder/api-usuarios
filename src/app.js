import express from 'express';
import helmet from 'helmet';
import cors from 'cors';
import { rateLimit } from 'express-rate-limit';
import { config } from './config/env.js';
import { pool } from './config/db.js';
import usuariosRoutes from './routes/usuarios.routes.js';
import { notFound } from './middlewares/notFound.js';
import { errorHandler } from './middlewares/errorHandler.js';

const app = express();

// TODO 1: confiar en el PRIMER proxy (Render/Railway se ubican delante de tu app).
// Sin esto, todas las peticiones parecen venir de una sola IP y el limitador
// terminaría bloqueando a todos los clientes a la vez.
app.set('trust proxy', 1);

// TODO 2: cabeceras de seguridad (también quita X-Powered-By).
app.use(helmet());

// TODO 3: CORS con lista blanca (config.origenes).
// Las apps móviles, Thunder Client y curl no envían Origin: se permiten.
app.use(
  cors({
    origin(origin, cb) {
      if (!origin) return cb(null, true);
      if (config.origenes.includes(origin)) return cb(null, true);

      const error = new Error('Origen no permitido');
      error.codigo = 'CORS';
      return cb(error);
    },
    methods: ['GET', 'POST', 'PUT', 'DELETE'],
    maxAge: 600,
  })
);

// TODO 4: límite de tamaño del cuerpo JSON (10 KB).
app.use(express.json({ limit: '10kb' }));

// Salud ANTES del limitador: el monitor de la plataforma la consulta con frecuencia.
app.get('/api/salud', async (req, res) => {
  const { rows } = await pool.query('SELECT now() AS hora');
  res.json({
    estado: 'ok',
    entorno: config.entorno,
    version: '1.0.2',
    hora: rows[0].hora,
  });
});

// TODO 5: limitador general para todo lo que cuelgue de /api.
app.use(
  '/api',
  rateLimit({
    windowMs: 15 * 60 * 1000,
    limit: config.limiteMax,
    standardHeaders: 'draft-8',
    legacyHeaders: false,
    message: { mensaje: 'Demasiadas peticiones, intente más tarde' },
  })
);

app.use('/api/usuarios', usuariosRoutes);
app.use(notFound);
app.use(errorHandler);

export default app;
