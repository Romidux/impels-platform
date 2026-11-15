# Impels Commerce — auditoría completa

Fecha: 14 de noviembre de 2026. Código auditado: rama `dashboard/categorias-inventario`, que tiene el mismo contenido que `main` (lo publicado en producción).

Incluye todo lo de `evaluacion-y-plan-2026-11.md` (la primera pasada) y lo corrige donde hizo falta: este es el documento único a usar. No se cambió código ni datos.

## Cómo leer este documento

**Gravedad**

- **Crítico** — no conviene sumar comerciantes hasta resolverlo.
- **Alto** — un comerciante o su cliente lo va a sufrir en el uso normal.
- **Medio** — resta confianza o genera trabajo manual.
- **Bajo** — prolijidad.

**Cómo lo sé**

- **Probado** — lo vi o medí en la app o en la base.
- **Código** — lo leí en el código; no lo ejecuté.
- **A confirmar** — depende de una configuración que no puedo ver (Supabase, Resend, un iPhone).

## Alcance

Leído: acceso (login, registro, onboarding, callback, middleware), productos, pedidos, clientes, cupones, equipo, plan, soporte, aplicaciones, Mi Tienda, tienda pública (Minimal y Modern), checkout, superadmin, rutas API, esquema y migraciones, landing, configuración.

Probado en vivo:

- Panel en **producción** con tu sesión, solo lectura. En local no había sesión iniciada y no entré con tu contraseña; como local y producción tienen el mismo código y la misma base, es equivalente.
- Tienda pública, landing y checkout en **local**, en celular (375 px) y escritorio. Llegué hasta el formulario de checkout; **no envié ningún pedido**.
- Base de datos **desde afuera**, con la clave pública y sin sesión: solo conteos de filas, para ver qué queda expuesto.
- `tsc` y `eslint`.

**No cubierto:**

- Panel en tamaño celular (la ventana de Chrome no se achicó).
- Capturas del panel: se colgaban; lo revisé por contenido, no por imagen.
- Interfaz de Categorías e Inventario: leí sus rutas de servidor, no los componentes (1.900 líneas, rediseñados hace poco).
- Enviar un pedido real, recibir un email, probar en iPhone.
- Configuración de Supabase (confirmación de email, realtime) y de Vercel.

---

## Resumen: lo más grave

| # | Hallazgo | Gravedad |
|---|---|---|
| S1 | Cualquier usuario registrado puede convertirse en superadmin | Crítico |
| S2 | Un comerciante puede pasarse a Pro solo, sin pagar | Crítico |
| S3 | El checkout acepta el precio que mande el navegador | Crítico |
| S4 | El envío de emails es una función abierta y sale desde una dirección de prueba | Crítico |
| A1 | "¿Olvidaste tu contraseña?" da error 404 | Crítico |
| T1 | La vista previa de Mi Tienda está bloqueada: no muestra nada | Crítico |
| L1 | La landing publica cifras y testimonios que no son reales | Crítico |
| V1 | El buscador de pedidos no encuentra nada | Alto |
| T2 | Las tiendas nuevas nacen con la plantilla que el panel marca como "Próximamente" | Alto |
| C1 | Invitar colaboradores no funciona | Alto |
| F4 | Los píxeles de Meta y Google no pueden enviar datos | Alto |

Total: 108 hallazgos — 7 críticos, 34 altos, 55 medios, 12 bajos.

---

## S — Seguridad y base de datos

