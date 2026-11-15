# Impels Commerce — evaluación y plan de implementación

Fecha: 14 de noviembre de 2026. Rama revisada: `dashboard/categorias-inventario`.

> **Ampliado por `auditoria-completa-2026-11.md`**, que es el documento vigente. Dos correcciones a lo que dice este archivo:
> - **A2 (vista previa):** además de no mostrar los cambios sin guardar, directamente no carga: la app bloquea que sus páginas se muestren dentro de un marco.
> - **C7 (equipo):** el problema es anterior: invitar colaboradores no funciona, así que hoy no puede haber miembros.

## Cómo se hizo esta evaluación

- Leí el código de: panel "Mi Tienda" completo (hub, Apariencia, Inicio, Secciones, Ventas y contacto), la tienda pública con la plantilla Minimal (layout, header, hero, home, footer), el checkout y su función de base de datos, los emails, Plan, Aplicaciones, Inicio del panel y la navegación.
- Abrí la tienda pública (`/store/venecia`) en local y el panel en producción con tu sesión, solo mirando, sin guardar nada.
- **No revisé a fondo:** formulario de producto, Pedidos, Clientes, Cupones, Equipo ni el panel superadmin. No hice un pedido de prueba de punta a punta ni miré el panel en celular. Lo que digo de esas partes sale de búsquedas en el código, no de usarlas.

## Resumen

El motor está: productos con variantes, inventario, pedidos por WhatsApp, cupones, clientes, aislamiento entre tiendas. Lo que falla es la capa que el comerciante usa para **armar su tienda** y lo que el cliente final **ve**. Tu sensación de "feo, desordenado y no tan funcional" tiene causa concreta: varias pantallas de "Mi Tienda" guardan datos que la tienda nunca muestra, y la vista previa está rota.

Sí se pueden agregar banners y vista previa real. Parte de la base de datos ya está preparada (hay campos de banner sin usar); falta la subida de imágenes, que la tienda los dibuje y un editor ordenado.

Antes de ofrecerlo hay un grupo chico de bloqueantes que no son de estética (Fase 0).

---

## Diagnóstico

### A. "Mi Tienda" / Apariencia

| # | Qué pasa | Evidencia |
|---|---|---|
| A1 | **La vista previa no queda al lado del formulario: cae al fondo de la página.** La clase `xl:grid-cols-[1fr,360px]` no es válida en Tailwind 4 (va con guion bajo, no coma). | Medido en producción a 1366 px de ancho: la grilla tiene una sola columna de 1044 px. `StoreStudioSubpageShell.tsx:36`, `store/page.tsx:205` |
| A2 | **La vista previa no muestra lo que estás editando.** Es un iframe de la tienda ya publicada: no refleja cambios sin guardar, y la tienda se cachea 60 s, así que tampoco al instante después de guardar. Además dice "Preview desktop" en una columna de 360 px. | `StoreStudioPreview.tsx`, `store/[slug]/page.tsx:7` |
| A3 | **"Secciones" no hace nada.** Guarda orden y visibilidad, pero la tienda nunca lee esa tabla: la home siempre dibuja lo mismo en el mismo orden. | `store_sections_visibility` solo aparece en el panel; `MinimalHomePage.tsx` tiene el orden fijo |
| A4 | **El banner promocional no se muestra.** Se guardan título, subtítulo, botón y link, pero ningún componente de la tienda los usa. Tampoco hay dónde subir la imagen. | `promo_banner_*` no aparece en `src/components/storefront` |
| A5 | **La portada no puede completarse.** El hub pide una imagen de portada que no se puede subir en ningún lado, así que el progreso queda clavado. | En tu tienda dice "4 de 5 · 80 %". `store/page.tsx:51` |
| A6 | **No se puede subir logo ni favicon.** El encabezado de la tienda muestra el nombre en texto. La única subida de imágenes de toda la app es la de productos. | `supabase.storage` solo en `ProductForm.tsx` |
| A7 | **El color principal casi no se nota en Minimal.** Hero, encabezado y botones son negro fijo; el color solo llega a catálogo y checkout. | `Hero.tsx`, `Header.tsx` no usan `primary_color` |
| A8 | **Los textos del footer no se aplican**: el layout de la tienda no le pasa esos datos al footer. | `store/[slug]/layout.tsx:118` no pasa `branding` |
| A9 | **Dos de las tres plantillas son "Próximamente"** y ocupan dos tercios de la pantalla de Apariencia. | `ThemeManager.tsx:12` |
| A10 | **Desorden:** 5 subpantallas, 6 botones "Guardar" distintos, una tarjeta explicativa arriba de cada una, y restos del azul viejo (anillo de progreso, sombras) en un panel que ahora es verde. Textos sin tilde ("Titulo", "Categorias", "Asi se vera"). | `ThemeManager.tsx` (5 azules), `store/page.tsx:178` |

