CREATE DATABASE WEYSLAB_DWH;
GO
USE WEYSLAB_DWH;
GO

/* ---------------- DIMENSIONES (6) ---------------- */

CREATE TABLE Dim_Fecha (   -- el ETL no la carga; se llena con el script del final y las tablas de hechos dependen de ella
    fecha_sk    INT          NOT NULL,   -- fecha escrita como número: 20250131
    fecha       DATE         NOT NULL,   -- la fecha
    anio        INT,                     -- año
    trimestre   INT,                     -- trimestre (1 a 4)
    mes         INT,                     -- mes (1 a 12)
    nombre_mes  VARCHAR(20),             -- nombre del mes
    dia         INT,                     -- día del mes
    PRIMARY KEY (fecha_sk)
);

CREATE TABLE Dim_Sede (
    sede_sk  INT IDENTITY(1,1) NOT NULL,   -- número propio del almacén (se asigna solo)
    sede_id  INT          NOT NULL,        -- número de la sede en el OLTP
    codigo   VARCHAR(20),                  -- código corto
    nombre   VARCHAR(100),                 -- nombre de la sede
    PRIMARY KEY (sede_sk),
    CONSTRAINT UQ_Dim_Sede_sede_id UNIQUE (sede_id)
);

CREATE TABLE Dim_Proveedor (
    proveedor_sk    INT IDENTITY(1,1) NOT NULL,   -- número propio del almacén (se asigna solo)
    proveedor_id    INT          NOT NULL,        -- número del proveedor en el OLTP
    ruc             VARCHAR(20),                  -- RUC
    razon_social    VARCHAR(100),                 -- nombre de la empresa
    lead_time_dias  INT,                          -- días prometidos de entrega
    PRIMARY KEY (proveedor_sk),
    CONSTRAINT UQ_Dim_Proveedor_proveedor_id UNIQUE (proveedor_id)
);

CREATE TABLE Dim_Insumo (   -- el ETL carga solo insumos activos (activo = 1) y solo los nuevos
    insumo_sk         INT IDENTITY(1,1) NOT NULL,   -- número propio del almacén (se asigna solo)
    insumo_id         INT           NOT NULL,       -- número del insumo en el OLTP
    codigo            VARCHAR(20),                  -- código interno
    nombre            VARCHAR(100),                 -- nombre del insumo
    categoria         VARCHAR(50),                  -- categoría
    unidad            VARCHAR(20),                  -- unidad
    requiere_frio     INT,                          -- 1 = necesita refrigeración
    costo_unitario    DECIMAL(12,2),                -- costo del insumo al momento de la carga
    punto_reposicion  INT,                          -- punto de reposición al momento de la carga
    vigente_desde     DATE          NOT NULL,       -- el ETL siempre escribe 2000-01-01 (así cubre todo el historial)
    vigente_hasta     DATE,                         -- hasta cuándo (se escribe 9999-12-31 si es la actual)
    es_vigente        INT,                          -- el ETL siempre carga 1
    PRIMARY KEY (insumo_sk)
);

CREATE TABLE Dim_Lote_Vencimiento (
    lote_sk            INT IDENTITY(1,1) NOT NULL,   -- número propio del almacén (se asigna solo)
    lote_id            INT          NOT NULL,        -- número del lote en el OLTP
    nro_lote           VARCHAR(50),                  -- número de lote del producto
    fecha_vencimiento  DATE,                         -- cuándo vence
    PRIMARY KEY (lote_sk),
    CONSTRAINT UQ_Dim_Lote_Vencimiento_lote_id UNIQUE (lote_id)
);

CREATE TABLE Dim_Equipo_Frio (
    equipo_sk   INT IDENTITY(1,1) NOT NULL,   -- número propio del almacén (se asigna solo)
    equipo_id   INT           NOT NULL,       -- número de la refrigeradora en el OLTP
    sede_sk     INT           NOT NULL,       -- sede donde está
    codigo      VARCHAR(20),                  -- código del equipo
    temp_min_c  DECIMAL(12,2),                -- temperatura mínima permitida
    temp_max_c  DECIMAL(12,2),                -- temperatura máxima permitida
    PRIMARY KEY (equipo_sk),
    CONSTRAINT UQ_Dim_Equipo_Frio_equipo_id UNIQUE (equipo_id),
    FOREIGN KEY (sede_sk) REFERENCES Dim_Sede (sede_sk)
);

/* ---------------- HECHOS (2) ---------------- */

