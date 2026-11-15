# Plan 2 — Acceso, cuenta y dominio

**Objetivo:** que un comerciante pueda registrarse sin tropiezos, recuperar su contraseña, administrar su cuenta, y que los correos lleguen de verdad desde tu dominio.

**Cierra:** A1–A9, C6, I1, I8.

**Tamaño total:** 5–7 días, más las esperas de DNS y de Google.

Tamaños: **S** horas · **M** 1–2 días · **L** 3–5 días.

---

## Decisiones tuyas

| # | Decisión | Mi recomendación |
|---|---|---|
| D2.1 | ¿Exigir confirmar el email al registrarse? | Sí, pero dejando entrar al panel enseguida y mostrando un aviso hasta que confirme. Evita cuentas con emails ajenos sin frenar el alta. |
| D2.2 | ¿Migrar ya a `impelspy.com`? | **Decidido (15/11): sí**, en este plan. |
| D2.3 | Email de soporte único | `soporte@impelspy.com`. Y `pedidos@impelspy.com` como remitente de avisos. **Todavía no existen** (15/11): ver la tarea 2.6. |
| D2.4 | Estilo de login y registro | Llevarlos al estilo claro del panel. Hoy son oscuros con degradados y parecen otro producto. |

---

## Tareas

### 2.1 Recuperar contraseña (A1) — S

- **Código:** `app/forgot-password/page.tsx` (pide el email) y `app/reset-password/page.tsx` (nueva contraseña). `middleware.ts` las deja pasar sin sesión. El mensaje es el mismo exista o no la cuenta.
- **Vos:** en Supabase, agregar la dirección de `/reset-password` a las permitidas y traducir la plantilla del correo.
- **Verificar:** pedir el link con la cuenta de prueba, cambiar la clave, entrar.

### 2.2 Página "Mi cuenta" (C6) — M

- **Código:** `dashboard/account/page.tsx`: cambiar contraseña, cambiar email (con confirmación), cerrar sesión en todos los dispositivos. "Mi perfil" del encabezado apunta acá.
- **Verificar:** cambiar la clave de la cuenta de prueba y volver a entrar.

### 2.3 Registro en un solo paso seguro (A3, A4, A7) — M

- **Código:** `register/page.tsx`: antes de crear la cuenta se comprueba que el nombre de tienda esté libre (acción de servidor). La tienda se crea con el usuario de la sesión (tarea 1.6). Si hace falta confirmar el email, se muestra "revisá tu correo" en vez de mandar al login.
- `?plan=pro` se recuerda y, al terminar, lleva a Plan con el aviso de cómo pasar a Pro.
- **Verificar:** registrar con un nombre de tienda ya usado → avisa antes de crear la cuenta. Registrar desde "Empezar Pro" → termina en Plan.

### 2.4 Detalles del registro y el login (A5, A6, A8) — S

- Links reales a `/terms` y `/privacy`.
- Mensajes de error en español (tabla de traducción de los errores de Supabase).
- La dirección de la tienda se arma con la variable de entorno, en un helper único. Hoy está escrita a mano en `register/page.tsx:311,325` y `onboarding/page.tsx:213,371`.

### 2.5 Límite de intentos bien puesto (A2) — S

- **Código:** `middleware.ts`: se quita el tope al simple hecho de abrir `/login` y `/register`. Queda en las acciones que sí importan (alta de tienda, exportación, pedido) y con una página de aviso en vez de texto plano. La protección contra fuerza bruta del login la da Supabase.
- **Vos:** revisar en Supabase que los límites de intentos de inicio de sesión estén activos.
- **Verificar:** recargar `/login` 15 veces no bloquea.

### 2.6 Correo real (I1) — S, más espera de DNS

- **Vos:** en Resend, agregar `impelspy.com` y cargar en GoDaddy los registros que indica. Puede tardar horas.
- **Sobre las casillas:**
  - `pedidos@impelspy.com` **no necesita casilla**. Es solo el nombre con el que salen los avisos; alcanza con verificar el dominio en Resend.
  - `soporte@impelspy.com` sí tiene que **recibir**. Lo más simple es un reenvío a tu Gmail: no es una casilla nueva que revisar, los mensajes te llegan donde ya leés. Se configura en el DNS del dominio; lo vemos juntas al llegar a esta tarea, según lo que ofrezca tu cuenta de GoDaddy.
  - Los avisos salen con "responder a" apuntando a soporte, así una respuesta del comerciante no se pierde.
  - Hasta que el reenvío exista, el correo de soporte se lee de una variable de entorno y puede ser tu Gmail.
- **Código:** remitente desde variable de entorno; plantillas de bienvenida y de pedido nuevo con el estilo verde actual (hoy usan un degradado azul viejo) y con el detalle del pedido.
- **Verificar:** recibir un correo de pedido en una casilla que no sea la tuya.

### 2.7 Un solo dominio y contacto en el código (I8) — S

- **Código:** reemplazar `impels.com`, `impels.app`, `impelscommerce.com` y `vercel.app` por variables de entorno. Email de soporte único en `lib/config.ts`, usado en Plan, legales y landing. Actualizar `.env.example`.
- **Verificar:** buscar en todo el código que no quede ninguno de los cuatro dominios.

### 2.8 Migración a `impelspy.com` (I8) — M, más esperas

Lista ya armada en sesiones anteriores:

1. Vercel: agregar el dominio y apuntar el DNS.
2. Supabase: dirección del sitio y direcciones permitidas.
3. Variables de entorno en Vercel.
4. Google Cloud: dominio autorizado y los 3 links de marca.
5. Search Console: verificar el dominio nuevo.
6. Redirección permanente desde `vercel.app`, para no romper links ya compartidos.
7. Recién entonces, pedir de nuevo la verificación de marca a Google, con los legales corregidos (plan 7) y la landing sin elementos invisibles.

- **Verificar:** login con Google, registro, tienda pública y correo, todo desde el dominio nuevo.

### 2.9 Unificar el aspecto de las pantallas de acceso (A9) — M

- Según D2.4. Login, registro, onboarding, recuperar y nueva contraseña con los mismos componentes del panel.
- **Te aviso qué mirar** antes de publicar: son las primeras pantallas que ve un comerciante.

---

## Orden

1. 2.1 (bloqueante).
2. 2.6 — arrancar ya el DNS, porque tiene espera.
3. 2.3, 2.4, 2.5.
4. 2.2.
5. 2.7 → 2.8.
6. 2.9.

## Qué te toca a vos

- Resend y GoDaddy (registros de correo).
- Supabase: direcciones permitidas, plantillas de correo en español, decisión D2.1.
- Vercel, Google Cloud y Search Console para la migración.

## Depende de

- Plan 1, tareas 1.5 y 1.6.

## Fuera de este plan

- Invitaciones de equipo → plan 7.
- Dominio propio por tienda (`mitienda.com`) → después de los primeros clientes.
