/* =====================================================================
   PROYECTO FINAL (CAPSTONE) - SQL / PostgreSQL
   Archivo : analisis.sql
   Base    : capstone_project  (ejecutar antes estructura.sql)
   Autor   : Enrique Fernandez  |  Comisión: #93630

   PROBLEMA DE NEGOCIO
   La dirección de la tienda online quiere saber: (1) quiénes son sus
   mejores clientes, (2) cómo evolucionan las ventas mes a mes, (3) qué
   productos no rotan, (4) qué se vende mejor en cada categoría y
   (5) a qué clientes estamos perdiendo.

   REGLAS DE NEGOCIO (decisiones explícitas sobre los datos)
   - Solo cuentan pedidos 'Pagado': los cancelados o pendientes no
     generaron ingreso e inflarían los totales.
   - Fecha de corte del análisis: 2026-07-08 (último día con datos). Se
     usa una fecha fija y no CURRENT_DATE para que los resultados sean
     reproducibles.
   - Moneda: Pesos Argentinos ($).
   ===================================================================== */


/* =====================================================================
   PASO 0 - AUDITORÍA DE CALIDAD (antes de analizar, mirar los datos)
   ===================================================================== */

-- 0.1 Tipos de datos: confirmamos que fechas sean DATE y montos NUMERIC,
--     porque sumar/ordenar texto o floats daría resultados incorrectos.
select 
    table_name, 
    column_name, 
    data_type
from information_schema.columns
where table_schema = 'public' 
  and table_name in (
      'clientes',
      'productos',
      'pedidos',
      'detalle_pedidos',
      'impuestos',
      'pedido_impuestos'
  )
order by 
    table_name, 
    ordinal_position;

-- 0.2 Nulos en columnas críticas. COUNT(*) - COUNT(col) cuenta los NULL
--     porque COUNT(col) ignora los desconocidos.

	-- Auditoría en pedidos
select 
    count(*) as pedidos_totales,
    count(*) - count(fecha_pedido) as fecha_pedido_nulos,
    count(*) - count(total) as total_nulos
from pedidos;

	-- Auditoría en productos
select 
    count(*) as productos_totales,
    count(*) - count(precio) as precio_nulos,
    count(*) - count(stock) as stock_nulos
from productos;

	-- Auditoría en clientes
select 
    count(*) as clientes_totales,
    count(*) - count(ciudad) as ciudad_nulos,
    count(*) - count(fecha_alta) as fecha_alta_nulos
from clientes;

-- 0.3 Distribución por estado: justifica el filtro 'Pagado'
--     de las reglas de negocio.
select 
    e.descripcion as estado,
    count(p.id_pedido) as cantidad_pedidos,
    coalesce(sum(p.total), 0.00) as facturacion_potencial
from estados e
left join pedidos p on e.id_estado = p.id_estado
where e.id_objeto = 1 -- Objeto Pedido
group by e.descripcion
order by cantidad_pedidos desc;


/* =====================================================================
   PASO 1 - LIMPIEZA Y TRANSFORMACIÓN (capa limpia reutilizable)
   Se crea una vista para aplicar las reglas UNA sola vez y no repetir
   COALESCE en cada consulta (menos errores y código más legible).
   ===================================================================== */

create or replace view v_ventas_limpias as
select
    pe.id_pedido,
    pe.fecha_pedido,
    c.id_cliente,
    c.nombre || ' ' || c.apellido     as cliente,
    coalesce(c.ciudad, 'Sin ciudad')  as ciudad,
    pr.id_producto,
    pr.descripcion                    as producto,
    ca.descripcion                    as categoria,
    dp.cantidad,
    dp.precio_unitario,
    dp.cantidad * dp.precio_unitario  as monto_linea
from pedidos pe
join estados es         on es.id_estado    = pe.id_estado
join clientes c         on c.id_cliente    = pe.id_cliente
join detalle_pedidos dp on dp.id_pedido    = pe.id_pedido
join productos pr       on pr.id_producto  = dp.id_producto
join categorias ca      on ca.id_categoria = pr.id_categoria
where es.descripcion = 'Pagado';

-- 1.1 Control anti "explosión de filas": validamos cardinalidad y conciliación financiera.
select sum(pe.subtotal) as subtotal_pedidos
from pedidos pe
join estados es on es.id_estado = pe.id_estado
where es.descripcion = 'Pagado';

select sum(monto_linea) as suma_vista
from v_ventas_limpias;

-- 1.2 Control de calidad final: no deben quedar nulos en el monto.
select count(*) - count(monto_linea) as montos_nulos
from v_ventas_limpias;


-- 1.3 Productos sin precio de lista: se reemplaza por 0.00 y se agrega una
-- marca, para no confundir "sin precio cargado" con "gratis".
select
    id_producto,
    descripcion                 as producto,
    coalesce(precio, 0.00)      as precio_limpio,
    (precio is null)            as sin_precio_lista
from productos
order by id_producto;