| ID | Gravedad | Qué pasa | Cómo lo sé |
|---|---|---|---|
| S1 | Crítico | **Superadmin por un dato que el usuario puede editar.** El acceso a `/admin` se decide con `user_metadata.is_super_admin`. En Supabase, `user_metadata` lo puede modificar el propio usuario desde el navegador. Quien lo haga entra al panel de administración: ve todas las tiendas, cambia planes, suspende y **borra** tiendas. La misma condición está en la regla de la tabla de anuncios. Archivos: `middleware.ts:138`, `admin/layout.tsx:26`, `admin/billing/actions.ts:27`, `admin/stores/actions.ts:37`, `admin/announcements/page.tsx:17`. | Código. No lo exploté. El comportamiento de `user_metadata` es el documentado por Supabase. |
| S2 | Crítico | **El dueño puede editar cualquier columna de su tienda**, incluidas `plan` e `is_active`. La regla "Owners can update own store" no limita columnas y no hay disparador que lo impida. Un comerciante puede ponerse `plan = 'pro'` o reactivar una tienda que suspendiste. La regla de inserción además permite crear directamente una segunda tienda ya en Pro. `012_stores_rls_fix.sql`. | Código. No lo probé porque es una escritura. |
| S3 | Crítico | **El checkout confía en los precios del navegador.** La función valida stock y cupón, pero guarda `unit_price`, `subtotal` y `total` tal como llegan. `008_coupons.sql:176`. | Código. |
| S4 | Crítico | **Funciones de email abiertas.** `sendWelcomeEmail` y `sendNewOrderNotification` son acciones de servidor sin control: cualquiera puede llamarlas con cualquier destinatario, y el nombre va al HTML sin escapar. `lib/events.ts`. | Código. |
| S5 | Alto | **Tickets de soporte posiblemente abiertos a todos.** El SQL guardado crea una regla `USING (true)` para todas las operaciones. El panel admin lee los tickets con el cliente normal, lo que solo funciona si esa regla está activa. `lib/sql/phase5_support.ts:31`. | A confirmar: hoy la tabla devuelve 0 filas a un anónimo, pero está vacía, así que no distingue. Hay que mirar las reglas en Supabase. |
| S6 | Alto | **`createStoreForUser` recibe el ID de usuario desde el navegador** y crea la tienda con permisos totales, sin comprobar que quien llama sea ese usuario. `register/actions.ts:26`. | Código. |
| S7 | Alto | **El límite de 10 productos solo existe en el navegador.** No hay nada en la base. "Duplicar" directamente no lo revisa. `ProductForm.tsx:285`, `ProductsActions.tsx:108`. | Código. |
| S8 | Alto | **Los roles no se aplican.** Las reglas usan "tiene acceso a la tienda" sin mirar el rol: un Editor podría cambiar ajustes igual que un Admin. `schema.sql:425`. | Código. |
| S9 | Medio | **Datos internos visibles sin sesión:** de cada tienda se puede leer `owner_id`, `plan` y `disabled_reason`; de los ajustes, `contact_email`. | Probado (consulta anónima). |
| S10 | Medio | **IDs de Meta y Google insertados en un script sin validar formato.** `store/[slug]/layout.tsx:90,111`. | Código. |
| S11 | Medio | **Búsqueda de pedidos arma el filtro con el texto crudo** (una coma o paréntesis rompe la consulta). Clientes sí lo limpia. `orders/page.tsx:108`. | Código. |
| S12 | Bajo | Exportar CSV no neutraliza celdas que empiezan con `=`. `api/export/route.ts`. | Código. |
| S13 | Alto | **Se puede vaciar el stock de una tienda con pedidos falsos.** La función que crea pedidos es pública, descuenta stock en cada llamada y no tiene ningún tope por visitante. Detectado al armar los planes. | Código. |

**Lo que está bien** (probado desde afuera, sin sesión): pedidos, clientes, cupones, miembros y registro de acciones devuelven 0 filas; las funciones de admin están denegadas. El aislamiento entre tiendas en la base se sostiene.

---

## A — Acceso: login, registro, onboarding

