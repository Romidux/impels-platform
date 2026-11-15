# Plan 9 — Calidad e infraestructura

**Objetivo:** poder cambiar cosas sin miedo: un entorno de pruebas separado, controles automáticos antes de publicar, y enterarte de un error antes que tu cliente.

**Cierra:** I2, I3, I5–I7, I9, I10, y lo que la auditoría no pudo cubrir.

**Tamaño total:** 8–10 días. **Las dos primeras tareas van antes que cualquier otro plan.**

Tamaños: **S** horas · **M** 1–2 días · **L** 3–5 días.

---

## Decisiones tuyas

| # | Decisión | Mi recomendación |
|---|---|---|
| D9.1 | Base de datos separada para desarrollo | Sí, un segundo proyecto gratuito de Supabase. Hoy tu computadora trabaja contra la base de producción: cada prueba toca datos reales. |
| D9.2 | Monitoreo de errores | Sentry, plan gratuito. |
| D9.3 | Copias de seguridad | Confirmar qué incluye tu plan de Supabase. Si no tiene copias diarias, una exportación semanal automática hasta que haya clientes pagos, y ahí pasar al plan que las incluye. |
| D9.4 | Protección de la rama principal | Que no se pueda publicar si fallan los controles. |

---

## Tareas

### 9.1 Sacar el proyecto de OneDrive (I7) — S

- Pendiente ya acordado. Medido antes: leer archivos ahí es 58 veces más lento, y por eso cada pantalla tarda 40–50 s la primera vez en desarrollo.
- **Cómo, paso a paso.** En vez de mover la carpeta (pesa cientos de MB por `node_modules`), se baja una copia limpia en otro lugar:
  1. **Yo:** dejo todo guardado y subido a GitHub, incluidos estos documentos.
  2. **Vos:** elegís la carpeta nueva, fuera de OneDrive. Sugerencia: `C:\dev\impels-platform`.
  3. **Vos:** en una terminal, `git clone https://github.com/Romidux/impels-platform.git C:\dev\impels-platform`.
  4. **Vos:** copiás a la carpeta nueva los dos archivos que no están en GitHub: `.env.local` y la carpeta `.claude`.
  5. **Vos:** `npm install` dentro de la carpeta nueva.
  6. **Yo:** copio mis notas de trabajo al lugar que corresponde a la carpeta nueva, para no empezar de cero.
  7. **Vos:** abrís una sesión nueva de Claude Code en `C:\dev\impels-platform`.
  8. Cuando confirmemos que todo anda, borrás la carpeta vieja de OneDrive.

### 9.2 Entorno de desarrollo separado (I9, D9.1) — M

- **Vos:** crear el segundo proyecto en Supabase.
- **Código:** aplicarle el esquema (tarea 1.11) y un script de datos de ejemplo. `.env.local` apunta a desarrollo; las claves de producción quedan solo en Vercel. Las cuentas y tiendas de prueba viven acá.
- **Efecto:** todas las migraciones de los otros planes se prueban primero acá, y recién después las aplicás en producción.
- **Verificar:** la sonda de seguridad corre contra desarrollo sin tocar producción.

### 9.3 Controles automáticos (I2, D9.4) — M

- **Código:** corregir los 35 errores y 87 advertencias del linter, para que `npm run validate` pase.
- Flujo en GitHub que corre tipos, linter, compilación y pruebas en cada cambio. `main` protegida.

### 9.4 Pruebas automáticas (I3) — L

- **De funciones:** moneda, direcciones, stock, precio "desde", teléfonos, validación del diseño.
- **De la base (contra desarrollo):** `place_order`, `update_order_status`, `save_product`, reglas de seguridad por rol.
- **De punta a punta:** registrarse → crear producto → pedir desde la tienda → verlo en el panel → cancelarlo → el stock vuelve. Es el recorrido que hoy nadie prueba completo.

### 9.5 Monitoreo de errores (D9.2) — S

- **Código:** Sentry en navegador y servidor, con aviso por correo. Página de error con un mensaje útil en vez de pantalla en blanco.
- **Vos:** crear la cuenta y pasarme la clave del proyecto.

### 9.6 Copias de seguridad (I10, D9.3) — S

- **Vos:** revisar en Supabase qué copias tiene tu plan.
- **Código:** si hace falta, exportación semanal programada. Probar una restauración en desarrollo: una copia que nunca se restauró no es una copia.

### 9.7 Panel en celular — M

- Lo que la auditoría no pudo cubrir. Con tu sesión iniciada en el navegador de esta app, recorrer las 12 pantallas a 375 px, listar lo que se rompe y corregirlo.

### 9.8 Rendimiento y accesibilidad básicos — M

- Medir home, producto, checkout y landing en celular. Etiquetas de formularios, contraste, tamaño de botones, navegación con teclado.

### 9.9 Limpieza (I5, I6) — S

- `.env.example` completo. Fuera `scratch.js` y el código sin uso que quede después del plan 4. README actualizado con el dominio real y los pasos de instalación.

---

## Orden

1. **9.1 y 9.2 — primero de todo**, antes del plan 1.
2. 9.3 — apenas arranca el plan 1, para que cada cambio pase por los controles.
3. 9.5, 9.6.
4. 9.4 — se va escribiendo junto con cada plan: las pruebas de `place_order` con el plan 1, las de estados con el plan 3, etc.
5. 9.7, 9.8, 9.9.

## Qué te toca a vos

- Mover la carpeta.
- Crear el proyecto de desarrollo en Supabase y la cuenta de Sentry.
- Iniciar sesión en el navegador de esta app para 9.7.

## Fuera de este plan

- Entorno de preproducción con dominio propio.
- Pruebas de carga.
