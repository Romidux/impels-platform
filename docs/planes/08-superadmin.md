# Plan 8 — Superadmin

**Objetivo:** que tu panel de administración sirva para operar el negocio —cobrar, atender, comunicar— y no tenga botones de mentira.

**Cierra:** X1–X6. X6 (grillas del superadmin en una sola columna) ya se corrigió el 15/11 en la rama `tienda/vista-previa`, junto con el arreglo de la vista previa: era el mismo error.

**Tamaño total:** 6–8 días.

Tamaños: **S** horas · **M** 1–2 días · **L** 3–5 días.

---

## Decisiones tuyas

| # | Decisión | Mi recomendación |
|---|---|---|
| D8.1 | "Ingresar a dashboard" de una tienda | Quitar el botón ahora. Entrar de verdad como otro usuario es delicado (te saca de tu sesión y hay que registrarlo bien). La ficha de tienda del admin ya muestra sus datos; si después hace falta, se construye un "ver como" de solo lectura. |
| D8.2 | Secciones "Próximamente" del menú | **Decidido (15/11): se dejan como están.** Es tu panel interno, ningún comerciante lo ve. |
| D8.3 | Verificación en dos pasos para tu cuenta | Sí. Es la cuenta que puede borrar tiendas. |

---

## Tareas

### 8.1 Quitar la suplantación simulada (X1, D8.1) — S

- **Código:** eliminar `ImpersonateButton.tsx` y su uso en `admin/stores/[id]/page.tsx`. En su lugar, "Ver tienda pública".

### 8.2 Menú del admin (X4, D8.2) — no se hace

- Por D8.2 las 5 entradas "Próximamente" quedan. El hallazgo X4 se da por aceptado.

### 8.3 Anuncios que se pueden crear (X2) — M

- **Código:** crear, editar, publicar, despublicar y eliminar, con acciones de servidor. Tipo (información, aviso, novedad) y fecha de fin opcional.
- Del lado del comerciante: se puede cerrar y no vuelve a aparecer.
- **Verificar:** publicar un anuncio y verlo en el Inicio de la tienda de prueba.

### 8.4 Soporte con respuesta (X3) — M

- **Migración:** tabla `support_messages`, para que un ticket sea una conversación y no una sola nota.
- **Código:** bandeja con filtros por estado, correo del dueño visible, responder y cerrar. Correos de aviso en ambos sentidos (se apoya en 7.6).

### 8.5 Facturación real (X5) — M

- **Código:** `admin/billing`: registrar un pago (monto, medio, período), historial por tienda, listas "vencen en 7 días" y "vencidos", ingresos del mes. Usa las tablas de la tarea 7.3.
- Desde la lista de vencidos, botón para bajar una tienda a Gratis: por D7.5 la baja es manual.
- Cambiar el plan a mano sigue existiendo, pero deja registro.

### 8.6 Registro de acciones visible — M

- **Código:** página `admin/log` que lista la tabla que ya existe. Todas las acciones de admin escriben ahí: suspender, reactivar, cambiar plan, registrar pago, borrar tienda, publicar anuncio. Hoy solo el borrado lo hace.

### 8.7 Resumen para decidir — M

- **Código:** `admin/page.tsx`: altas por semana, tiendas activas (con pedido en los últimos 30 días), tiendas sin productos a los 3 días del alta (para escribirles), y el paso en el que se quedan los que no completan.

### 8.8 Verificación en dos pasos (D8.3) — M

- **Código:** activar el segundo factor de Supabase para cuentas superadmin y exigirlo al entrar a `/admin`.
- **Vos:** configurar la app de códigos en tu celular.

---

## Orden

1. 8.1 — una hora, quita lo engañoso.
2. 8.5 — lo necesitás apenas cobres al primer cliente.
3. 8.4, 8.3.
4. 8.6, 8.7, 8.8.

## Qué te toca a vos

- Aplicar 1 migración (8.4).
- Activar el segundo factor.

## Depende de

- Plan 1, tareas 1.1 y 1.7.
- Plan 7, tareas 7.3 y 7.6.

## Fuera de este plan

- Funciones activables por tienda.
- Administración de plantillas.
- Más de un administrador con permisos distintos.