| ID | Gravedad | Qué pasa | Cómo lo sé |
|---|---|---|---|
| A1 | Crítico | `/forgot-password` no existe. Además no hay ningún lugar para cambiar contraseña o email. | Probado: responde 404. |
| A2 | Alto | **Límite de 10 pedidos por minuto por IP en `/login` y `/register`.** No frena ataques (el login va directo a Supabase) y sí puede bloquear a gente real: en internet móvil muchas personas comparten IP. El bloqueo muestra "Too many requests" en texto plano. `middleware.ts:45`. | Código. |
| A3 | Alto | **Registro en dos pasos sin red:** primero crea la cuenta, después la tienda. Si el nombre de tienda ya existe, la cuenta queda creada y se avisa después. | Código. |
| A4 | Medio | Si Supabase exige confirmar el email, el registro termina redirigiendo a `/login` sin explicación. | A confirmar en Supabase. |
| A5 | Medio | En el registro, "Términos de uso" y "Política de privacidad" van a `#`, aunque las páginas existen. `register/page.tsx:360`. | Código. |
| A6 | Medio | Errores de login en inglés (se muestra el mensaje de Supabase). | Código. |
| A7 | Medio | "Empezar Pro" de la landing va a `/register?plan=pro`; el registro ignora ese dato. | Código. |
| A8 | Medio | Registro y onboarding muestran `impels-platform.vercel.app` escrito a mano (3 lugares). | Código. |
| A9 | Bajo | Login, registro y onboarding usan otro estilo (degradados, vidrio oscuro) distinto del panel. | Probado. |

---

## P — Catálogo: productos, categorías, inventario

| ID | Gravedad | Qué pasa | Cómo lo sé |
|---|---|---|---|
| P1 | Alto | **Guardar un producto borra y vuelve a crear sus imágenes, opciones y variantes**, en pasos sueltos. Consecuencias: (a) las variantes cambian de ID en cada edición, así que los carritos que ya las tenían fallan al pedir; (b) el stock se pisa con lo que había en pantalla, aunque haya entrado un pedido mientras tanto; (c) si un paso falla, el producto queda sin imágenes o sin variantes. `ProductForm.tsx:356-441`. | Código. |
| P2 | Alto | **Duplicar no copia las variantes.** La copia queda marcada "con variantes" pero sin ninguna, o sea invendible, y sale publicada al instante. `ProductsActions.tsx:108`. | Código. |
| P3 | Alto | **Imágenes sin control:** no se valida peso ni tipo y no se comprimen (el formulario dice "hasta 10 MB" pero no lo aplica). Las quitadas no se borran del almacenamiento. | Código. |
| P4 | Medio | Si se desactiva "tiene variantes", las variantes viejas quedan en la base. | Código. |
| P5 | Medio | Exportar productos solo exporta la página actual. No hay importación (CSV/Excel). | Código. |
| P6 | Medio | No hay acciones masivas en Productos (ocultar, cambiar categoría, borrar). Inventario sí las tiene. | Código. |
| P7 | Medio | Las categorías no tienen imagen (el campo existe en la base, no en la pantalla). | Código. |
| P8 | Medio | "Opciones SEO avanzadas" solo edita la dirección del producto. | Probado (texto de la pantalla). |
| P9 | Bajo | El número 10 del plan gratis está escrito en 3 archivos en vez de usar `lib/plan.ts`. | Código. |

Pendientes anteriores ya resueltos: el catálogo de la tienda **ya está paginado** (24 por página). La restricción de dirección única por categoría **figura en `schema.sql`**; falta confirmar que esté en la base real.

---

## V — Ventas: pedidos, clientes, cupones