-- 1.4 Clientes sin fecha de alta: se usa la fecha de su primer pedido como
-- mejor aproximación, ya que no puede haberse dado de alta después de comprar.
select
    c.id_cliente,
    c.nombre || ' ' || c.apellido                 as cliente,
    c.fecha_alta                                  as fecha_alta_original,
    coalesce(c.fecha_alta, min(pe.fecha_pedido))  as fecha_alta_limpia
from clientes c
left join pedidos pe on pe.id_cliente = c.id_cliente
group by c.id_cliente, c.nombre, c.apellido, c.fecha_alta
order by c.id_cliente;

/* =====================================================================
   CONSULTA 1 - TOP 5 CLIENTES POR GASTO TOTAL  (JOIN + GROUP BY + SUM)
   Pregunta: ¿quiénes concentran más facturación?
   ===================================================================== */

-- Agrupamos por id_cliente (clave única) y no por nombre: hay clientes
-- homónimos y agrupar por nombre los fusionaría por error.
select
    id_cliente,
    cliente,
    ciudad,
    count(distinct id_pedido) as pedidos_pagados,
    sum(monto_linea)          as gasto_total
from v_ventas_limpias
group by id_cliente, cliente, ciudad
order by gasto_total desc
limit 5;

-- Complemento: ¿cuánto pesan los 5 mejores sobre la facturación total?
-- Sirve para medir el riesgo de depender de pocos clientes.

-- Versión con subconsultas: cada cifra se calcula en su propio select
-- anidado. Es fácil de leer, pero repite el cálculo del gasto por cliente.
with gasto_por_cliente as (
    select id_cliente, 
    sum(monto_linea) as gasto_total
    from v_ventas_limpias
    group by id_cliente
),
top5 as (
    select gasto_total
    from gasto_por_cliente
    order by gasto_total desc
    limit 5
)
select
    (select sum(gasto_total) from top5)              as gasto_top5,
    (select sum(gasto_total) from gasto_por_cliente) as facturacion_total,
    round(100.0 * (select sum(gasto_total) from top5)
          / (select sum(gasto_total) from gasto_por_cliente), 1) as porcentaje_top5;

-- Misma consulta sin subconsultas anidadas: se numeran los clientes por gasto
-- y se suma solo a los 5 primeros. Da el mismo resultado (94.2 %).
with gasto_por_cliente as (
    select id_cliente,
           sum(monto_linea) as gasto_total,
           row_number() over (order by sum(monto_linea) desc) as posicion
    from v_ventas_limpias
    group by id_cliente
)
select
    sum(gasto_total) filter (where posicion <= 5) as gasto_top5,
    sum(gasto_total)                              as facturacion_total,
    round(100.0 * sum(gasto_total) filter (where posicion <= 5)
          / sum(gasto_total), 1)                  as porcentaje_top5
from gasto_por_cliente;

/* =====================================================================
   CONSULTA 2 - VENTAS TOTALES POR MES  (funciones de fecha + LAG)
   Pregunta: ¿hay tendencia o estacionalidad?
   ===================================================================== */

with ventas_mensuales as (
    select
        date_trunc('month', fecha_pedido)::date as mes,
        count(distinct id_pedido)              as total_pedidos,
        sum(monto_linea)                       as facturacion_mensual
    from v_ventas_limpias
    group by date_trunc('month', fecha_pedido)
)
select
    mes,
    total_pedidos,
    facturacion_mensual,
    lag(facturacion_mensual) over (order by mes) as mes_anterior,
    round(
        100.0 * (facturacion_mensual - lag(facturacion_mensual) over (order by mes))
        / nullif(lag(facturacion_mensual) over (order by mes), 0),
        2
    ) as variacion_pct
from ventas_mensuales
order by mes;

-- Ventas consolidadas: los datos abarcan el período mayo a julio de 2026.
-- Se calcula el promedio mensual para entender el ritmo de facturación.
select
    extract(year from fecha_pedido) as anio,
    count(distinct id_pedido)       as pedidos_totales,
    sum(monto_linea)                as facturacion_total,
    round(
        sum(monto_linea) / count(distinct date_trunc('month', fecha_pedido)),
        2
    ) as promedio_mensual
from v_ventas_limpias
group by extract(year from fecha_pedido)
order by anio;


/* =====================================================================
   CONSULTA 3 - 3 PRODUCTOS MENOS VENDIDOS
   Pregunta: ¿qué productos no rotan y ocupan espacio/capital?
   ===================================================================== */

-- Partimos de productos con LEFT JOIN: un producto con CERO ventas no
-- aparece en v_ventas_limpias, y con un JOIN normal quedaría fuera
-- del ranking justo siendo el "menos vendido".
-- Seis productos empatan con 1 unidad vendida: el desempate es por mayor
-- stock, porque es el que más capital deja parado.
select
    p.id_producto,
    p.descripcion                      as producto,
    ca.descripcion                     as categoria,
    p.stock                            as stock_actual,
    coalesce(sum(v.cantidad), 0)       as unidades_vendidas,
    coalesce(sum(v.monto_linea), 0.00) as total_recaudado
