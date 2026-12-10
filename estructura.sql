-- =====================================================
-- 1. CONFIGURACION
-- =====================================================

-- La base se crea aparte, antes de ejecutar este archivo (ver README):
--     create database capstone_project;

-- Permite volver a ejecutar el script desde cero sin errores
drop table if exists pedido_impuestos, detalle_pedidos, pedidos, productos,
    clientes, impuestos, categorias, estados, objetos cascade;

-- =====================================================
-- 2. ESTRUCTURA DE TABLAS (DDL) - Construir el Edificio
-- =====================================================

create table objetos (
    id_objeto serial primary key,
    descripcion varchar(50) not null
);

create table estados (
    id_estado serial primary key,
    id_objeto int not null references objetos(id_objeto),
    descripcion varchar(50) not null
);

create table clientes (
    id_cliente serial primary key,
    nombre varchar(50) not null,
    apellido varchar(50) not null,
    edad int not null check (edad > 0),
    email varchar(120) not null unique,
    direccion varchar(100) not null,
    ciudad varchar(60),
    cp varchar(20),
    pais varchar(50) not null,
    fecha_alta date
);

create table categorias (
    id_categoria serial primary key,
    descripcion varchar(50) not null
);

create table productos (
    id_producto serial primary key,
    descripcion varchar(100) not null,
    precio numeric(15,2) check (precio > 0.00),
    stock int not null check (stock >= 0),
    id_categoria int not null references categorias(id_categoria),
    id_estado int not null references estados(id_estado)
);

create table pedidos (
    id_pedido serial primary key,
    fecha_pedido date not null,
    subtotal numeric(15,2) not null check (subtotal >= 0.00),
    total numeric(15,2) not null check (total >= subtotal),
    id_cliente int not null references clientes(id_cliente),
    id_estado int not null references estados(id_estado)
);

create table detalle_pedidos (
    id_detalle serial primary key,
    id_pedido int not null references pedidos(id_pedido),
    id_producto int not null references productos(id_producto),
    cantidad int not null check (cantidad > 0),
    precio_unitario numeric(15,2) not null check (precio_unitario > 0.00),
    constraint uq_pedido_producto unique (id_pedido, id_producto)
);

create table impuestos (
    id_impuesto serial primary key,
    nombre varchar(50) not null unique,
    porcentaje numeric(5,2) not null check (porcentaje >= 0.00),
    descripcion varchar(100)
);

create table pedido_impuestos (
    id_pedido_impuesto serial primary key,
    id_pedido int not null references pedidos(id_pedido) on delete cascade,
    id_impuesto int not null references impuestos(id_impuesto),
    monto_impuesto numeric(15,2) not null check (monto_impuesto >= 0.00),
    constraint uq_pedido_impuesto unique (id_pedido, id_impuesto)
);

-- =====================================================
-- 3. CARGA DE DATOS (DML) - El que mueve y coloca los muebles (los datos)
-- =====================================================
begin;

insert into objetos (descripcion) values
('Pedido'),
('Producto');

insert into estados (id_objeto, descripcion) values
(1, 'Pendiente'),     -- 1
(1, 'Pagado'),        -- 2
(1, 'Cancelado'),     -- 3
(2, 'Disponible'),    -- 4
(2, 'Sin Stock'),     -- 5
(2, 'Discontinuado'); -- 6

insert into categorias (descripcion) values
('Hardware & Componentes'), -- 1
('Perifericos & Audio'),    -- 2
('Monitores & Pantallas'),  -- 3
('Ergonomia & Oficina'),    -- 4
('Conectividad & Redes');   -- 5

insert into clientes (nombre, apellido, edad, email, direccion, ciudad, cp, pais, fecha_alta) values
('Lucas', 'Benitez', 29, 'lucas.benitez@techmail.com', 'Av. Santa Fe 3420', 'Buenos Aires', 'C1425', 'Argentina', '2026-01-15'),
('Camila', 'Rios', 34, 'camila.rios@worknet.com', 'Bv. Chacabuco 780', 'Cordoba', 'X5000', 'Argentina', '2026-02-10'),
('Elena', 'Vazquez', 42, 'elena.vazquez@corp.es', 'Paseo de la Castellana 95', 'Madrid', '28046', 'Espana', '2026-02-22'),
('Diego', 'Martinez', 24, 'diego.martinez@devhub.cl', 'Av. Providencia 1208', 'Santiago', '7500000', 'Chile', '2026-03-05'),
('Mariana', 'Lopes', 31, 'mariana.lopes@databr.com', 'Rua Augusta 450', 'Sao Paulo', '01305-000', 'Brasil', '2026-03-18'),
('Tomas', 'Navarro', 47, 'tomas.navarro@globalmail.com', 'Av. 18 de Julio 1540', 'Montevideo', '11200', 'Uruguay', null),
('Valentina', 'Duarte', 26, 'valentina.duarte@freemail.com', 'San Martin 450', null, null, 'Argentina', '2026-04-12');


