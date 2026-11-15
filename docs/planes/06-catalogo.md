# Plan 6 — Catálogo: productos, categorías, inventario

**Objetivo:** que guardar un producto nunca rompa nada, y que cargar un catálogo grande no sea un trabajo manual.

**Cierra:** P1–P9. El límite de productos en la base (S7) está en el plan 1.

**Tamaño total:** 8–10 días.

Tamaños: **S** horas · **M** 1–2 días · **L** 3–5 días.

---

## Decisiones tuyas

| # | Decisión | Mi recomendación |
|---|---|---|
| D6.1 | ¿El stock se edita en la ficha del producto? | Sí, pero como **ajuste**: la ficha manda "sumar 5" o "dejar en 12 a partir de lo que hay ahora", no pisa a ciegas. Así un pedido que entra mientras editás no se pierde. |
| D6.2 | Importación de productos | Planilla con columnas fijas y archivo de ejemplo para descargar. Sin variantes en la primera versión. |
| D6.3 | "Opciones SEO avanzadas" | Sumar título y descripción para buscadores, que es lo que el nombre promete. |
| D6.4 | Producto duplicado | Se crea **oculto**, para revisarlo antes de publicar. |

---

## Tareas

### 6.1 Guardado seguro del producto (P1, P4) — L

- **Migración:** función `save_product` que guarda todo en una sola operación: si algo falla, no cambia nada. Compara variantes en vez de borrarlas y recrearlas, así **conservan su identificador** y los carritos no se rompen. El stock se aplica según D6.1. Al apagar "tiene variantes" se limpian las viejas.
- **Código:** `ProductForm.tsx:275-462` pasa a llamar esa función. Las imágenes se suben antes; si el guardado falla, se borran las recién subidas.
- **Verificar:** editar un producto con variantes y comprobar en la base que los identificadores no cambiaron. Dejar la ficha abierta, hacer un pedido, guardar: el stock refleja el pedido.

### 6.2 Duplicar bien (P2, D6.4) — S

- **Migración:** función `duplicate_product` que copia opciones y variantes, con stock en 0 y oculto.
- **Código:** `ProductsActions.tsx:108`.
- **Verificar:** duplicar un producto con variantes y abrir la copia.

### 6.3 Imágenes controladas (P3) — M

- **Código:** usa el componente `ImageUpload` del plan 4: valida tipo y peso, achica a 1.600 px y convierte antes de subir, límite de 8 fotos, ordenar arrastrando, texto alternativo.
- Al quitar una foto o borrar un producto, se borra el archivo.
- **Script único:** listar los archivos huérfanos actuales para que decidas si se borran.
- **Verificar:** subir una foto de 8 MB del celular y ver que queda en pocos cientos de KB.

### 6.4 Formulario de producto por dentro — M

- El archivo tiene 1.317 líneas. Se parte en secciones (datos, imágenes, precio y stock, variantes, organización) sin cambiar lo que se ve. Hace más segura cualquier modificación posterior.
- Mensajes de error específicos en vez de "Error al guardar el producto".
- Título y descripción para buscadores (D6.3) — requiere una migración chica.

### 6.5 Imagen de categoría (P7) — S

- **Código:** `CategoriesManager.tsx`: subir imagen (la columna ya existe). La usa el bloque de categorías del plan 4.

### 6.6 Acciones masivas en Productos (P6) — M

- **Código:** selección múltiple en `dashboard/products/page.tsx`: ocultar o mostrar, cambiar categoría, destacar, eliminar con confirmación. Mismo patrón que ya tiene Inventario.

### 6.7 Importar y exportar (P5, D6.2) — L

- **Exportar:** todos los productos, no solo la página actual, con variantes.
- **Importar:** subir la planilla, ver una vista previa con errores marcados por fila, confirmar. Respeta el límite del plan.
- **Verificar:** importar 50 productos de ejemplo en la tienda de prueba.

### 6.8 Revisión de Categorías e Inventario — M

- Es la parte que la auditoría no cubrió por dentro. Leer los dos componentes (1.900 líneas), probarlos en la app y sumar lo que aparezca a este plan.

### 6.9 Constantes del plan (P9) — S

- Un solo lugar para los límites, compartido con las tareas 1.8 y 7.2.

---

## Orden

1. 6.1 — el de más riesgo y más valor.
2. 6.2, 6.3.
3. 6.8 — antes de seguir, para no planificar a ciegas.
4. 6.5, 6.6.
5. 6.4, 6.7.

## Qué te toca a vos

- Aplicar 3 migraciones (6.1, 6.2, 6.4).
- Decidir qué hacer con los archivos huérfanos.
- Probar la carga de un producto real con fotos desde tu celular.

## Depende de

- Plan 4, tarea 4.5 (componente de subida de imágenes). Si este plan va antes, el componente se construye acá.

## Fuera de este plan

- Variantes en la importación.
- Código de barras, costo y margen.
- Historial de movimientos de stock.
