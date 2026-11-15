# Plan 7 — Oferta comercial: planes, equipo, landing y tienda demo

**Objetivo:** que lo que prometés sea exactamente lo que el producto hace, que el plan Pro tenga contenido y vencimiento reales, y que tengas algo lindo para mostrar.

**Cierra:** L1–L8, C1–C5, C7–C10, F19 y los roles (S8).

**Tamaño total:** 12–15 días.

Tamaños: **S** horas · **M** 1–2 días · **L** 3–5 días.

---

## Decisiones tuyas

| # | Decisión | Mi recomendación |
|---|---|---|
| D7.1 | Qué incluye cada plan | Ver la tabla de abajo. Es una propuesta armada con lo que va a existir al terminar los planes 1 a 6. |
| D7.2 | Precio y período | **Decidido (15/11): 110.000 Gs por mes**, y un plan anual a 1.100.000 Gs (2 meses de regalo). Hoy el código y la landing dicen 220.000: se corrige en la tarea 7.1. |
| D7.3 | Prueba de Pro | 14 días al crear la tienda, sin pedir pago. Al terminar, pasa a Gratis sola. |
| D7.4 | Cómo se cobra por ahora | Transferencia, como hoy, pero con fecha de vencimiento, recordatorios por correo y registro de cada pago. Pasarela online, después de los primeros clientes. |
| D7.5 | Al vencer Pro | Tu respuesta (15/11): aviso unos días antes de la fecha y aviso de que falta el pago al vencer. **Decidido:** la tienda **no baja sola** a Gratis. Vos ves la lista de vencidos en el superadmin y decidís cuándo bajarla. Al cobrar por transferencia, una baja automática podría cortarle el plan a alguien que ya pagó y cuyo pago todavía no registraste. Si se baja a Gratis con más de 10 productos, siguen visibles y solo no se pueden crear nuevos. |
| D7.6 | Cifras y testimonios de la landing | Quitarlos hoy. Volver a ponerlos cuando sean reales. Mientras tanto: la tienda demo y datos ciertos del producto (0 % de comisión, pedido por WhatsApp). |
| D7.7 | Roles | **Admin:** todo menos plan, equipo y cuenta del dueño. **Editor:** productos, categorías, inventario y pedidos; no ve ajustes, cupones ni exportaciones. |
| D7.8 | Tienda demo | Una, de ropa y accesorios, con fotos de uso libre. Si tenés fotos propias o de un comerciante que te autorice, mejor. |

**Propuesta para D7.1**

| | Gratis | Pro |
|---|---|---|
| Productos | 10 | Sin límite |
| Tienda con logo, color y editor | Sí | Sí |
| Banners en la portada | 1 | Hasta 5 |
| Bloques de la home | Básicos | Todos |
| Pedidos por WhatsApp, cupones, clientes | Sí | Sí |
| Importar productos desde planilla | No | Sí |
| Píxel de Meta y Google Analytics | No | Sí |
| Colaboradores | Solo el dueño | Hasta 5, con roles |
| "Hecho con Impels" en el footer | Sí | Se puede quitar |
| Soporte | Por ticket | Por WhatsApp |

---

## Tareas

### 7.1 Una sola fuente para los planes (C3, C4, L2) — M

- **Código:** `lib/plan.ts` pasa a tener el precio (110.000 Gs, D7.2), los límites y la lista de funciones por plan, más un helper `can(tienda, función)`. La landing, la página de Plan, Equipo y el límite de productos leen de ahí. Hoy cada uno dice algo distinto.
- **Verificar:** cambiar un texto en un lugar y verlo cambiar en los tres.

### 7.2 Que Pro realmente habilite cosas — M

- **Código:** aplicar `can()` en cantidad de banners, bloques, importación, píxeles, colaboradores y marca del footer (F19). Lo que no está en el plan se ve con un candado y un link a Plan, no escondido.
- Lo importante también se controla en el servidor, no solo en la pantalla.

### 7.3 Vencimiento y registro de pagos (C4, D7.3–D7.5) — M

- **Migración:** `plan_expires_at` y `trial_ends_at` en la tienda; tabla `plan_payments` (monto, fecha, medio, período cubierto, quién lo registró).
- **Código:** tarea diaria programada en Vercel que avisa por correo 7 días y 1 día antes del vencimiento. En el panel del comerciante: aviso "tu plan vence el…" durante esos días, y aviso fijo "falta el pago" desde el vencimiento. No hay baja automática (D7.5): la hacés vos desde el superadmin (tarea 8.5).
- **Verificar:** en la tienda de prueba, poner un vencimiento a 5 días y otro en el pasado, y ver los dos avisos.

