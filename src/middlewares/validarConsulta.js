// Los NOMBRES de columna no se pueden parametrizar ($1): se eligen de una lista blanca.
const ORDENABLES = { id: 'id', nombre: 'nombre', correo: 'correo', creado: 'creado_en' };

export function validarConsulta(req, res, next) {
  const { orden = 'id', dir = 'asc', q = '', limite = '20', pagina = '1' } = req.query;
  const errores = [];

  // TODO 8: validar cada parámetro con lista blanca y tipos estrictos.
  // Object.hasOwn evita que claves heredadas como "constructor" pasen el filtro.
  if (typeof orden !== 'string' || !Object.hasOwn(ORDENABLES, orden)) {
    errores.push('El parámetro orden no es válido');
  }

  if (dir !== 'asc' && dir !== 'desc') {
    errores.push("El parámetro dir debe ser 'asc' o 'desc'");
  }

  if (typeof q !== 'string' || q.length > 50) {
    errores.push('El parámetro q debe ser texto de hasta 50 caracteres');
  }

  if (
    typeof limite !== 'string' ||
    !/^\d+$/.test(limite) ||
    !Number.isSafeInteger(Number(limite)) ||
    Number(limite) < 1 ||
    Number(limite) > 100
  ) {
    errores.push('El parámetro limite debe ser un entero entre 1 y 100');
  }

  if (
    typeof pagina !== 'string' ||
    !/^\d+$/.test(pagina) ||
    !Number.isSafeInteger(Number(pagina)) ||
    Number(pagina) < 1
  ) {
    errores.push('El parámetro pagina debe ser un entero mayor o igual a 1');
  }

  if (errores.length > 0) {
    return res.status(400).json({ mensaje: 'Parámetros no válidos', errores });
  }

  // En Express 5 req.query es de solo lectura: guardamos lo validado en res.locals.
  res.locals.consulta = {
    columna: ORDENABLES[orden],
    dir: dir.toUpperCase(),
    q,
    limite: Number(limite),
    pagina: Number(pagina),
  };
  next();
}
