# Planes de implementación — índice

Fecha: 14 de noviembre de 2026. Salen de `docs/auditoria-completa-2026-11.md` (108 hallazgos). Todavía no se cambió nada del código.

## Los 9 planes

| # | Plan | Cierra | Tamaño estimado |
|---|---|---|---|
| 1 | [Seguridad y base](01-seguridad-y-base.md) | S1–S13, I4 | 6–8 días |
| 2 | [Acceso, cuenta y dominio](02-acceso-cuenta-y-dominio.md) | A1–A9, C6, I1, I8 | 5–7 días |
| 3 | [Pedidos y checkout](03-pedidos-y-checkout.md) | V1–V13, F2, F3, F10, F12, F13 | 8–11 días |
| 4 | [Editor de tienda](04-editor-de-tienda.md) | T1–T11, F5, F7 | 14–18 días |
| 5 | [Tienda pública](05-tienda-publica.md) | F1, F4, F6, F8–F18 | 7–9 días |
| 6 | [Catálogo](06-catalogo.md) | P1–P9 | 8–10 días |
| 7 | [Oferta comercial](07-oferta-comercial.md) | L1–L8, C1–C5, C7–C10, F19 | 12–15 días |
| 8 | [Superadmin](08-superadmin.md) | X1–X6 | 6–8 días |
| 9 | [Calidad e infraestructura](09-calidad-e-infraestructura.md) | I2, I3, I5–I7, I9, I10 | 8–10 días |

**Total: 74 a 96 días de trabajo.** Son estimaciones mías, en sesiones como esta. No incluyen tus tiempos: aplicar migraciones, esperar el DNS, revisar lo visual, la respuesta de Google.

---

## Dos rutas

### Ruta corta — lo mínimo para ofrecerlo sin riesgo (16–21 días)

No agrega funciones. Cierra los 7 críticos y lo que un comerciante nuevo se chocaría el primer día.

| Paso | Qué | Tareas |
|---|---|---|
| 0 | Entorno de pruebas | 9.1, 9.2 |
| 1 | Vista previa que carga y plantilla correcta | 4.1, 4.2, 4.3 |
| 2 | Seguridad completa | Plan 1 entero |
| 3 | Recuperar contraseña, registro, correo real | 2.1, 2.3, 2.4, 2.5, 2.6 |
| 4 | Pedidos: buscador, WhatsApp en iPhone, checkout en celular | 3.1, 3.6, 3.7 |
| 5 | Precio 0 y botones sin función en la tienda | 5.1, 5.6 |
| 6 | Landing y Plan sin promesas falsas | 7.10 mínima, 7.1, 7.4 |
| 7 | Superadmin sin botones de mentira | 8.1 |

### Ruta completa — con el editor y los banners (suma 15–19 días a la corta)

Es la que cambia cómo se ve el producto. Después de la ruta corta:

| Paso | Qué | Tareas |
|---|---|---|
| 8 | Editor de tienda con banners y vista previa en vivo | Resto del plan 4 |
| 9 | Tienda con caché, para que los cambios se vean al instante | 5.4 |
| 10 | Tienda demo y landing con capturas reales | 7.11, 7.10 completa |

Con eso tenés algo seguro, honesto y lindo para mostrar. El resto (planes 3, 5, 6, 7 y 8 completos) se ordena según lo que pidan los primeros comerciantes.

---

## Dependencias

- **9.1 y 9.2 antes que todo.** Sin base de pruebas, cada migración se ensaya en producción.
- **Plan 1 antes que 2, 3 y 7.** Todos tocan el flujo de pedido o las reglas de la base.
- **Plan 4 antes que 7.10 completa y 7.11.** La demo y las capturas necesitan el editor.
- **4.5 y 6.3** comparten el componente de subida de imágenes: lo construye el que vaya primero.
- **1.9 y 5.4** tocan los mismos archivos de la tienda: conviene hacerlas seguidas.
- **7.3 antes que 8.5.** La facturación usa las tablas de vencimiento.

---

## Cómo vamos a trabajar

1. **Una tarea o un grupo chico por rama**, con su descripción.
2. **Todo cambio de base va como archivo de migración** que aplicás vos, primero en desarrollo y después en producción. Yo no escribo en la base.
3. **Cada entrega dice qué se verificó y cómo:** tipos, compilación y la app real en el navegador. Lo que no se pudo probar se dice aparte.
4. **Lo visual te lo muestro antes de publicar**, diciéndote qué pantalla abrir y qué mirar.
5. **Nada se publica sin que lo apruebes.**

---

## Decisiones tuyas, todas juntas

Son 41. Cada plan las explica.

**Respondidas el 15/11/2026** en la planilla `claude.xlsx`. 32 quedaron como la recomendación y 9 cambiaron. **Las 41 están decididas:** las tres propuestas que quedaban a confirmar (D3.3, D3.6 y D7.5) las aprobaste el mismo día.

**Ruta elegida:** la completa, empezando por los pasos de la corta.

