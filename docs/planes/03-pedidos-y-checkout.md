# Plan 3 — Pedidos y checkout

**Objetivo:** que el pedido llegue siempre, que el comerciante lo pueda encontrar y seguir, y que los números del panel sean confiables.

**Cierra:** V1–V13, F2, F3, F10, F12, F13.

**Tamaño total:** 8–11 días.

Tamaños: **S** horas · **M** 1–2 días · **L** 3–5 días.

---

## Decisiones tuyas

| # | Decisión | Mi recomendación |
|---|---|---|
| D3.1 | Número de pedido | Correlativo por tienda (`#1001`, `#1002`…). Es lo que el comerciante dicta por teléfono. La alternativa barata es unificar el código de 8 letras que ya usa el panel. |
| D3.2 | Estados del pedido | Los 5 actuales (Nuevo, Confirmado, En proceso, Entregado, Cancelado). La base ya admite "En camino" y "Completado"; sumaría solo "En camino". |
| D3.3 | ¿Qué cuenta como venta? | Tu duda (15/11): que cuente recién cuando se entrega. **Decidido: dos cifras.** "Ventas" = pedidos entregados, que es plata segura. "En curso" = pedidos sin entregar ni cancelar. Contar solo entregados tiene un riesgo: el comerciante que no actualiza los estados vería 0 ventas. Con las dos cifras a la vista, ese caso se nota y no parece un error. La misma regla en Inicio, Pedidos y Clientes. |
| D3.4 | Costo de envío | **Decidido (15/11): se coordina por WhatsApp.** No se calcula ni se suma al total. El checkout y el mensaje lo dicen claramente. |
| D3.5 | Avisos al cliente por cambio de estado | Botón que abre WhatsApp con el mensaje ya escrito según el estado. El envío automático necesita la API de WhatsApp Business y queda para después. |
| D3.6 | Clientes repetidos | Unificarlos por teléfono en una migración. Antes te muestro la lista de los que se van a fusionar. Sobre tu idea de autocompletar (15/11), ver la tarea 3.15. |

---

## Tareas

### 3.1 Buscador de pedidos (V1) — S

- **Código:** `dashboard/orders/page.tsx:108`: buscar por nombre, teléfono y número de pedido. Texto limpiado con el helper de 1.10.
- **Verificar:** buscar "romina" devuelve los pedidos que hoy no aparecen.

### 3.2 Un solo número de pedido (V2) — M

- **Migración:** columna `order_number` con contador por tienda, asignado dentro de `place_order`. Se numeran los pedidos existentes por fecha.
- **Código:** helper `formatOrderNumber()` usado en el panel, el mensaje de WhatsApp (`utils.ts:81`), el aviso en pantalla, el correo, la exportación y el seguimiento.
- **Verificar:** hacer un pedido en la tienda de prueba; el número coincide en WhatsApp, panel y correo.

### 3.3 Teléfonos normalizados y clientes unificados (V4, V5, D3.6) — M

- **Migración:** función que deja todo teléfono en formato internacional. `place_order` la usa. Se corrigen los existentes y se fusionan los clientes repetidos, pasando sus pedidos al que queda.
- **Código:** checkout y pedido manual envían prefijo y número por separado. El link "escribir al cliente" usa el teléfono normalizado.
- **Verificar:** tu tienda pasa de 3 clientes a los que realmente son. Un pedido nuevo desde la tienda y uno manual con el mismo número quedan en el mismo cliente.

### 3.4 Cambio de estado con historial y devolución de stock (V3) — M

- **Migración:** `update_order_status` (ya existe desde la migración 009 y no se usa) se amplía: al cancelar devuelve el stock de cada ítem y descuenta el uso del cupón; al reactivar un cancelado vuelve a descontar si hay stock.
- **Código:** `OrderStatusChanger.tsx` deja de escribir directo y llama a esa función. El detalle del pedido muestra el historial (quién y cuándo). Cancelar pide confirmación y un motivo opcional.
- **Verificar:** en la tienda de prueba, pedir 2 unidades, cancelar, y ver que el stock vuelve.

### 3.5 Números que coinciden (V6, V7) — M

- **Migración:** función `get_store_sales_stats(tienda, desde, hasta)` que calcula en la base las dos cifras de D3.3 (ventas entregadas y pedidos en curso), la cantidad de pedidos y los pendientes.
- **Código:** Inicio, Pedidos y Clientes la usan. Desaparece la suma hecha en el servidor con tope de 1.000 filas.
- **Verificar:** sumar a mano los pedidos de tu tienda y comparar las tres pantallas.

### 3.6 WhatsApp que abre siempre (F2) — S

