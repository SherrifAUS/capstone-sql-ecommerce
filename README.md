# capstone-sql-ecommerce

# Análisis de ventas - Tienda online

## Problema de negocio
La dirección de la tienda online busca entender el desempeño comercial de su negocio para tomar decisiones estratégicas: identificar a sus clientes más valiosos, analizar la evolución y ritmo mensual de facturación, detectar productos sin rotación que inmovilizan inventario, conocer los artículos líderes en cada categoría y ubicar clientes en riesgo de abandono.

## Base de datos
- Base: capstone_project (PostgreSQL)
- Tablas principales: clientes, productos, pedidos, detalle_pedidos, categorias, estados, objetos, impuestos, pedido_impuestos
- Período analizado: mayo a julio de 2026 (fecha de corte: 2026-07-08)
- Moneda: Pesos Argentinos (ARS, $)

## Limpieza y reglas de negocio
- Solo se consideran pedidos en estado 'Pagado': los cancelados o pendientes no generaron ingresos reales y distorsionarían las métricas.
- Clientes sin ciudad: se normalizaron con COALESCE como 'Sin ciudad' para evitar pérdidas de registros en agrupaciones.
- Capa analítica: se implementó la vista `v_ventas_limpias` para asegurar integridad financiera (conciliación de subtotales) y evitar duplicaciones de filas en los JOINs.
- Fecha de corte fija (2026-07-08): garantiza que todas las métricas de inactividad sean reproducibles.

## Hallazgos principales

### Top 5 clientes por gasto
El ranking está encabezado por los clientes con mayor volumen acumulado en dólares. El cálculo complementario muestra la concentración de ingresos sobre este grupo. 
Acción sugerida: implementar un canal de atención preferencial y beneficios exclusivos para fidelizar a este segmento crítico.

### Ventas por mes y ritmo del negocio
Se evaluó la evolución mes a mes (mayo a julio de 2026) mediante `DATE_TRUNC` y la variación porcentual con `LAG()`. Además, se calculó el promedio mensual y la compra promedio por cliente activo para entender el ticket real del negocio.
Acción sugerida: monitorear la variación intermensual para proyectar stock y compras del siguiente trimestre.

### Productos menos vendidos (eficiencia de stock)
El análisis con `LEFT JOIN` identificó los 3 productos con menor salida (incluyendo aquellos con 0 unidades vendidas pero con stock físico en depósito).
Acción sugerida: liquidar stock inmovilizado mediante promociones cruzadas o combos para recuperar capital de trabajo.

### Producto estrella por categoría
A través de `RANK() OVER (PARTITION BY categoria ORDER BY sum(monto_linea) DESC)`, se determinó el producto con mayor facturación en cada rubro.
Acción sugerida: asegurar disponibilidad continua de inventario en estos ítems estratégicos para evitar pérdidas de ventas por quiebre de stock.

### Clientes en riesgo de fuga (Churn)
Se segmentaron aquellos clientes con más de 30 días de inactividad respecto a la fecha de corte.
Acción sugerida: activar campañas automatizadas de email marketing con cupones de reactivación antes de que se pierdan definitivamente.

## Cómo ejecutar el proyecto
1. Ejecutar `estructura.sql`: crea el esquema relacional, claves primarias/foráneas y carga los datos iniciales.
2. Ejecutar `analisis.sql`: ejecuta la auditoría de calidad, crea la vista `v_ventas_limpias` y corre las consultas de negocio de forma secuencial.

Requisitos: PostgreSQL 14+ y cliente SQL (pgAdmin 4 o DBeaver).
