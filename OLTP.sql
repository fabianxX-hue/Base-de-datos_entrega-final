CREATE DATABASE WEYSLAB_OLTP;
GO
USE WEYSLAB_OLTP;
GO

CREATE TABLE sede (
    sede_id   INT          NOT NULL,   -- número de la sede (1 = SJL, 2 = Callao)
    codigo    VARCHAR(20)  NOT NULL,   -- código corto de la sede
    nombre    VARCHAR(100) NOT NULL,   -- nombre de la sede
    PRIMARY KEY (sede_id)
);

CREATE TABLE usuario (
    usuario_id      INT          NOT NULL,   -- número del usuario
    codigo_usuario  VARCHAR(50)  NOT NULL,   -- código del usuario (no se guardan nombres)
    rol             VARCHAR(20)  NOT NULL,   -- GERENCIA, SUPERVISOR o TECNICO
    sede_id         INT,                     -- sede donde trabaja (vacío = todas)
    PRIMARY KEY (usuario_id),
    FOREIGN KEY (sede_id) REFERENCES sede (sede_id)
);

CREATE TABLE proveedor (
    proveedor_id    INT          NOT NULL,   -- número del proveedor
    ruc             VARCHAR(20)  NOT NULL,   -- RUC de la empresa
    razon_social    VARCHAR(100) NOT NULL,   -- nombre de la empresa
    lead_time_dias  INT,                     -- días que promete demorar en entregar
    PRIMARY KEY (proveedor_id)
);

CREATE TABLE insumo (
    insumo_id         INT           NOT NULL,   -- número del insumo
    codigo            VARCHAR(20)   NOT NULL,   -- código interno (INS-0001)
    nombre            VARCHAR(100)  NOT NULL,   -- nombre del insumo
    categoria         VARCHAR(50)   NOT NULL,   -- Reactivo, Material de laboratorio, Material de enfermería o Insumo de toma de muestra
    unidad            VARCHAR(20),              -- unidad (unidad, caja, frasco, kit)
    costo_unitario    DECIMAL(12,2),            -- costo de una unidad en soles
    punto_reposicion  INT,                      -- si el stock baja de este número, hay que reponer
    requiere_frio     INT,                      -- 1 = necesita refrigeración, 0 = no
    activo            INT,                      -- 1 = se sigue usando, 0 = ya no
    PRIMARY KEY (insumo_id)
);

CREATE TABLE equipo_frio (
    equipo_id   INT           NOT NULL,   -- número de la refrigeradora
    sede_id     INT           NOT NULL,   -- sede donde está
    codigo      VARCHAR(20)   NOT NULL,   -- código del equipo (REF-01)
    temp_min_c  DECIMAL(12,2),            -- temperatura mínima permitida (2 °C)
    temp_max_c  DECIMAL(12,2),            -- temperatura máxima permitida (8 °C)
    PRIMARY KEY (equipo_id),
    FOREIGN KEY (sede_id) REFERENCES sede (sede_id)
);

CREATE TABLE lote (
    lote_id            INT          NOT NULL,   -- número del lote
    insumo_id          INT          NOT NULL,   -- a qué insumo pertenece
    proveedor_id       INT,                     -- quién lo vendió
    nro_lote           VARCHAR(50)  NOT NULL,   -- número de lote que trae el producto
    fecha_vencimiento  DATE         NOT NULL,   -- cuándo vence (obligatorio)
    PRIMARY KEY (lote_id),
    FOREIGN KEY (insumo_id)    REFERENCES insumo (insumo_id),
    FOREIGN KEY (proveedor_id) REFERENCES proveedor (proveedor_id)
);

CREATE TABLE movimiento (
    mov_id          INT           NOT NULL,   -- número del movimiento
    fecha_mov       DATE          NOT NULL,   -- fecha en que ocurrió
    sede_id         INT           NOT NULL,   -- en qué sede (obligatorio)
    lote_id         INT           NOT NULL,   -- de qué lote (obligatorio); de ahí se sabe el insumo
    tipo            VARCHAR(20)   NOT NULL,   -- SALDO_INICIAL, INGRESO, CONSUMO, AJUSTE_POS, AJUSTE_NEG, MERMA, TRANSF_SALIDA o TRANSF_ENTRADA
    cantidad        INT           NOT NULL,   -- cuántas unidades (siempre positivo; el tipo dice si suma o resta)
    costo_unitario  DECIMAL(12,2),            -- costo de cada unidad en soles
    usuario_id      INT,                      -- quién lo registró
    cumple_fefo     INT,                      -- 1 = se usó el lote que vence primero, 0 = no (solo para CONSUMO)
    PRIMARY KEY (mov_id),
    FOREIGN KEY (sede_id)    REFERENCES sede (sede_id),
    FOREIGN KEY (lote_id)    REFERENCES lote (lote_id),
    FOREIGN KEY (usuario_id) REFERENCES usuario (usuario_id)
);

CREATE TABLE orden_compra (
    oc_id            INT   NOT NULL,   -- número de la orden de compra
    proveedor_id     INT   NOT NULL,   -- a quién se le compró
    sede_id          INT   NOT NULL,   -- qué sede recibe
    insumo_id        INT   NOT NULL,   -- qué insumo se pidió
    cantidad         INT,              -- cuántas unidades se pidieron
    fecha_emision    DATE,             -- cuándo se hizo el pedido
    fecha_prometida  DATE,             -- cuándo prometió entregar el proveedor
    fecha_recepcion  DATE,             -- cuándo llegó realmente (vacío = aún no llega)
    aprobada_por     INT,              -- usuario de gerencia que aprobó
    PRIMARY KEY (oc_id),
    FOREIGN KEY (proveedor_id) REFERENCES proveedor (proveedor_id),
    FOREIGN KEY (sede_id)      REFERENCES sede (sede_id),
    FOREIGN KEY (insumo_id)    REFERENCES insumo (insumo_id),
    FOREIGN KEY (aprobada_por) REFERENCES usuario (usuario_id)
);

CREATE TABLE conteo_fisico (
    conteo_id      INT   NOT NULL,   -- número del conteo
    fecha_conteo   DATE  NOT NULL,   -- fecha en que se contó
    sede_id        INT   NOT NULL,   -- en qué sede
    insumo_id      INT   NOT NULL,   -- qué insumo se contó
    stock_sistema  INT,              -- cuánto decía el sistema
    stock_fisico   INT,              -- cuánto se contó realmente
    PRIMARY KEY (conteo_id),
    FOREIGN KEY (sede_id)   REFERENCES sede (sede_id),
    FOREIGN KEY (insumo_id) REFERENCES insumo (insumo_id)
);
GO
