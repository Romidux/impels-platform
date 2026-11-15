# Plan 1 — Seguridad y base de datos

**Objetivo:** que nadie pueda darse permisos, cambiarse el plan, falsear precios, vaciar el stock de una tienda ni usar el correo de la plataforma. Y que el esquema guardado en el repositorio coincida con la base real.

**Cierra:** S1–S13 e I4 de la auditoría. Los roles de equipo (S8) se diseñan acá y se aplican en el plan 7, junto con las invitaciones.

**Tamaño total:** 6–8 días de trabajo. Es el primero porque todo lo demás se apoya en esto.

Tamaños: **S** horas · **M** 1–2 días · **L** 3–5 días.

---

## Decisiones tuyas

| # | Decisión | Mi recomendación |
|---|---|---|
| D1.1 | Quién es superadmin | Lista de emails en la variable de entorno **más** una marca en `app_metadata`, que solo se puede poner desde Supabase. Se exige email confirmado. **Decidido (15/11):** la superadmin es tu cuenta personal, la misma que hoy administra la tienda Geko. Funciona así; si más adelante querés separar "administrar la plataforma" de "tener una tienda", se crea una cuenta aparte. |
| D1.2 | Tope de pedidos por visitante | 5 pedidos cada 10 minutos por IP y por tienda. Un cliente real no lo alcanza. |
| D1.3 | ¿El comerciante puede borrar su propia tienda? | Hoy la base lo permite sin pantalla. Recomiendo quitarlo y que sea un pedido a soporte, hasta tener una pantalla con confirmación. |

---

## Tareas

### 1.1 Superadmin que no se pueda autoasignar (S1) — M

- **Código:** nuevo `src/lib/auth/superadmin.ts` con `isSuperAdmin(user)` y `assertSuperAdmin()`. Lee `user.app_metadata.is_super_admin` y la lista de emails; ignora `user_metadata`. Reemplaza las 5 copias: `middleware.ts`, `admin/layout.tsx`, `admin/billing/actions.ts`, `admin/stores/actions.ts`, `admin/announcements/page.tsx`.
- **Migración:** recrea la regla de `platform_announcements` para que mire `app_metadata`.
- **Vos:** correr en Supabase el SQL que marca tu usuario (va dentro de la migración, comentado), y una consulta de control que lista si algún usuario ya tiene la marca vieja.
- **Verificar:** prueba automática del helper (un usuario con la marca en `user_metadata` debe dar falso). Con una cuenta de prueba, `/admin` redirige al panel.

### 1.2 Columnas protegidas de la tienda (S2) — S

- **Migración:** los usuarios solo pueden actualizar `name`, `description`, `logo_url` y `updated_at` de `stores` (lo único que el panel edita hoy, `StoreSettingsForm.tsx:211`). Se quita la inserción directa (las tiendas se crean solo con la función de alta) y, según D1.3, el borrado directo. `plan`, `is_active`, `owner_id`, `slug` y los campos de suspensión quedan solo para el servidor.
- **Hallazgo nuevo al planificar:** la regla de inserción permite crear una segunda tienda directamente, ya con `plan = 'pro'`. Queda cerrado con esto.
- **Verificar:** sonda con cuenta de prueba: cambiar `plan` falla, cambiar `name` funciona. El panel de Identidad sigue guardando.

### 1.3 El servidor calcula los precios (S3) — M

- **Migración:** función nueva `place_order` que devuelve el pedido con sus totales. Por cada ítem toma precio, nombre e imagen **de la base** (variante o producto), exige que el producto esté visible y la variante activa, cantidad entre 1 y 999, y recalcula subtotal, descuento y total. Valida el largo de los textos. Solo un miembro de la tienda puede pasar un precio distinto (para el pedido manual).
- La función vieja se mantiene durante la transición, con el mismo cálculo por dentro, para no romper producción entre aplicar la migración y publicar.
- **Código:** `useCheckoutLogic.ts` y `ManualOrderForm.tsx` pasan a la función nueva. El mensaje de WhatsApp usa los totales que devuelve la base.
- **Verificar:** sonda que envía precio 1 → el pedido queda con el precio real. Prueba de punta a punta en la tienda de prueba.

### 1.4 Freno a pedidos falsos (S13) — M

- **Código:** la creación del pedido pasa a una acción de servidor (`store/[slug]/checkout/actions.ts`) con tope por IP y tienda (Upstash, ya instalado) y un campo trampa para bots.
- **Migración:** se quita a los anónimos el permiso de llamar la función directo; la llama el servidor.
- **Verificar:** 6 pedidos seguidos desde la misma IP → el sexto recibe un aviso claro. La sonda anónima directa recibe "sin permiso".