### B. Tienda pública (lo que ve el cliente final)

| # | Qué pasa | Evidencia |
|---|---|---|
| B1 | Portada solo de texto: nombre, una frase y un botón negro. Sin imagen, sin banners, sin logo. Todas las tiendas se van a ver iguales. | `Hero.tsx` |
| B2 | Links muertos en el footer: Envíos, Devoluciones y Preguntas Frecuentes van a `#`. "Categorías" y "Productos" llevan al mismo lugar. | `Footer.tsx:65-76` |
| B3 | El ícono de usuario del encabezado no hace nada. | `Header.tsx:109` |
| B4 | Precio "desde" con variantes: pendiente ya acordado. | memoria de pendientes |
| B5 | No encontré costo de envío: se elige el método pero no suma al total. | sin `shipping_cost` en el código |
| B6 | No hay página para que el cliente siga su pedido, aunque la base ya guarda un `tracking_token`. | no aparece en `src` |
| B7 | Aplicaciones promete eventos de Meta "AddToCart, Purchase" automáticos; solo se dispara `PageView`. Los IDs se insertan en un script sin validar formato. | `apps/page.tsx:77`, `layout.tsx:90,111` |
| B8 | Sin sitemap ni robots; la imagen para compartir por WhatsApp es el logo (que no se puede subir) o un `og-fallback.png` que no está en `public/`. | `layout.tsx:25` |

### C. Bloqueantes para ofrecerlo (no son de estética)

| # | Qué pasa | Por qué importa |
|---|---|---|
| C1 | **"¿Olvidaste tu contraseña?" lleva a una página que no existe** (`/forgot-password`). | Un comerciante que olvida la clave queda afuera. |
| C2 | **Los emails salen desde la dirección de prueba de Resend** (`onboarding@resend.dev`). Esa dirección solo entrega al dueño de la cuenta de Resend. | Los comerciantes no van a recibir el aviso de pedido nuevo ni la bienvenida. Hay que verificar `impelspy.com` en Resend. |
| C3 | **El aviso de pedido es una función abierta**: cualquiera puede llamarla con cualquier destinatario y un nombre con HTML. | Se puede usar para mandar correo no deseado a tu nombre. `src/lib/events.ts:56` |
| C4 | **El checkout confía en los precios que manda el navegador.** La función valida stock y cupón, pero toma precio unitario, subtotal y total tal como llegan. | Alguien puede crear un pedido con el precio que quiera. Como el cobro es por WhatsApp el comerciante lo vería, pero ensucia sus ventas y métricas. `008_coupons.sql:176` |
| C5 | **Dominio y contacto:** hay 3 emails de soporte distintos (`impelscommerce.com`, `impels.com`) y ninguno es el real; registro y onboarding muestran `impels-platform.vercel.app` escrito a mano. | Se ve poco serio y Google ya rechazó la marca por esto. |
| C6 | **La página de Plan promete cosas que no existen**: "Todos los templates", "Analytics avanzados", "Soporte prioritario". El Pro se activa a mano. | Es lo primero que lee quien va a pagar. |
| C7 | **Miembros de equipo:** 17 pantallas buscan la tienda por dueño. Un invitado entra al panel pero la mayoría de las páginas lo mandan a crear una tienda. | Deducido del código, no probado con una cuenta invitada. Si es así, "Equipo" no sirve. |
| C8 | **La tienda de muestra está vacía:** "Geko" con "producto 25", 0 Gs, sin imágenes. | No hay nada lindo para mostrarle a un interesado. |

### D. Panel en general

- Navegación: "Aplicaciones" (píxeles) está dentro de "Ventas"; en Inicio los accesos se llaman "Diseño" y "General" y en el menú "Apariencia" e "Identidad".
- Inicio no tiene gráfico de ventas (el componente `StatChart` existe).
- No hay pruebas automáticas ni monitoreo de errores.

---

## Plan de implementación

Tamaños: **S** = horas, **M** = 1–2 días, **L** = 3–5 días de trabajo conmigo.

### Fase 0 — Bloqueantes para poder ofrecerlo