| ID | Gravedad | Qué pasa | Cómo lo sé |
|---|---|---|---|
| V1 | Alto | **El buscador de pedidos no funciona.** Busca también en el ID, que es de un tipo que no admite esa búsqueda, y la consulta entera falla. | Probado: buscar "romina" da 0 resultados habiendo pedidos de "ROMINA D" y "romina". |
| V2 | Alto | **El número de pedido no coincide.** El WhatsApp que recibe el comerciante usa un tramo del ID y el panel usa otro. No se puede buscar un pedido por el número del mensaje. `utils.ts:81` vs `orders/[id]/page.tsx:76`. | Código. |
| V3 | Alto | **Cancelar un pedido no devuelve el stock ni el uso del cupón.** El estado se cambia con una actualización directa, sin historial. La base ya tiene una función de cambio de estado con historial (migración 009) que la app no usa. | Código. |
| V4 | Alto | **Clientes duplicados por formato de teléfono.** El pedido manual guarda el número con prefijo y la tienda lo guarda como venga. | Probado: la misma persona figura 3 veces (`+595992957450`, `595992957450`, `0991957450`). |
| V5 | Alto | **El link "escribir al cliente" queda mal** cuando el teléfono se guardó sin prefijo de país. | Código + V4. |
| V6 | Medio | **Las cifras no coinciden entre pantallas.** Inicio y Clientes suman pedidos cancelados; Pedidos no. | Probado: un cliente figura con 1.160.000 Gs incluyendo dos cancelados. |
| V7 | Medio | "Ingresos totales" trae todos los pedidos sin tope; a partir de 1.000 pedidos el total va a estar mal. | Código. |
| V8 | Medio | **Pedido manual incompleto:** sin método de pago ni envío, sin cupón ni descuento, y la variante se etiqueta con IDs internos en vez de "Rojo / M". `ManualOrderForm.tsx:130`. | Código. |
| V9 | Medio | **Cupones:** no se puede poner fecha de vencimiento (la base y el checkout la soportan), no se pueden eliminar, y se acepta un porcentaje mayor a 100. | Código. |
| V10 | Medio | Exportar pedidos no incluye los productos de cada pedido. | Código. |
| V11 | Medio | No hay ficha de cliente (el buscador global lleva a la lista). | Código. |
| V12 | Medio | El aviso de pedido nuevo es un cartel que solo aparece con el panel abierto. La campana del encabezado no hace nada y muestra siempre un punto verde. | Código. |
| V13 | Bajo | El mensaje al cliente desde el pedido dice siempre "está siendo procesado", sea cual sea el estado. | Código. |

---

## T — Mi Tienda / Apariencia

| ID | Gravedad | Qué pasa | Cómo lo sé |
|---|---|---|---|
| T1 | Crítico | **La vista previa no carga.** La app envía a todas las páginas la orden de no dejarse mostrar dentro de un marco (`X-Frame-Options: DENY`), y la vista previa es justamente un marco. | Probado: cabecera `DENY` en `/store/venecia`; el marco no tiene contenido. `next.config.ts:24`. |
| T2 | Alto | **Las tiendas nuevas se crean con plantilla Modern y color azul.** Apariencia marca Modern como "Próximamente" y no deja guardar nada hasta cambiar a Minimal. `014_create_store_complete.sql:77`. | Código. |
| T3 | Alto | La vista previa cae al fondo de la página por una clase mal escrita (`grid-cols-[1fr,360px]`). | Probado: 1 columna de 1.044 px a 1.366 de ancho. |
| T4 | Alto | "Secciones" guarda orden y visibilidad, pero la tienda no los lee. | Código. |
| T5 | Alto | El banner promocional se guarda y no se muestra; no admite imagen. | Código. |
| T6 | Alto | No se puede subir logo, favicon ni imagen de portada. El progreso queda en 80 %. | Probado ("4 de 5"). |
| T7 | Medio | El color principal casi no se nota en Minimal (portada, encabezado y botones en negro fijo). | Código. |
| T8 | Medio | Los textos del footer no se aplican: el layout no le pasa los datos. | Código. |
| T9 | Medio | 5 subpantallas, 6 botones Guardar, tarjetas explicativas, restos de azul, textos sin tilde. | Probado. |
| T10 | Medio | Cambios guardados sin aviso de "cambios sin guardar" al salir. | Código. |
| T11 | Medio | Aun arreglando T1 y T3, la vista previa es la tienda ya publicada: no muestra lo que se está editando hasta guardar. Además dice "Preview desktop" en una columna de 360 px. | Código. |