- **Código:** `useCheckoutLogic.ts:176`: en vez de abrir una ventana después de la espera, se navega a WhatsApp al terminar. La pantalla "Pedido enviado" muestra el número de pedido y un botón "Abrir WhatsApp".
- **Vos:** probarlo en un iPhone. Es el único punto que no puedo verificar yo.

### 3.7 Checkout en celular (F3) — S

- **Código:** `MinimalCheckoutPageClient.tsx`: en celular, el resumen plegable arriba; cupón y total antes del botón; el botón fijo abajo con el total a la vista.
- **Te aviso qué mirar** antes de publicar.

### 3.8 Carrito verificado (F10) — S

- **Código:** al abrir el checkout se vuelven a pedir precios y stock. Si algo cambió, se avisa y se actualiza antes de confirmar. Con la tarea 1.3 el precio cobrado ya es siempre el real; esto evita la sorpresa.
- **Verificar:** agregar al carrito, cambiar el precio desde el panel, ir al checkout.

### 3.9 Envío a coordinar, dicho con claridad (F12, D3.4) — S

- Sin migración. El costo no se calcula.
- **Código:** en el checkout, junto al total: "El costo de envío se coordina por WhatsApp". La misma línea en el mensaje de WhatsApp y en el detalle del pedido. Así el cliente no cree que el total incluye el envío.
- **Verificar:** hacer un pedido con Delivery y leer el texto en los tres lugares.

### 3.10 Seguimiento del pedido para el cliente (F13) — M

- **Código:** `store/[slug]/pedido/[token]/page.tsx`, usando la función que ya existe en la base. El link va en el mensaje de WhatsApp y en la pantalla de éxito.
- **Verificar:** abrir el link sin sesión; cambiar el estado desde el panel y recargar.

### 3.11 Pedido manual completo (V8) — M

- **Código:** `ManualOrderForm.tsx`: método de pago y envío, cupón o descuento manual, etiqueta de variante legible ("Rojo / M"), y autocompletado desde los clientes existentes: al escribir nombre o teléfono se ofrece el cliente y se completan sus datos (ver 3.15).

### 3.12 Cupones completos (V9) — S

- **Código:** `CouponsManager.tsx`: fecha de vencimiento, tope de 100 % en porcentaje, eliminar (o archivar si ya se usó), y cuántas veces se usó.

### 3.13 Ficha de cliente y exportación (V10, V11) — M

- **Código:** `dashboard/customers/[id]/page.tsx` con datos, pedidos, total gastado y notas. La exportación de pedidos incluye los productos.

### 3.14 Avisos de pedido nuevo (V12, V13) — M

- **Código:** la campana del encabezado muestra los pedidos nuevos sin ver, con contador real; sonido opcional. El mensaje al cliente desde el pedido cambia según el estado (D3.5).

### 3.15 El checkout recuerda al cliente (D3.6) — S

Tu idea era que, si alguien ya compró, el formulario se complete solo al escribir su primer dato. Decidido (15/11):

- **En la tienda pública:** el checkout guarda los datos **en el propio celular o computadora** del cliente. La próxima vez que entra desde el mismo dispositivo, el formulario ya viene completo. Cubre el caso real: quien vuelve a comprar casi siempre lo hace desde su celular.
- **Lo que no conviene hacer:** buscar en la base por teléfono y completar nombre y dirección. Cualquiera que escriba el número de otra persona vería sus datos. Es una fuga de información de los clientes de tus comerciantes.
- **En el pedido manual** (lo usa el comerciante, con sesión): ahí sí, al escribir nombre o teléfono se ofrece el cliente existente y se completa todo. Va en la tarea 3.11.
- **Verificar:** hacer un pedido, volver al checkout desde el mismo navegador y ver el formulario completo; abrirlo en otro navegador y verlo vacío.

---

## Orden

1. 3.1, 3.6, 3.7 — chicos y de alto impacto.
2. 3.2 y 3.3 — tocan la misma función; se hacen juntos.
3. 3.4, 3.5.
4. 3.9, 3.8, 3.15.
5. 3.10, 3.11, 3.12.
6. 3.13, 3.14.

## Qué te toca a vos

- Aplicar las migraciones.
- Revisar la lista de clientes a fusionar antes de aplicarla.
- Probar el checkout en un iPhone.

## Depende de

- Plan 1, tareas 1.3 y 1.4 (función `place_order` y acción de servidor).

## Fuera de este plan

- Cobro online (Bancard, Pagopar) → después de los primeros clientes.
- WhatsApp automático por API.
- Costo de envío calculado (por método, zona o peso): se coordina por WhatsApp (D3.4).
