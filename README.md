# Proyecto Capstone: Análisis exploratorio de ventas de una tienda de tecnología con PostgreSQL

Proyecto final (Capstone) del curso de SQL con PostgreSQL. Se analizan las ventas de una tienda online de tecnología y accesorios para responder quiénes son sus mejores clientes, cómo evolucionan las ventas, qué productos no rotan y a qué clientes se está perdiendo.

> Aclaración: los datos son ficticios y están cargados a mano en `estructura.sql`. Sirven para demostrar la técnica, y los hallazgos no corresponden a ningún negocio real. Como son pocos (12 pedidos y 7 clientes), cada conclusión se presenta con su cuidado.

## 1. Problema de negocio

La dirección de la tienda quiere saber dónde conviene poner el esfuerzo comercial. Las preguntas que guían el análisis son:

1. ¿Quiénes son los clientes que más facturan y cuánto depende el negocio de ellos?
2. ¿Cómo evolucionaron las ventas mes a mes?
3. ¿Qué productos casi no se venden?
4. ¿Qué productos lideran dentro de cada categoría?
5. ¿A qué clientes se está perdiendo?
6. ¿Cómo se reparte la base de clientes según cuánto compran?

## 2. Dataset

Además de las tres tablas principales que pide la consigna (`clientes`, `pedidos` y `productos`), el modelo tiene tablas de apoyo: `detalle_pedidos` (qué productos tiene cada pedido), `categorias`, `estados` y `objetos` (para saber a qué entidad pertenece cada estado), e `impuestos` con `pedido_impuestos`.

| Tabla  | Contenido |
|---|---|
| `clientes`  | Clientes de 6 países; uno sin ciudad y otro sin fecha de alta |
| `productos` | Tecnología y accesorios en 5 categorías; dos sin precio de lista |
| `pedidos` | Pedidos de mayo a julio de 2026, en estado Pagado, Pendiente o Cancelado |
| `detalle_pedidos`  | Una fila por producto de cada pedido |

La moneda es el Peso Argentino ($).

## 3. Estructura del repositorio

| Archivo | Qué contiene |
|---|---|
| `estructura.sql` | Creación de tablas con tipos y restricciones, carga de datos en una transacción, ajustes posteriores (`ALTER` y `UPDATE`) e índices |
| `analisis.sql` | Auditoría de calidad, limpieza, las consultas de negocio y dos análisis complementarios, todo comentado |
| `README.md` | Este documento |

## 4. Cómo ejecutar el proyecto

### Requisitos
- PostgreSQL 14 o superior.
- Cliente SQL (DBeaver, pgAdmin 4 o terminal `psql`).

### Pasos de ejecución
1. Conectate a la base `postgres` y ejecutá solo `CREATE DATABASE capstone_project;`.
2. Cambiá la base activa de la conexión a `capstone_project`.
3. Abrí `estructura.sql` y ejecutalo como script (`Alt + X` en DBeaver).
4. Hacé lo mismo con `analisis.sql`. Cada consulta muestra su resultado en una pestaña.

## 5. Limpieza de datos

Antes de analizar revisé tres cosas: los tipos de datos, los nulos en las columnas importantes y que los `JOIN` no duplicaran filas. Todo está en los Pasos 0 y 1 de `analisis.sql`.

Encontré nulos en tres lugares. Dos productos, el Router y el SSD, no tienen precio de lista. Los muestro con $0.00 y una marca `sin_precio_lista`, para que nadie confunda "sin precio cargado" con "gratis". Esto no afecta las ventas, porque cada línea de pedido guarda su propio precio unitario. Un cliente no tiene ciudad, y con `COALESCE` aparece como "Sin ciudad" para que no quede una fila vacía al agrupar. Otro cliente no tiene fecha de alta, así que usé la de su primer pedido, porque no puede haberse dado de alta después de comprar.

También dejé afuera los pedidos pendientes y cancelados, 3 de los 12, porque no generaron ingreso. Con impuestos suman $1290.44: $903.24 de los dos pendientes y $387.20 del cancelado.

Además verifiqué que las fechas sean `DATE` y los importes `NUMERIC(15,2)`, consultando `information_schema.columns`. Uso `NUMERIC` y no `FLOAT` porque este último redondea mal el dinero. Para controlar que los `JOIN` no inflaran los resultados, comparé la vista con los datos originales: tiene 10 líneas, igual que las líneas de los pedidos pagados, y la suma de sus montos ($2245.99) coincide con la de los subtotales de esos pedidos. Tampoco quedaron nulos en el monto.

En todas las consultas, una venta es un pedido Pagado y su monto es cantidad por precio unitario, sin impuestos. Con esa regla, la facturación total es de $2245.99.

## 6. Hallazgos

### 6.1 Cinco clientes suman el 94 % de la facturación (Consulta 1)

| # | Cliente | Ciudad | Pedidos | Gasto total |
|---|---|---|---|---|
| 1 | Lucas Benitez | Buenos Aires | 2 | 575.50 |
| 2 | Diego Martinez | Santiago | 2 | 515.49 |
| 3 | Tomas Navarro | Montevideo | 1 | 450.00 |
| 4 | Camila Rios | Cordoba | 2 | 315.00 |
| 5 | Elena Vazquez | Madrid | 1 | 260.00 |

