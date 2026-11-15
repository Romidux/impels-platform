# Plan 4 — Editor de tienda: banners y vista previa en vivo

**Objetivo:** reemplazar las 5 pantallas de "Mi Tienda" por un editor único donde el comerciante arma su tienda viendo el resultado mientras edita, con logo, banners y bloques que la tienda realmente muestra.

**Cierra:** T1–T11, F5, F7. Es lo que más cambia cómo se percibe el producto.

**Tamaño total:** 14–18 días. Tiene una primera etapa de 1 día que ya se nota.

Tamaños: **S** horas · **M** 1–2 días · **L** 3–5 días.

---

## Decisiones tuyas

| # | Decisión | Mi recomendación |
|---|---|---|
| D4.1 | ¿Una plantilla o varias? | **Una sola base (Minimal) con opciones de estilo**: color, tipografía, forma de botones. Los bloques nuevos habría que construirlos una vez por plantilla; con dos, todo cuesta el doble. Hoy hay 4 tiendas en Minimal y 3 en Modern, todas con el azul por defecto. Las 3 de Modern pasarían a la base nueva conservando su color. **Decidido (15/11):** una base con opciones de estilo, y otras plantillas más adelante. Para que eso sea barato después, el diseño guarda qué plantilla usa y los bloques se escriben separados de la estructura general. |
| D4.2 | ¿Guardar publica al instante, o hay borrador? | Un solo botón "Guardar y publicar" más "Descartar". La vista previa ya muestra el cambio antes de guardar, así que el borrador agrega complejidad sin mucho beneficio. |
| D4.3 | Cantidad de banners en la portada | Hasta 5, con pase automático. Con 1 queda fijo. |
| D4.4 | ¿Qué bloques entran en la primera versión? | Los 8 de la lista de abajo. Texto libre y botón flotante de WhatsApp son los más baratos; el carrusel, el más caro. |
| D4.5 | Color por defecto de una tienda nueva | Negro neutro en vez del azul actual. Obliga menos y combina con cualquier logo. |

---

## Cómo va a quedar

**Una pantalla, dos columnas.**

- **Izquierda — panel de edición**, con secciones plegables:
  1. **Marca:** logo, favicon, nombre visible.
  2. **Estilo:** color principal, tipografía, forma de botones, formato de las fotos de producto.
  3. **Barra de anuncio:** texto, link, activar o no.
  4. **Portada:** banners con imagen para escritorio y para celular, título, botón y destino.
  5. **Bloques de la home:** lista para arrastrar, cada uno con su interruptor y su configuración.
  6. **Footer y redes.**
- **Derecha — vista previa en vivo**, con botón celular / escritorio. Cambia mientras escribís, sin guardar.
- **Arriba:** "Guardar y publicar", "Descartar" y "Ver tienda". Aviso si salís con cambios sin guardar.
- **En celular:** dos pestañas, "Editar" y "Ver".

"Mi Tienda" en el menú queda con dos entradas: **Diseño** (este editor) y **Datos de la tienda** (nombre, WhatsApp, pagos, envíos).

**Bloques de la primera versión**

| Bloque | Qué configura |
|---|---|
| Barra de anuncio | Texto, link, color |
| Portada | 1 a 5 banners |
| Categorías | Tira de nombres o grilla con imagen |
| Productos destacados | Título, cantidad |
| Novedades | Título, cantidad (hoy dice "Nueva Colección" fijo) |
| Banner promocional | Imagen, título, texto, botón, imagen a la izquierda o derecha |
| Beneficios | Hasta 4 (envíos, pagos, cambios…) |
| Texto libre | Título y párrafo ("Sobre nosotros") |

Más un interruptor global de **botón flotante de WhatsApp**.

---

## Tareas

### Etapa A — Arreglos inmediatos (1 día)

**4.1 Que la vista previa cargue (T1, T3) — S**
- `next.config.ts`: las páginas de tienda permiten mostrarse dentro de un marco **solo del mismo sitio**; el resto sigue bloqueado.
- `StoreStudioSubpageShell.tsx:36` y `store/page.tsx:205`: clase de la grilla corregida.
- **Verificar:** medir en el navegador que la grilla tenga 2 columnas y que el marco tenga contenido. Otra web no debe poder enmarcar la tienda.
- **Estado (15/11): hecho en la rama `tienda/vista-previa`, sin publicar.** Se sumaron tres cosas chicas del mismo arreglo:
  - La vista previa **se recarga sola al guardar** (antes había que recargar la página).
  - Se intentó que el marco oculto no cargue la tienda (`loading="lazy"`), pero medido en Chrome se carga igual: sigue cargándose dos veces. Se resuelve de verdad con el editor nuevo (4.9), que tiene un solo marco.
  - La etiqueta decía "Preview desktop" sobre una columna de 360 px; ahora dice "Vista en celular".
  - De paso se corrigió la misma clase rota en 6 grillas del superadmin (hallazgo X6).

