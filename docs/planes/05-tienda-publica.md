# Plan 5 — Tienda pública

**Objetivo:** que lo que ve el cliente final sea correcto, rápido, medible y sin callejones sin salida.

**Cierra:** F1, F4, F6, F8–F18. El diseño de la home (F5, F7) está en el plan 4; el checkout (F2, F3) en el plan 3.

**Tamaño total:** 7–9 días.

Tamaños: **S** horas · **M** 1–2 días · **L** 3–5 días.

---

## Decisiones tuyas

| # | Decisión | Mi recomendación |
|---|---|---|
| D5.1 | Producto sin precio o con "precio visible" apagado | Mostrar "Consultar precio" y un botón "Consultar por WhatsApp", sin carrito. |
| D5.2 | Links de ayuda del footer | Páginas editables por el comerciante (Envíos, Cambios y devoluciones, Preguntas frecuentes). Las que deje vacías no aparecen. |
| D5.3 | Botón "Guardar" (favoritos) e ícono de usuario | Quitarlos. No hay cuentas de cliente final, y sin eso no tienen sentido. |
| D5.4 | Eventos de medición | Los 4 estándar: ver producto, agregar al carrito, iniciar pedido y pedido enviado. Para Meta y para Google. |

---

## Tareas

### 5.1 Precio visible y precio 0 (F1, D5.1) — S

- **Código:** `minimal/ProductCard.tsx`, `MinimalCatalogProductCard.tsx`, `MinimalProductDetailClient.tsx`: respetan "precio visible" y tratan el precio 0 según D5.1. Un helper único decide qué se muestra.
- **Verificar:** el producto que hoy sale "0 Gs" muestra "Consultar precio" y no se puede agregar al carrito.

### 5.2 Precio "desde" y precio tachado (F11, F18) — M

- **Código:** helper compartido que calcula el mínimo entre variantes al leer (decisión ya tomada: no se guarda en una columna). Las consultas de home y catálogo traen el precio de las variantes. La ficha muestra el precio tachado y el porcentaje de descuento.
- **Verificar:** producto con variantes a 100.000 y 150.000 → "Desde 100.000 Gs" en tarjeta; al elegir variante, su precio.

### 5.3 Píxeles que miden (F4, D5.4) — M

- **Código:** `next.config.ts`: la política de seguridad permite los envíos a Meta y Google **solo en las páginas de tienda**. `lib/tracking.ts` con los 4 eventos, llamados desde la ficha, el carrito, el checkout y la pantalla de éxito. Aplicaciones deja de prometer lo que no hace y confirma al guardar.
- **Verificar:** con un píxel de prueba, ver en la pestaña de red que el envío sale y no queda bloqueado. Idealmente, verlo llegar en el administrador de eventos de Meta.

### 5.4 Tienda con caché (F6) — M

- **Código:** las páginas de tienda leen con un cliente público sin sesión (`lib/supabase/public.ts`), lo que permite guardarlas en caché. Cada guardado desde el panel (producto, categoría, diseño, ajustes) refresca las páginas de esa tienda al instante.
- **Efecto:** la tienda carga más rápido y el comerciante ve sus cambios enseguida.
- **Verificar:** segunda carga con cabecera de caché y tiempo menor a los 1,2 s actuales. Cambiar un precio y verlo en la tienda sin esperar.

### 5.5 Páginas de información (F8, D5.2) — M

- **Migración:** tabla `store_pages` (tienda, tipo, título, contenido).
- **Código:** editor simple en "Datos de la tienda"; ruta `store/[slug]/info/[pagina]`; el footer lista solo las que tienen contenido.

### 5.6 Limpieza de callejones (F9, F17, D5.3) — S

- Quitar "Guardar" y el ícono de usuario. Las variantes desactivadas no se pueden elegir. "Compartir" usa el menú nativo del celular.

### 5.7 Buscadores y redes (F14) — S

- **Código:** `sitemap.ts` y `robots.ts` generados por tienda; imagen para compartir: logo o primera foto de producto, con un respaldo que exista.
- **Verificar:** pegar un link de producto en WhatsApp y ver la vista previa con foto.

### 5.8 "No encontrado" con marca (F15) — S

- Página propia para tienda inexistente, producto inexistente y tienda suspendida, con link de vuelta.

### 5.9 Imágenes livianas (F16) — S

- Las miniaturas piden el tamaño que muestran. Revisar que todas las fotos de la tienda pasen por la optimización.

### 5.10 Estados vacíos y catálogo (F5 residual) — S

- Tienda sin productos, categoría vacía, búsqueda sin resultados: mensajes y acciones claras. Revisar filtros y orden del catálogo en celular.

---

## Orden

1. 5.1, 5.6 — correcciones visibles y chicas.
2. 5.4 — base para que todo lo demás se vea al instante.
3. 5.2, 5.3.
4. 5.5, 5.7, 5.8.
5. 5.9, 5.10.

## Qué te toca a vos

- Aplicar 1 migración (5.5).
- Darme un ID de píxel de prueba, o crear uno, para verificar 5.3.
- Todo lo que cambia la tienda se te muestra antes de publicar: son las páginas que ven tus clientes y los de tus comerciantes.

## Depende de

- Plan 1, tarea 1.9 (columnas explícitas): 5.4 toca los mismos archivos; conviene hacerlas seguidas.

## Fuera de este plan

- Cuentas de cliente final y favoritos.
- Reseñas de productos.
- Otros idiomas.