### 1.5 Emails solo desde el servidor (S4) — M

- **Código:** `lib/events.ts` deja de ser un conjunto de acciones públicas y pasa a `lib/email/` (módulo solo de servidor, con el texto escapado). El aviso de pedido lo envía la acción de 1.4, leyendo el email de la tienda en el servidor; se quita `notificationEmail` de lo que viaja al navegador. La bienvenida la envía la acción de alta de tienda.
- El remitente real se resuelve en el plan 2.
- **Verificar:** buscar en el paquete del navegador que no quede ninguna referencia a las funciones de email.

### 1.6 Alta de tienda sin confiar en el navegador (S6) — S

- **Código:** `createStoreForUser` toma el usuario de la sesión; desaparece el parámetro `userId`. Sin sesión no crea nada: la tienda se crea en el onboarding, después del primer ingreso. Se coordina con la tarea 2.3.
- **Verificar:** llamar la acción sin sesión → error controlado.

### 1.7 Tickets de soporte (S5) — S

- **Vos:** correr una consulta de solo lectura que lista las reglas de `support_tickets` y `platform_announcements`, para confirmar el estado real.
- **Migración:** elimina la regla abierta; el dueño ve y crea los suyos.
- **Código:** `admin/support/page.tsx` y `admin/support/[id]/page.tsx` pasan a leer con el cliente de servidor, después de comprobar superadmin.
- **Verificar:** sonda con cuenta de prueba: no ve tickets de otra tienda.

### 1.8 Límite de productos en la base (S7) — S

- **Migración:** disparador que rechaza el producto número 11 en plan gratis.
- **Código:** el 10 sale de `lib/plan.ts` en los 3 lugares; "Duplicar" muestra el aviso de límite.
- **Verificar:** en tienda de prueba gratis con 10 productos, crear y duplicar fallan con el mensaje correcto.

### 1.9 Datos internos fuera de lo público (S9) — M

- **Código:** las páginas de la tienda pública piden columnas explícitas en vez de "todas" (`lib/queries/store.ts`, `checkout/page.tsx`, `catalog/page.tsx`, `product/[productSlug]/page.tsx`).
- **Migración:** un visitante solo puede leer las columnas públicas de `stores` y `store_settings`.
- **Riesgo:** si queda una lectura de "todas las columnas" sin sesión, esa página falla. Por eso primero se publica el código y después se aplica la migración.
- **Verificar:** recorrer home, catálogo, producto y checkout sin sesión, antes y después. La sonda confirma que `owner_id` y `plan` ya no se leen.

### 1.10 Validaciones menores (S10, S11, S12) — S

- IDs de Meta y Google: formato validado al guardar y al insertar en la página.
- Búsquedas del panel: un solo helper que limpia el texto (hoy solo Clientes lo hace).
- Exportación CSV: neutralizar celdas que empiezan con `=`, `+`, `-` o `@`.

### 1.11 Esquema fiel a la base (I4) — M

- **Vos:** exportar el esquema real desde Supabase (te dejo el paso a paso).
- **Código:** reemplazar `supabase/schema.sql`; pasar el SQL que hoy vive como texto en `src/lib/sql/` a migraciones y borrar esos archivos; dejar anotadas las tablas sin uso.
- **Verificar:** comparar el archivo nuevo contra lo que devuelve la sonda.

### 1.12 Sonda de seguridad repetible — S

- `scripts/sonda-seguridad.mjs`: la lectura anónima que ya hice a mano, más las pruebas con una cuenta de prueba. Se corre antes de cada publicación.

---

## Orden

1. 1.12 (la sonda primero: mide el antes).
2. 1.1 y 1.2 — cierran los dos agujeros más graves y son chicos.
3. 1.3 → 1.4 → 1.5 — van juntos: tocan el mismo flujo de pedido.
4. 1.6, 1.7, 1.8, 1.10.
5. 1.9 — último de los que tocan la tienda pública, por el riesgo.
6. 1.11.

## Qué te toca a vos

- Crear una **cuenta de prueba** y una **tienda de prueba** (sirven para todos los planes).
- Aplicar las migraciones, una por una, en el orden indicado.
- Correr las dos consultas de control (superadmin y reglas de soporte).
- Exportar el esquema.

## Fuera de este plan

- Roles de Admin y Editor aplicados en la base → plan 7.
- Remitente y dominio de correo → plan 2.
- Monitoreo de errores y pruebas automáticas generales → plan 9.