| ID | Decisión | Resolución |
|---|---|---|
| D1.1 | Quién es superadmin | **Decidido:** tu cuenta personal, la misma que hoy administra Geko. Se marca desde Supabase y queda en la lista de emails. |
| D1.2 | Tope de pedidos por visitante | 5 cada 10 minutos por tienda |
| D1.3 | ¿El comerciante borra su tienda solo? | No por ahora; por soporte |
| D2.1 | ¿Confirmar email al registrarse? | Sí, sin frenar la entrada al panel |
| D2.2 | ¿Migrar ya a `impelspy.com`? | **Decidido:** sí |
| D2.3 | Correo de soporte | `soporte@impelspy.com`. **Todavía no existe:** se crea como reenvío a tu Gmail (tarea 2.6). Mientras tanto el código lee el correo de una variable. |
| D2.4 | Estilo de login y registro | Igual al panel, claro |
| D3.1 | Número de pedido | Correlativo por tienda (#1001) |
| D3.2 | Estados del pedido | Los 5 actuales + "En camino" |
| D3.3 | Qué cuenta como venta | **Decidido:** dos cifras. "Ventas" = pedidos entregados. "En curso" = pedidos sin entregar ni cancelar. |
| D3.4 | Costo de envío | **Decidido:** se coordina por WhatsApp. El checkout lo avisa; no se calcula. |
| D3.5 | Avisos al cliente | Botón de WhatsApp con mensaje según estado |
| D3.6 | Clientes repetidos | Unificarlos por teléfono, con lista previa. **Decidido** el autocompletado: el checkout recuerda los datos en el mismo dispositivo, y el pedido manual autocompleta desde la lista de clientes. No se buscan datos por teléfono en la tienda pública. |
| D4.1 | ¿Una plantilla o varias? | **Decidido:** una base con opciones de estilo; queda preparado para sumar otras más adelante. |
| D4.2 | ¿Borrador o publicar directo? | "Guardar y publicar" + "Descartar" |
| D4.3 | Banners en la portada | Hasta 5 |
| D4.4 | Bloques de la primera versión | Los 8 listados |
| D4.5 | Color por defecto | Negro neutro |
| D5.1 | Producto sin precio | "Consultar precio" por WhatsApp |
| D5.2 | Links de ayuda del footer | Páginas editables |
| D5.3 | Favoritos e ícono de usuario | Quitarlos |
| D5.4 | Eventos de medición | Los 4 estándar |
| D6.1 | Stock en la ficha del producto | Como ajuste, sin pisar |
| D6.2 | Importación de productos | Planilla con formato fijo, sin variantes |
| D6.3 | Opciones para buscadores | Título y descripción |
| D6.4 | Producto duplicado | Se crea oculto |
| D7.1 | Qué incluye Gratis y qué Pro | Tabla del plan 7 |
| D7.2 | Precio y período | **Decidido:** 110.000 Gs/mes; anual a 1.100.000 Gs (2 meses de regalo) |
| D7.3 | Prueba de Pro | 14 días |
| D7.4 | Cómo se cobra | Transferencia con vencimiento y recordatorios |
| D7.5 | Al vencer Pro | Aviso unos días antes y aviso fijo de "falta el pago" al vencer. **Decidido:** la baja a Gratis la hacés vos a mano desde el superadmin; no es automática. |
| D7.6 | Cifras y testimonios | Quitarlos hasta que sean reales |
| D7.7 | Roles | Admin y Editor, como en el plan 7 |
| D7.8 | Tienda demo | Una, de ropa y accesorios |
| D8.1 | "Ingresar a dashboard" | Quitar el botón |
| D8.2 | Secciones "Próximamente" | **Decidido:** se dejan como están |
| D8.3 | Dos pasos para superadmin | Sí |
| D9.1 | Base separada para desarrollo | Sí |
| D9.2 | Monitoreo de errores | Sentry gratuito |
| D9.3 | Copias de seguridad | Confirmar y, si falta, exportación semanal |
| D9.4 | Proteger la rama principal | Sí |

Queda abierta **D7.1** (qué incluye Gratis y qué Pro): aceptaste la tabla del plan 7, pero conviene que la releas con el precio nuevo de 110.000 Gs.

---

## Qué te toca a vos, en total

- Crear: proyecto de desarrollo en Supabase, cuentas y tienda de prueba, cuenta de Sentry.
- Crear `soporte@impelspy.com` como reenvío a tu Gmail.
- Configurar: Resend y DNS en GoDaddy; Supabase (direcciones permitidas, plantillas de correo); Vercel, Google Cloud y Search Console para el dominio.
- Aplicar unas 20 migraciones a lo largo de los planes.
- Mover la carpeta fuera de OneDrive.
- Probar el checkout en un iPhone.
- Aprobar lo visual: maqueta del editor, tienda, landing, pantallas de acceso.

---

## Encontrado al armar los planes

Tres hallazgos que no estaban en la auditoría y ya se agregaron:

- **S13:** se puede vaciar el stock de una tienda con pedidos falsos; no hay tope por visitante.
- **S2 ampliado:** además de editar su plan, un usuario puede crear directamente una segunda tienda ya en Pro.
- **I9:** el desarrollo local trabaja contra la base de producción.