Los cinco primeros suman 2115.99 de 2245.99, un 94,2 %. Hay que leerlo con cuidado: solo 6 clientes tienen pedidos pagados, así que el top 5 cubre casi todo por definición. No indica que el negocio dependa de pocos compradores sino que tiene pocos compradores.

### 6.2 Las ventas bajan mes a mes, pero julio está incompleto (Consulta 2)

| Mes | Pedidos | Ventas | Variación |
|---|---|---|---|
| Mayo 2026 | 4 | 1225.49 |   -   |
| Junio 2026 | 4 | 835.50 | -31,82 % |
| Julio 2026 | 1 | 185.00 | -77,86 % |

El promedio mensual es de $748.66. La caída de julio exagera el problema, porque los datos llegan solo hasta el día 8. Con tres meses de datos no se puede afirmar que haya una tendencia ni estacionalidad, solo que el ritmo de junio ya fue menor que el de mayo.

### 6.3 Los productos menos vendidos no tienen el mismo problema (Consulta 3)

| Producto | Categoría | Stock | Unidades vendidas |
|---|---|---|---|
| Router Wi-Fi 6 Mesh Dual Band | Conectividad & Redes | 0 | 0 |
| SSD NVMe M.2 2TB Gen4 | Hardware & Componentes | 0 | 0 |
| Auriculares Inalambricos ANC Pro | Perifericos & Audio | 29 | 1 |

El Router y el SSD no se vendieron, pero no tienen stock (uno figura como Sin Stock y el otro como Discontinuado), así que no hay demanda que medir ni capital parado. El que sí tiene un problema de rotación es el de los auriculares: 29 unidades en stock y una sola vendida. Seis productos empatan con una unidad vendida, y se desempató por mayor stock porque es el que más capital inmoviliza.

### 6.4 Quién lidera dentro de cada categoría (Consulta 4)

Con `RANK() OVER (PARTITION BY categoria ...)` se ordenaron los productos por ingreso dentro de su categoría. La única categoría con competencia real es Periféricos & Audio: el Mouse lidera con $260.00 (4 unidades), seguido del Teclado ($231.00) y los Auriculares ($185.00). En Ergonomía & Oficina el Escritorio ($450.00) supera a la Silla ($260.00). En las otras categorías se vendió un solo producto, así que el primer puesto es trivial.

### 6.5 Dos clientes dejaron de comprar y una nunca pagó (Consulta 5)

Se definió churn como no tener compras pagadas en los 30 días previos al corte (2026-07-08). Se usan 30 días y no 6 meses porque los datos cubren solo tres.

| Cliente | Última compra | Días sin comprar |
|---|---|---|
| Elena Vazquez | 2026-05-18 | 51 |
| Tomas Navarro | 2026-06-05 | 33 |

Además, Mariana Lopes no tiene ningún pedido pagado, solo uno pendiente desde el 2 de junio. Valentina Duarte, con 27 días sin comprar, queda a pocos días del límite.

### 6.6 Dos clientes Gold generan casi la mitad de las ventas (Consulta 6)

| Segmento | Clientes | Gasto promedio | Gasto del segmento |
|---|---|---|---|
| Gold (desde 500) | 2 | 545.50 | 1090.99 |
| Silver (250 a 500) | 3 | 341.67 | 1025.00 |
| Bronze (menos de 250) | 1 | 130.00 | 130.00 |

Los umbrales se eligieron mirando el rango real de gasto, que va de $130 a $575. Los dos clientes Gold son un tercio de los que compran y aportan el 48,6 % de la facturación. En promedio, cada cliente que compra gastó $374.33.

### 6.7 Categorías con más de 300 de ventas desde junio (Extra A)

Ergonomía & Oficina ($450.00) y Periféricos & Audio ($430.50). La fecha filtra las filas antes de agrupar (`WHERE`) y el monto acumulado se filtra después de sumar (`HAVING`).

## 7. Conclusiones y recomendaciones

1. Reactivar a Elena y a Tomás. Los dos llevan más de un mes sin comprar y están en el segmento Silver, así que una acción dirigida (un contacto o una oferta) cuesta poco frente a lo que gastaron.
2. Convertir los pedidos pendientes. Hay dos por $903.24 con impuestos, uno de ellos desde el 2 de junio. Conviene revisar si falta confirmar el pago o si hay que cancelarlos.
3. Revisar el stock de los auriculares antes de volver a comprar, y evaluar una promoción para mover las 29 unidades.
4. Completar el catálogo. Los dos productos sin precio de lista (Router y SSD) deberían tener un precio cargado o darse de baja.
5. Cuidar a los clientes Gold, que concentran casi la mitad de las ventas, y vigilar julio completo antes de sacar conclusiones sobre la caída.

## 8. Limitaciones

- Los datos son ficticios y escasos: 12 pedidos, 7 clientes y tres meses. Las tendencias no se pueden generalizar.
- Los montos son netos de impuestos. Con impuestos, la facturación de los pedidos pagados sería de $2704.01.
- El stock se descuenta con `UPDATE` escritos a mano en `estructura.sql`, por lo que si se cambian los pedidos hay que recalcularlos.
- No hay costos ni devoluciones, así que el análisis habla de facturación y no de rentabilidad.

## 9. Herramientas

PostgreSQL y DBeaver. SQL: `GROUP BY`, `LEFT JOIN`, CTE (`WITH`), `COALESCE`, `NULLIF`, `DATE_TRUNC`, `EXTRACT` y funciones de ventana (`RANK`, `ROW_NUMBER`, `LAG`).
