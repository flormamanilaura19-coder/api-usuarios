CREATE TABLE usuarios (
  id        INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  nombre    VARCHAR(80)  NOT NULL,
  correo    VARCHAR(120) NOT NULL UNIQUE,
  telefono  VARCHAR(9),
  activo    BOOLEAN      NOT NULL DEFAULT TRUE,
  creado_en TIMESTAMPTZ  NOT NULL DEFAULT now()
);

INSERT INTO usuarios (nombre, correo, telefono) VALUES
  ('Rosa Mamani Quispe',  'rosa.mamani@example.com',  '951234567'),
  ('Luis Condori Apaza',  'luis.condori@example.com', '952345678'),
  ('Elena Huanca Flores', 'elena.huanca@example.com', NULL);

SELECT * FROM usuarios ORDER BY id;