### 7.4 Página de Plan honesta (C4) — S

- **Código:** `dashboard/plan/page.tsx` y `PlanUpgradeButton.tsx`: funciones reales, estado ("Pro hasta el 12/01"), días de prueba restantes, y un botón "Ya transferí" que te avisa con los datos de la tienda.

### 7.5 Equipo que funciona (C1, C2, C9, S8, D7.7) — L

- **Migración:** tabla `store_invitations`; función que devuelve el rol; reglas de la base que distinguen dueño, Admin y Editor.
- **Código:**
  - Invitar por correo con link; `invite/[token]` para aceptar, entrando o creando cuenta.
  - Cambiar rol y quitar miembros, con confirmación.
  - Helper `getActiveStore()` que reemplaza las 17 búsquedas "por dueño" y devuelve tienda + rol. Lista de archivos en la auditoría, punto C9.
  - El menú y las pantallas esconden lo que el rol no puede hacer.
  - La lista muestra nombre y correo, no un código.
- **Verificar:** segunda cuenta de prueba invitada como Editor: edita productos, no puede abrir ajustes. La sonda de seguridad confirma lo mismo contra la base.

### 7.6 Soporte alcanzable (C5) — M

- **Código:** entrada "Ayuda" en el menú y en el menú de celular. Al crear un ticket te llega un correo. El comerciante ve la respuesta y recibe un correo cuando contestás. Link directo a WhatsApp de soporte para Pro.

### 7.7 Menú y nombres (C7, C8) — S

- Orden propuesto: **Inicio** · **Catálogo** (Productos, Categorías, Inventario) · **Ventas** (Pedidos, Clientes, Cupones) · **Tienda** (Diseño, Datos de la tienda, Medición) · **Cuenta** (Equipo, Plan, Mi cuenta, Ayuda). Igual en celular. Los accesos de Inicio usan los mismos nombres.
- "Aplicaciones" pasa a llamarse "Medición" y confirma al guardar.

### 7.8 Inicio útil (C10) — M

- **Código:** gráfico de ventas de 30 días, comparación con el período anterior, y un bloque "Para hacer hoy" (pedidos nuevos, stock bajo, plan por vencer). Usa la función de cifras de la tarea 3.5.

### 7.9 Primeros pasos guiados — M

- **Código:** lista real de arranque que reemplaza al asistente actual y al anillo de progreso: logo, primer producto, WhatsApp, pagos y envíos, compartir el link. Se marca sola y desaparece al completarse.

### 7.10 Landing honesta (L1–L7, D7.6) — M

- **Código:** `(marketing)/page.tsx`:
  - Fuera las cifras y los testimonios.
  - Precios leídos de 7.1.
  - Capturas reales del editor y de la tienda demo en lugar de la maqueta con `impels.app`.
  - Links muertos resueltos: solo las redes que existan, "Ayuda" a soporte, "Ejemplos" a la tienda demo.
  - El contenido principal visible sin esperar al JavaScript (fue uno de los motivos del rechazo de Google).
- Legales: fecha, correo y dominio correctos.
- **Te muestro** la landing antes de publicar.

### 7.11 Tienda demo (L8, D7.8) — M

- **Código:** `scripts/cargar-demo.mjs`, que crea o recrea la tienda `demo` con unos 20 productos con fotos, categorías con imagen, banners y bloques. Es repetible, así no depende de cargarla a mano.
- Link "Ver tienda de ejemplo" en la landing.

---

## Orden

1. 7.10 en versión mínima (quitar cifras y testimonios): se puede hacer ya, es medio día.
2. 7.1 → 7.2 → 7.4.
3. 7.3.
4. 7.5.
5. 7.6, 7.7, 7.8, 7.9.
6. 7.11 y la versión completa de 7.10 — después del plan 4, porque necesitan el editor y los banners.

## Qué te toca a vos

- Definir D7.1: es el corazón de lo que vendés.
- Aplicar 2 migraciones (7.3, 7.5).
- Conseguir o aprobar las fotos de la demo.
- Crear una segunda cuenta de prueba para el equipo.

## Depende de

- Plan 1 (seguridad), plan 2 (correo real para invitaciones y avisos), plan 4 (editor, para la demo y las capturas).

## Fuera de este plan

- Cobro con tarjeta o pasarela.
- Facturación legal electrónica.
- Programa de referidos.