CREATE TABLE Fact_Movimientos_Inventario (
    mov_id            INT           NOT NULL,   -- número del movimiento en el OLTP
    fecha_sk          INT           NOT NULL,   -- cuándo
    sede_sk           INT           NOT NULL,   -- dónde
    insumo_sk         INT           NOT NULL,   -- qué insumo (versión que cubre la fecha del movimiento)
    lote_sk           INT           NOT NULL,   -- qué lote
    tipo              VARCHAR(20),              -- CONSUMO, MERMA, INGRESO...
    usuario_hash      VARCHAR(100),             -- SHA-256 del código de usuario (SISTEMA si no hay usuario)
    cantidad          INT,                      -- unidades (positivo)
    cantidad_firmada  INT,                      -- unidades con signo: + si entra, - si sale
    costo_total       DECIMAL(12,2),            -- cantidad x costo del movimiento (o costo del insumo si no lo trae); con MERMA es el valor perdido
    cumple_fefo       INT,                      -- 1 = se usó el lote que vence primero (0 si viene vacío)
    PRIMARY KEY (mov_id),
    FOREIGN KEY (fecha_sk)  REFERENCES Dim_Fecha (fecha_sk),
    FOREIGN KEY (sede_sk)   REFERENCES Dim_Sede (sede_sk),
    FOREIGN KEY (insumo_sk) REFERENCES Dim_Insumo (insumo_sk),
    FOREIGN KEY (lote_sk)   REFERENCES Dim_Lote_Vencimiento (lote_sk)
);

CREATE TABLE Fact_Compras (   -- solo órdenes ya recibidas (fecha_recepcion no vacía)
    oc_id             INT   NOT NULL,   -- número de la orden de compra en el OLTP
    fecha_emision_sk  INT   NOT NULL,   -- cuándo se pidió
    sede_sk           INT   NOT NULL,   -- sede que recibió
    proveedor_sk      INT   NOT NULL,   -- proveedor
    insumo_sk         INT   NOT NULL,   -- insumo
    cantidad          INT,              -- unidades pedidas
    dias_entrega      INT,              -- días entre el pedido y la llegada
    dias_retraso      INT,              -- días de retraso (0 = llegó a tiempo o antes; nunca es negativo)
    a_tiempo          INT,              -- 1 = llegó a tiempo
    PRIMARY KEY (oc_id),
    FOREIGN KEY (fecha_emision_sk) REFERENCES Dim_Fecha (fecha_sk),
    FOREIGN KEY (sede_sk)          REFERENCES Dim_Sede (sede_sk),
    FOREIGN KEY (proveedor_sk)     REFERENCES Dim_Proveedor (proveedor_sk),
    FOREIGN KEY (insumo_sk)        REFERENCES Dim_Insumo (insumo_sk)
);

/* ---------------- TABLAS DE PASO (1) ---------------- */

CREATE TABLE stg_Movimiento (
    mov_id          INT,             -- número del movimiento en el OLTP
    fecha_mov       DATE,            -- fecha
    sede_id         INT,             -- sede
    lote_id         INT,             -- lote
    insumo_id       INT,             -- insumo (sale del lote)
    tipo            VARCHAR(20),     -- tipo de movimiento
    cantidad        INT,             -- unidades
    costo_unitario  DECIMAL(12,2),   -- costo por unidad
    codigo_usuario  VARCHAR(50),     -- código del usuario (luego se convierte en usuario_hash)
    cumple_fefo     INT              -- 1 = cumplió FEFO
);

/* ---------------- CONTROL DE LA CARGA (2) ---------------- */

CREATE TABLE etl_Marca_Agua (
    tabla           VARCHAR(50)  NOT NULL,   -- qué tabla se va cargando poco a poco
    ultimo_valor    INT,                     -- último número cargado (ej. último mov_id)
    actualizado_en  DATETIME,                -- cuándo fue la última carga
    PRIMARY KEY (tabla)
);

CREATE TABLE etl_Reconciliacion (
    reconciliacion_id  INT IDENTITY(1,1) NOT NULL,   -- número de la verificación (se asigna solo)
    ejecutado_en       DATETIME,                     -- cuándo se verificó
    entidad            VARCHAR(50),                  -- qué se verificó (movimientos o compras)
    filas_origen       INT,                          -- filas en el OLTP
    filas_destino      INT,                          -- filas en el DWH
    suma_origen        DECIMAL(12,2),                -- suma de control en el OLTP
    suma_destino       DECIMAL(12,2),                -- suma de control en el DWH
    PRIMARY KEY (reconciliacion_id)
);

/* ---------------- DATOS INICIALES ---------------- */

-- Marcas de agua: el ETL lee estas filas para saber desde dónde cargar
INSERT INTO etl_Marca_Agua (tabla, ultimo_valor, actualizado_en) VALUES
    ('Fact_Movimientos_Inventario', 0, GETDATE()),
    ('Fact_Compras',                0, GETDATE());
GO

-- Dim_Fecha: una fila por día (ajustar el rango si los datos del OLTP lo superan)
DECLARE @ini DATE = '2020-01-01';
DECLARE @fin DATE = '2030-12-31';

WITH f AS (
    SELECT @ini AS d
    UNION ALL
    SELECT DATEADD(DAY, 1, d) FROM f WHERE d < @fin
)
INSERT INTO Dim_Fecha (fecha_sk, fecha, anio, trimestre, mes, nombre_mes, dia)
SELECT
    CAST(CONVERT(VARCHAR(8), d, 112) AS INT),
    d,
    YEAR(d),
    DATEPART(QUARTER, d),
    MONTH(d),
    CHOOSE(MONTH(d), 'Enero','Febrero','Marzo','Abril','Mayo','Junio',
                     'Julio','Agosto','Septiembre','Octubre','Noviembre','Diciembre'),
    DAY(d)
FROM f
OPTION (MAXRECURSION 0);
GO