insert into productos (descripcion, precio, stock, id_categoria, id_estado) values
('Monitor Curvo 27" 144Hz IPS', 320.00, 18, 3, 4),        -- 1
('Teclado Mecanico Switch Brown', 115.50, 45, 2, 4),      -- 2
('Auriculares Inalambricos ANC Pro', 185.00, 30, 2, 4),   -- 3
('Silla Ergonomica Mesh Regulable', 260.00, 12, 4, 4),    -- 4
('Placa de Video RTX 4060 8GB', 399.99, 8, 1, 4),         -- 5
('Docking Station Thunderbolt 4', 140.00, 25, 5, 4),      -- 6
('Mouse Inalambrico Ergonomico', 65.00, 50, 2, 4),        -- 7
('Escritorio Sit-Stand Electrico', 450.00, 5, 4, 4),      -- 8
('Router Wi-Fi 6 Mesh Dual Band', null, 0, 5, 5),         -- 9
('SSD NVMe M.2 2TB Gen4', null, 0, 1, 6);                 -- 10

insert into impuestos (nombre, porcentaje, descripcion) values
('IVA General', 21.00, 'Impuesto estandar al consumo'),
('IVA Reducido', 10.50, 'Alicuota reducida para componentes'),
('Percepcion Digital', 8.00, 'Tasa sobre transacciones digitales');

insert into pedidos (fecha_pedido, subtotal, total, id_cliente, id_estado) values
('2026-05-10', 435.50, 526.96, 1, 2), -- 1: Lucas (Pagado)
('2026-05-12', 130.00, 143.65, 2, 2), -- 2: Camila (Pagado)
('2026-05-18', 260.00, 314.60, 3, 2), -- 3: Elena (Pagado)
('2026-05-22', 399.99, 483.99, 4, 2), -- 4: Diego (Pagado)
('2026-06-02', 325.00, 419.25, 5, 1), -- 5: Mariana (Pendiente)
('2026-06-05', 450.00, 544.50, 6, 2), -- 6: Tomas (Pagado)
('2026-06-11', 130.00, 157.30, 7, 2), -- 7: Valentina (Pagado)
('2026-06-15', 140.00, 169.40, 1, 2), -- 8: Lucas (Pagado)
('2026-06-20', 320.00, 387.20, 3, 3), -- 9: Elena (Cancelado)
('2026-06-25', 115.50, 139.76, 4, 2), -- 10: Diego (Pagado)
('2026-07-02', 185.00, 223.85, 2, 2), -- 11: Camila (Pagado)
('2026-07-08', 399.99, 483.99, 7, 1); -- 12: Valentina (Pendiente)

insert into detalle_pedidos (id_pedido, id_producto, cantidad, precio_unitario) values
(1, 1, 1, 320.00),  -- Pedido 1: Monitor
(1, 2, 1, 115.50),  -- Pedido 1: Teclado
(2, 7, 2, 65.00),   -- Pedido 2: 2 Mouse
(3, 4, 1, 260.00),  -- Pedido 3: Silla
(4, 5, 1, 399.99),  -- Pedido 4: Placa de video
(5, 3, 1, 185.00),  -- Pedido 5: Auriculares
(5, 6, 1, 140.00),  -- Pedido 5: Docking
(6, 8, 1, 450.00),  -- Pedido 6: Escritorio
(7, 7, 2, 65.00),   -- Pedido 7: 2 Mouse
(8, 6, 1, 140.00),  -- Pedido 8: Docking
(9, 1, 1, 320.00),  -- Pedido 9: Monitor
(10, 2, 1, 115.50), -- Pedido 10: Teclado
(11, 3, 1, 185.00), -- Pedido 11: Auriculares
(12, 5, 1, 399.99); -- Pedido 12: Placa de video

insert into pedido_impuestos (id_pedido, id_impuesto, monto_impuesto) values
(1, 1, 91.46),  -- Pedido 1: IVA 21%
(2, 2, 13.65),  -- Pedido 2: IVA Reducido 10.5%
(3, 1, 54.60),  -- Pedido 3: IVA 21%
(4, 1, 84.00),  -- Pedido 4: IVA 21%
(5, 1, 68.25),  -- Pedido 5: IVA 21%
(5, 3, 26.00),  -- Pedido 5: Percepcion Digital 8%
(6, 1, 94.50),  -- Pedido 6: IVA 21%
(7, 1, 27.30),  -- Pedido 7: IVA 21%
(8, 1, 29.40),  -- Pedido 8: IVA 21%
(9, 1, 67.20),  -- Pedido 9: IVA 21%
(10, 1, 24.26), -- Pedido 10: IVA 21%
(11, 1, 38.85), -- Pedido 11: IVA 21%
(12, 1, 84.00); -- Pedido 12: IVA 21%

commit;

-- =====================================================
-- 4. AJUSTES 
-- =====================================================
begin;

alter table clientes add column telefono varchar(30);

update clientes
set telefono = '+54 11 5555-1234'
where id_cliente = 1;

update productos set stock = stock - 1 where id_producto in (1, 3, 4, 5, 6, 8);
update productos set stock = stock - 2 where id_producto = 2;
update productos set stock = stock - 4 where id_producto = 7;

commit;

-- =====================================================
-- 5. INDICES
-- =====================================================

create index idx_pedidos_fecha
on pedidos (fecha_pedido);

create index idx_pedidos_cliente
on pedidos (id_cliente);

create index idx_detalle_pedidos_producto
on detalle_pedidos (id_producto);

create index idx_productos_categoria_estado
on productos (id_categoria, id_estado);

create index idx_clientes_apellido_lower
on clientes (lower(apellido));