| Tarea | Tamaño | Notas |
|---|---|---|
| 0.1 Recuperar contraseña (pedir link + pantalla de nueva clave) | S | C1 |
| 0.2 Emails reales: verificar `impelspy.com` en Resend, cambiar remitente, mover el aviso de pedido al servidor con validación | M | C2, C3. La verificación del dominio la hacés vos en Resend y GoDaddy |
| 0.3 Checkout: que la base calcule precios y total | M | C4. Va como migración para que la apliques vos |
| 0.4 Un solo email de soporte y URLs desde variable de entorno | S | C5. La migración completa de dominio sigue siendo sesión aparte |
| 0.5 Página de Plan: listar solo lo que existe | S | C6. Decidir qué incluye Pro |
| 0.6 Probar y arreglar el acceso de miembros de equipo | M | C7 |
| 0.7 Tienda pública: sacar links muertos e ícono sin acción | S | B2, B3 |

### Fase 1 — Editor de tienda con banners y vista previa en vivo

Reemplaza las 5 subpantallas por **una sola pantalla a dos columnas**:

- **Izquierda:** panel con secciones plegables — Marca · Colores y estilo · Portada y banners · Bloques de la home · Footer y redes.
- **Derecha:** vista previa que se actualiza mientras escribís, con botón celular / escritorio.
- **Un solo "Guardar"** y un "Descartar", con aviso de cambios sin guardar.

| Tarea | Tamaño | Notas |
|---|---|---|
| 1.1 Arreglar la grilla de la vista previa | S | A1. Mejora inmediata, se puede hacer antes que todo |
| 1.2 Subida de imágenes de tienda (logo, favicon, banners) | M | A6. Bucket de storage + migración |
| 1.3 Que la tienda respete orden y visibilidad de bloques | M | A3 |
| 1.4 Bloques nuevos en la tienda (lista abajo) | L | A4, A5, B1 |
| 1.5 Vista previa en vivo sin guardar | M | A2. La tienda en modo borrador recibe los cambios del editor |
| 1.6 Editor unificado a dos columnas | L | A10 |
| 1.7 Color principal aplicado a toda la plantilla; ocultar plantillas no disponibles | S | A7, A9 |
| 1.8 Limpieza: azules viejos, tildes, textos del footer | S | A8, A10 |

**Bloques que se pueden agregar:**

1. **Barra de anuncio** arriba de todo ("Envío gratis desde 200.000 Gs"), con link opcional.
2. **Portada con imagen o carrusel de banners**: imagen para escritorio y para celular, título, botón y destino.
3. **Banner promocional** a mitad de página (los campos ya existen).
4. **Barra de beneficios** (envíos, pagos, cambios) — el campo ya existe, no tiene pantalla.
5. **Categorías destacadas con imagen.**
6. **Productos destacados / novedades** con título editable (hoy dice "Nueva Colección" fijo).
7. **Botón flotante de WhatsApp.**
8. **Logo en el encabezado y favicon.**
9. Estilo: 2–3 pares de tipografía y forma de botones (redondo / recto).

### Fase 2 — Que la tienda venda mejor

| Tarea | Tamaño |
|---|---|
| 2.1 Precio "desde" con variantes y precio tachado con % de descuento | M |
| 2.2 Costo de envío por método, sumado al total | M |
| 2.3 Página de seguimiento del pedido para el cliente | M |
| 2.4 Páginas de información editables (envíos, cambios, preguntas frecuentes) | M |
| 2.5 Eventos de Meta y Google (agregar al carrito, compra) y validación de IDs | S |
| 2.6 Compartir por WhatsApp con imagen del producto; sitemap y robots | S |

### Fase 3 — Orden del panel y presentación comercial

| Tarea | Tamaño |
|---|---|
| 3.1 Reordenar el menú y unificar nombres | S |
| 3.2 Inicio con gráfico de ventas y pendientes del día | M |
| 3.3 Tienda de demostración con productos y fotos reales | S |
| 3.4 Revisar panel en celular | M |
| 3.5 Landing: planes y capturas actualizadas | M |

### Fase 4 — Después de los primeros clientes

Cobro online (Bancard / Pagopar), cobro automático del plan Pro, dominio propio por tienda, segunda plantilla, monitoreo de errores y pruebas automáticas del checkout.

---

## Orden recomendado

1. **1.1** (arreglo de la grilla: se ve el mismo día).
2. **Fase 0 completa.** Sin esto no conviene sumar comerciantes.
3. **Fase 1.** Es lo que cambia cómo se percibe el producto.
4. **3.3** (tienda demo) apenas existan los banners.
5. Fases 2 y 3 según lo que pidan los primeros clientes.