from productos p
join categorias ca on ca.id_categoria = p.id_categoria
left join v_ventas_limpias v on v.id_producto = p.id_producto
group by p.id_producto, p.descripcion, ca.descripcion, p.stock
order by unidades_vendidas asc, p.stock desc
limit 3;


/* =====================================================================
   CONSULTA 4 - RANKING POR CATEGORÍA CON RANK()  (Window Function)
   Pregunta: dentro de cada categoría, ¿qué productos lideran?
   ===================================================================== */

-- PARTITION BY categoria reinicia el ranking en cada categoría.
-- Se usa RANK() (y no ROW_NUMBER) para que dos productos con el mismo
-- ingreso compartan posición en lugar de desempatar arbitrariamente.
select
    categoria,
    producto,
    sum(cantidad)    as unidades_vendidas,
    sum(monto_linea) as ingreso,
    rank() over (partition by categoria order by sum(monto_linea) desc) as posicion
from v_ventas_limpias
group by categoria, producto
order by categoria, posicion;


/* =====================================================================
   CONSULTA 5 - ANÁLISIS DE CHURN (BAJAS)  (LEFT JOIN + IS NULL)
   Pregunta: ¿a qué clientes estamos perdiendo?
   Definición: cliente sin compras pagadas en los 30 días previos a la
   fecha de corte (2026-07-08), o que nunca compró. Se usan 30 días
   porque los datos cubren solo tres meses.
   ===================================================================== */

-- Clientes que compraron alguna vez pero llevan más de 30 días sin comprar,
-- con su última compra y cuánto gastaron en total. No incluye a los que
-- nunca compraron: esos se ven en el resumen de abajo.

select
    id_cliente,
    cliente,
    ciudad,
    max(fecha_pedido) as ultima_compra,
    ('2026-07-08'::date - max(fecha_pedido)) as dias_inactivo,
    count(distinct id_pedido) as pedidos_historicos,
    sum(monto_linea)          as gasto_historico
from v_ventas_limpias
group by id_cliente, cliente, ciudad
having ('2026-07-08'::date - max(fecha_pedido)) > 30
order by dias_inactivo desc;

-- Resumen para el informe: churn reciente vs. clientes que nunca compraron.

with sin_compra_reciente as (
    select c.id_cliente
    from clientes c
    left join v_ventas_limpias v
           on v.id_cliente = c.id_cliente
          and v.fecha_pedido > date '2026-07-08' - 30
    where v.id_pedido is null
),
con_ultima_compra as (
    select s.id_cliente, max(h.fecha_pedido) as ultima_compra
    from sin_compra_reciente s
    left join v_ventas_limpias h on h.id_cliente = s.id_cliente
    group by s.id_cliente
)
select
    case when ultima_compra is null then 'Nunca compró'
         else 'Churn reciente' end as tipo,
    count(*) as clientes
from con_ultima_compra
group by 1;

/* =====================================================================
   CONSULTA 6 - SEGMENTACIÓN GOLD / SILVER / BRONZE
   Pregunta: ¿cómo se reparte la base de clientes por valor y cuánto
   gasta en promedio cada segmento?
   ===================================================================== */

-- Los umbrales (Gold desde 500, Silver desde 250, Bronze por debajo) se
-- eligieron mirando el rango real de gasto, que va de $130 a $575.
-- Solo se segmentan clientes con pedidos pagados.
with gasto as (
    select id_cliente, cliente, sum(monto_linea) as gasto_total
    from v_ventas_limpias
    group by id_cliente, cliente
),
segmentado as (
    select id_cliente, cliente, gasto_total,
           case when gasto_total >= 500 then 'Gold'
                when gasto_total >= 250 then 'Silver'
                else 'Bronze' end as segmento
    from gasto
)
select
    segmento,
    count(*)                      as clientes,
    round(avg(gasto_total), 2)    as gasto_promedio,
    sum(gasto_total)              as gasto_segmento
from segmentado
group by segmento
order by gasto_promedio desc;

-- Promedio de compra anual por cliente (EXTRACT para el año).
-- Se divide por clientes distintos de cada año: así el promedio no se
-- distorsiona por la cantidad de líneas.

select
    extract(year from fecha_pedido)  as anio,
    count(distinct id_cliente)       as clientes_activos,
    sum(monto_linea)                 as facturacion,
    round(sum(monto_linea) / count(distinct id_cliente), 2) as compra_promedio_por_cliente
from v_ventas_limpias
group by extract(year from fecha_pedido)
order by anio;

/* =====================================================================
   EXTRA A - WHERE vs HAVING
   WHERE filtra filas ANTES de agrupar; HAVING filtra grupos DESPUÉS.
   ===================================================================== */

-- Categorías con más de 300 en ventas desde junio.
-- La fecha filtra filas ANTES de agrupar (WHERE) y el monto acumulado
-- se filtra DESPUÉS de sumar (HAVING).

select categoria, sum(monto_linea) as ventas
from v_ventas_limpias
where fecha_pedido >= date '2026-06-01'
group by categoria
having sum(monto_linea) > 300
order by ventas desc;