---

## F — Tienda pública

| ID | Gravedad | Qué pasa | Cómo lo sé |
|---|---|---|---|
| F1 | Alto | **"Precio visible" no funciona en Minimal:** el precio se muestra igual. Un producto con precio 0 aparece como "0 Gs" y se puede pedir. | Probado: llegué al checkout con total 0 Gs. |
| F2 | Alto | **WhatsApp puede no abrirse en iPhone.** La ventana se abre después de esperar a la base, y Safari bloquea ventanas que no nacen directo del toque. La pantalla de "Pedido enviado" no tiene botón para abrir WhatsApp a mano. `useCheckoutLogic.ts:176`. | A confirmar en un iPhone. |
| F3 | Alto | **En celular, el resumen, el cupón y el total quedan debajo del botón "Confirmar".** | Probado (orden del contenido a 375 px). |
| F4 | Alto | **Los píxeles no pueden enviar datos.** La política de seguridad solo permite imágenes y conexiones hacia Supabase, así que los envíos a Meta y Google quedan bloqueados. Además solo se dispara "vista de página", aunque Aplicaciones promete "agregar al carrito" y "compra". `next.config.ts:38-40`. | Código. |
| F5 | Alto | Portada solo de texto, sin imagen ni logo. Todas las tiendas se ven iguales. | Probado. |
| F6 | Medio | **La tienda no usa caché:** cada visita consulta la base. El "revalidar cada 60 s" del código no tiene efecto. | Probado: cabecera `no-store`, 1,2 s por carga. |
| F7 | Medio | **La pestaña del navegador dice "… \| Impels Commerce"** en las tiendas de los comerciantes. | Probado. |
| F8 | Medio | Links muertos en el footer (Envíos, Devoluciones, Preguntas Frecuentes). | Código. |
| F9 | Medio | Botones sin función: "Guardar" en el producto y el ícono de usuario del encabezado. | Probado ("Guardar" no tiene acción). |
| F10 | Medio | El carrito guarda el precio del momento en que se agregó y no lo vuelve a verificar. | Código. |
| F11 | Medio | El precio tachado se ve en las tarjetas pero no en la ficha del producto (Minimal). | Código. |
| F12 | Medio | No hay costo de envío. | Código. |
| F13 | Medio | No hay página de seguimiento del pedido, aunque la base ya tiene la función. | Código. |
| F14 | Medio | Sin `sitemap`, sin `robots`, y la imagen de respaldo para compartir no existe. | Probado: 404 los tres. |
| F15 | Medio | Sin página de "no encontrado" propia para tiendas o productos inexistentes. | Código. |
| F16 | Bajo | Las miniaturas del producto cargan la imagen original completa (1.024 px para mostrar 78). | Probado. |
| F17 | Bajo | Se puede elegir una variante desactivada; falla recién al confirmar. | Código. |
| F18 | Medio | **Falta el precio "desde"** cuando las variantes tienen precios distintos: las tarjetas muestran el precio base y ni consultan el de las variantes. Pendiente ya acordado (resolver calculando el mínimo al leer, no con una columna). | Código. |
| F19 | Bajo | El footer de cada tienda dice "Powered by Impels" con link a la landing. Es una decisión comercial: conviene definir si el plan Pro lo quita. | Código. |

---

## C — Cuenta: equipo, plan, soporte, aplicaciones