**4.2 Tiendas nuevas con la plantilla correcta (T2) — S**
- **Migración:** valor por defecto y función de alta pasan a Minimal y al color de D4.5.
- `ThemeManager.tsx`: se ocultan las plantillas no disponibles.

**4.3 Título y favicon propios de cada tienda (F7) — S**
- `store/[slug]/layout.tsx`: el título deja de llevar "| Impels Commerce".
- **Estado (15/11): el título está hecho** en la misma rama. El favicon propio espera a la tarea 4.5, porque todavía no hay dónde subirlo.

### Etapa B — Cimientos (4–5 días)

**4.4 Modelo de datos del diseño — M**
- **Migración:** tabla `store_design`, una fila por tienda, con el diseño completo como un documento validado: marca, estilo, anuncio, portada, lista ordenada de bloques, footer. Se llena a partir de lo que ya existe (título y subtítulo de portada, banner promocional, orden de secciones, beneficios, textos del footer). Las columnas viejas no se borran hasta el final.
- **Código:** `lib/design/schema.ts` con la validación y los valores por defecto.

**4.5 Subida de imágenes de tienda (T6) — M**
- **Migración:** espacio de almacenamiento `store-assets`, aislado por tienda igual que las fotos de producto.
- **Código:** componente `ImageUpload` que achica y convierte antes de subir (compartido con el plan 6). Tamaños guía: portada 1920×800 en escritorio y 900×1100 en celular; logo hasta 400 px de alto.

**4.6 La tienda dibuja el diseño (T4, T5, T7, T8, F5) — L**
- `components/storefront/blocks/`: un componente por bloque.
- `MinimalHomePage.tsx` recorre la lista de bloques en vez de tener el orden fijo.
- `Header.tsx` muestra el logo. El color principal llega a toda la tienda como variable de estilo, con texto blanco o negro según contraste. `Footer.tsx` recibe sus textos.
- **Verificar:** con el diseño migrado, tu tienda se ve igual que hoy. Recién después se agregan bloques.

### Etapa C — El editor (6–8 días)

**4.7 Maqueta para que apruebes — S**
- Antes de construir, te muestro una maqueta navegable del editor para definir disposición y nombres.

**4.8 Vista previa en vivo (T11) — M**
- La tienda, abierta en modo vista previa, escucha los cambios que le manda el editor y se redibuja sin guardar. Solo acepta mensajes del mismo sitio.
- Botón celular / escritorio que cambia el ancho real del marco.
- **Verificar:** escribir un título y verlo cambiar sin guardar; recargar y comprobar que la tienda publicada no cambió.

**4.9 Editor unificado (T9, T10) — L**
- `dashboard/store/design/page.tsx` y sus paneles. Un solo guardado, por acción de servidor, que valida todo y refresca la tienda publicada. Lista de bloques arrastrable (como ya funciona en Categorías).
- Aviso de cambios sin guardar.

**4.10 Opciones de estilo (D4.1) — M**
- 3 pares de tipografía, 3 formas de botón, encabezado con logo centrado o a la izquierda.

### Etapa D — Cierre (2 días)

**4.11 Migrar las tiendas en Modern y limpiar — M**
- Pasar las 3 tiendas a la base nueva. Quitar las pantallas viejas (Apariencia, Inicio, Secciones), el hub con el anillo de progreso y el código de Modern y Brand (unas 1.400 líneas). Redirecciones desde las direcciones viejas.
- **Migración final:** borrar columnas y tablas que quedaron sin uso, solo cuando confirmes que todo se ve bien.

**4.12 Textos — S**
- Tildes y nombres consistentes en todo "Mi Tienda".

---

## Orden

Etapa A → B → C → D. La etapa A se puede publicar sola, antes que cualquier otro plan.

## Qué te toca a vos

- Aprobar la maqueta (4.7).
- Aplicar 3 migraciones (4.2, 4.4 + 4.5, y la limpieza final).
- Mirar tu tienda después de 4.6 y de 4.11: en ambos casos te digo qué página abrir y qué comparar.

## Depende de

- Plan 6, tarea 6.5 (imagen de categoría) para la grilla de categorías con foto. Sin eso, el bloque usa solo nombres.
- Plan 5, tarea 5.4 (caché) para que "Guardar" refresque la tienda al instante.

## Fuera de este plan

- Segunda plantilla con otra estructura.
- Editor arrastrando directamente sobre la vista previa.
- Páginas de información (envíos, cambios) → plan 5.
- Programar banners por fecha.