| ID | Gravedad | Qué pasa | Cómo lo sé |
|---|---|---|---|
| C1 | Alto | **Invitar colaboradores no funciona.** El botón muestra un mensaje de "llegará pronto". | Código. |
| C2 | Alto | La lista de equipo muestra al dueño dos veces, una como un código interno en lugar de su email. | Probado. |
| C3 | Alto | **Promesas distintas en cada lugar:** la landing dice "hasta 5 usuarios", Plan dice "equipo ilimitado", Equipo dice "hasta 5". Ninguna se cumple (C1). | Probado + código. |
| C4 | Alto | **Plan promete lo que no existe:** "Todos los templates", "Analytics avanzados", "Soporte prioritario". El cobro es manual y sin fecha de vencimiento. | Código. |
| C5 | Medio | **Soporte es inalcanzable:** la página existe pero ningún menú lleva a ella. Nadie recibe aviso de un ticket nuevo. | Código (0 links) + probado que la página carga. |
| C6 | Medio | "Mi perfil" lleva a Identidad de la tienda. No hay página de cuenta. | Código. |
| C7 | Medio | Aplicaciones no confirma al guardar. | Código. |
| C8 | Bajo | Nombres distintos para lo mismo (Diseño/Apariencia, General/Identidad); "Aplicaciones" dentro de "Ventas". | Probado. |
| C9 | Medio | **17 pantallas y rutas buscan la tienda por dueño** (`owner_id`). Cuando las invitaciones funcionen (C1), un colaborador va a poder entrar al panel pero casi todas las páginas lo van a mandar a crear una tienda. Hay que resolverlo junto con C1. | Código. |
| C10 | Bajo | Inicio no tiene gráfico de ventas ni comparación con el período anterior; el componente de gráfico existe y solo se usa en el superadmin. | Código. |

---

## X — Superadmin

| ID | Gravedad | Qué pasa | Cómo lo sé |
|---|---|---|---|
| X1 | Alto | **"Ingresar a dashboard" es simulado:** espera un segundo y te manda a tu propio panel. Avisa que "quedará registrado" y no registra nada. `ImpersonateButton.tsx`. | Código. |
| X2 | Medio | **No se pueden crear anuncios:** los botones no tienen acción. | Código. |
| X3 | Medio | En Soporte, el email del dueño nunca aparece (se pide con un cliente sin permiso). | Código. |
| X4 | Medio | 5 secciones del menú son "Próximamente" (Analytics, Audit Log, Feature Flags, Templates, Configuración). | Código. |
| X5 | Medio | Facturación solo cambia el plan: sin registro de pagos ni vencimientos. | Código. |
| X6 | Medio | **Las grillas del superadmin están rotas por el mismo motivo que T3** (coma en vez de guion bajo desde la migración a Tailwind 4): 6 lugares en Resumen, Tiendas y la ficha de tienda quedan en una sola columna. Detectado al corregir T3. | Código. |

---

## L — Landing y legales

| ID | Gravedad | Qué pasa | Cómo lo sé |
|---|---|---|---|
| L1 | Crítico | **Cifras y testimonios no reales:** "500+ tiendas activas", "4.9★", "+32 pedidos hoy", y tres testimonios con nombre bajo "Emprendedores reales. Resultados reales." | Probado: la base tiene 7 tiendas. |
| L2 | Alto | **El plan Pro de la landing** incluye "3 templates premium", "Banners y secciones", "Hasta 5 usuarios con roles", "Personalización completa": nada de eso funciona hoy. | Probado + código. |
| L3 | Medio | Links muertos: tres íconos de redes, "Ayuda", "Contacto" y "Ejemplos" (apunta a una sección que no existe). | Probado. |
| L4 | Medio | La maqueta muestra el dominio `impels.app`; es el cuarto dominio distinto en el proyecto. | Probado. |
| L5 | Medio | Privacidad y Términos: fecha "19 de mayo de 2025" y email `soporte@impelscommerce.com`. | Código. |
| L6 | Medio | 25 elementos de la landing arrancan invisibles hasta que corre el JavaScript. | Probado. |
| L7 | Bajo | El título de la landing repite la marca dos veces. | Probado. |
| L8 | Alto | **No hay una tienda de muestra presentable.** La que existe ("Geko") tiene productos llamados "producto 25", a 0 Gs y sin fotos. No hay nada lindo para mostrarle a un interesado. | Probado. |

---

## I — Infraestructura y calidad

| ID | Gravedad | Qué pasa | Cómo lo sé |
|---|---|---|---|
| I1 | Alto | **Emails desde la dirección de prueba de Resend**, que solo entrega al dueño de la cuenta. | Código. A confirmar en Resend. |
| I2 | Medio | **`npm run validate` falla:** el linter da 35 errores y 87 advertencias. Los tipos pasan limpios. | Probado. |
| I3 | Medio | Sin pruebas automáticas, sin integración continua, sin monitoreo de errores. | Código. |
| I4 | Medio | **El esquema guardado no refleja la base real:** `schema.sql` tiene columnas viejas de clientes; soporte y anuncios existen solo como texto dentro del código; hay tablas sin uso (`store_navigation`, `order_status_history`, `outbound_messages`). | Código + probado (las tablas existen). |
| I5 | Medio | `.env.example` incompleto: faltan `SUPABASE_SERVICE_ROLE_KEY`, `RESEND_API_KEY` y `NEXT_PUBLIC_BILLING_EMAIL`. | Probado. |
| I6 | Bajo | Código sin uso: plantilla Brand, funciones del carrito compartido, `scratch.js`. | Código. |
| I7 | Bajo | El proyecto sigue en OneDrive (carga lenta en desarrollo). | Pendiente anterior. |
| I9 | Alto | **El desarrollo local trabaja contra la base de producción.** No hay una base de pruebas: cada prueba en tu computadora toca datos reales, y las migraciones no se pueden ensayar antes. Detectado al armar los planes. | Probado: la tienda en local muestra los datos de producción. |
| I10 | Medio | No está confirmado que existan copias de seguridad de la base ni que se pueda restaurar una. | A confirmar en Supabase. |
| I8 | Medio | **Dominio y contacto sin unificar.** En el código conviven `impels-platform.vercel.app`, `impels.com`, `impels.app` e `impelscommerce.com`, y dos emails de soporte (`soporte@impels.com`, `soporte@impelscommerce.com`). Ninguno es el dominio real, `impelspy.com`, cuya migración sigue pausada. Google ya rechazó la verificación de marca por esto. | Código + pendiente anterior. |

---

## Lo que está bien hecho

- Descuento de stock atómico, con bloqueo de filas, al crear el pedido.
- Cupones validados en el servidor, con contador a prueba de usos simultáneos.
- Creación de tienda en una sola transacción.
- Imágenes aisladas por tienda en el almacenamiento.
- Panel con sistema de diseño consistente, esqueletos de carga y listas paginadas.
- Tipos sin errores.

---

## Planes de implementación

Los 9 planes están escritos en `docs/planes/`, con un índice en `00-indice.md`. Cada uno tiene tareas, archivos, migraciones, cómo verificar y las decisiones que te tocan.

| # | Plan | Cubre |
|---|---|---|
| 1 | **Seguridad y base** | S1–S13, I4 |
| 2 | **Acceso, cuenta y dominio** | A1–A9, C6, I1, I8 |
| 3 | **Pedidos y checkout** | V1–V13, F2, F3, F10, F12, F13 |
| 4 | **Editor de tienda** (banners y vista previa) | T1–T11, F5, F7 |
| 5 | **Tienda pública** | F1, F4, F6, F8–F18 |
| 6 | **Catálogo** | P1–P9, S7 |
| 7 | **Oferta comercial**: landing, planes, equipo, cobro, tienda demo | L1–L8, C1–C5, C7–C10, F19, y los roles de S8 |
| 8 | **Superadmin** | X1–X6 |
| 9 | **Calidad e infraestructura** | I2, I3, I5–I7, I9, I10 |
