-- 实验室耗材与试剂库存管理系统 数据库结构 v0.2（SQLite）
-- 约定：数量以 milli（1 显示单位 = 1000 milli）整数存储；金额以 分（cents）整数存储
-- 修改本文件时请同步把 SchemaInitializer.cpp 中 SCHEMA_VERSION +1，并删除旧库文件重建

CREATE TABLE IF NOT EXISTS t_schema_version(
    version     INTEGER PRIMARY KEY,
    applied_at  TEXT NOT NULL
);

-- 1 用户
CREATE TABLE IF NOT EXISTS t_user(
    user_id         INTEGER PRIMARY KEY AUTOINCREMENT,
    username        TEXT NOT NULL UNIQUE,
    password_hash   TEXT NOT NULL,
    salt            TEXT NOT NULL,
    real_name       TEXT NOT NULL,
    role            INTEGER NOT NULL CHECK (role IN (1,2)),      -- 1 领用人  2 管理员(库管)
    department      TEXT,
    phone           TEXT,
    card_no         TEXT UNIQUE,                                 -- RFID 卡号（终端刷卡用，可空）
    status          INTEGER NOT NULL DEFAULT 1 CHECK (status IN (0,1)),
    created_at      TEXT NOT NULL
);

-- 2 供应商
CREATE TABLE IF NOT EXISTS t_supplier(
    supplier_id     INTEGER PRIMARY KEY AUTOINCREMENT,
    name            TEXT NOT NULL UNIQUE,
    contact         TEXT,
    phone           TEXT,
    license_no      TEXT,                                        -- 经营许可证号（危化品供应商须有）
    status          INTEGER NOT NULL DEFAULT 1 CHECK (status IN (0,1))
);

-- 3 库位
CREATE TABLE IF NOT EXISTS t_location(
    location_id     INTEGER PRIMARY KEY AUTOINCREMENT,
    code            TEXT NOT NULL UNIQUE,
    name            TEXT NOT NULL,
    kind            INTEGER NOT NULL DEFAULT 1 CHECK (kind IN (1,2,3,4)), -- 1普通 2冷藏 3危化品柜 4防爆柜
    remark          TEXT,
    status          INTEGER NOT NULL DEFAULT 1 CHECK (status IN (0,1))
);

-- 4 物资分类字典（kind：1 耗材  2 试剂）
CREATE TABLE IF NOT EXISTS t_category(
    category_id     INTEGER PRIMARY KEY AUTOINCREMENT,
    name            TEXT NOT NULL UNIQUE,
    kind            INTEGER NOT NULL CHECK (kind IN (1,2)),
    remark          TEXT
);

-- 5 危险类别字典（种子数据，不做维护界面）
CREATE TABLE IF NOT EXISTS t_hazard_class(
    class_id        INTEGER PRIMARY KEY,
    code            TEXT NOT NULL UNIQUE,   -- FLAMMABLE/OXIDIZING/CORROSIVE/TOXIC/EXPLOSIVE/GAS/...
    name            TEXT NOT NULL,
    remark          TEXT
);

-- 6 物料档案（是否危化品由 t_material_hazard 是否存在决定；耗材/试剂由 category.kind 决定）
CREATE TABLE IF NOT EXISTS t_material(
    material_id         INTEGER PRIMARY KEY AUTOINCREMENT,
    code                TEXT NOT NULL UNIQUE,
    name                TEXT NOT NULL,
    category_id         INTEGER NOT NULL REFERENCES t_category(category_id) ON DELETE RESTRICT,
    spec                TEXT,                                    -- 规格，如 500mL/瓶
    unit                TEXT NOT NULL,                           -- 计量单位
    safety_stock_milli  INTEGER NOT NULL DEFAULT 0 CHECK (safety_stock_milli >= 0),
    warn_days           INTEGER NOT NULL DEFAULT 30 CHECK (warn_days >= 0),
    storage_cond        TEXT,                                    -- 常规储存条件
    status              INTEGER NOT NULL DEFAULT 1 CHECK (status IN (0,1)),
    created_at          TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_material_category ON t_material(category_id);

-- 7 危化品扩展（1:1，共享主键）
CREATE TABLE IF NOT EXISTS t_material_hazard(
    material_id         INTEGER PRIMARY KEY REFERENCES t_material(material_id) ON DELETE RESTRICT,
    cas_no              TEXT,
    un_no               TEXT,
    class_id            INTEGER NOT NULL REFERENCES t_hazard_class(class_id) ON DELETE RESTRICT,
    control_type        INTEGER NOT NULL DEFAULT 1 CHECK (control_type IN (1,2,3,4,5)),
    -- 1 一般危化品  2 易制毒  3 易制爆  4 剧毒  5 麻醉/精神药品
    packing_group       INTEGER CHECK (packing_group IS NULL OR packing_group IN (1,2,3)), -- 包装类别 I/II/III
    max_stock_milli     INTEGER NOT NULL CHECK (max_stock_milli > 0),       -- 最大允许结存
    single_limit_milli  INTEGER NOT NULL CHECK (single_limit_milli > 0),    -- 单次领用上限
    need_dual_review    INTEGER NOT NULL DEFAULT 1 CHECK (need_dual_review IN (0,1)),
    storage_condition   TEXT,                                    -- 专柜、双锁、防爆冰箱等特殊要求
    incompatible        TEXT,                                    -- 禁配物
    emergency           TEXT,                                    -- 应急措施
    waste_disposal      TEXT,                                    -- 废弃处置
    msds_path           TEXT,
    CHECK (single_limit_milli <= max_stock_milli)
);
CREATE INDEX IF NOT EXISTS idx_hazard_cas ON t_material_hazard(cas_no);

-- 8 用户危化品资质（按危险类别授权，带有效期）
CREATE TABLE IF NOT EXISTS t_user_qualification(
    qual_id         INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id         INTEGER NOT NULL REFERENCES t_user(user_id) ON DELETE RESTRICT,
    class_id        INTEGER NOT NULL REFERENCES t_hazard_class(class_id) ON DELETE RESTRICT,
    valid_from      TEXT NOT NULL,
    valid_to        TEXT NOT NULL,
    cert_no         TEXT,
    UNIQUE (user_id, class_id),
    CHECK (valid_to >= valid_from)
);
CREATE INDEX IF NOT EXISTS idx_qual_user ON t_user_qualification(user_id, valid_to);

-- 9 单据头（单表继承，doc_type 判别器；各类型专有字段由 service 层校验）
-- doc_type: 1入库 2领用 3报损 4盘点 5退库 6期初
-- status:   1草稿 2待审批 3已批准 4已驳回 5部分发放 6已过账 7已取消
CREATE TABLE IF NOT EXISTS t_document(
    doc_id          INTEGER PRIMARY KEY AUTOINCREMENT,
    doc_no          TEXT NOT NULL UNIQUE,
    doc_type        INTEGER NOT NULL CHECK (doc_type BETWEEN 1 AND 6),
    status          INTEGER NOT NULL DEFAULT 1 CHECK (status BETWEEN 1 AND 7),
    applicant_id    INTEGER NOT NULL REFERENCES t_user(user_id) ON DELETE RESTRICT,
    approver_id     INTEGER REFERENCES t_user(user_id) ON DELETE RESTRICT,
    operator_id     INTEGER REFERENCES t_user(user_id) ON DELETE RESTRICT,  -- 发放/过账经办人
    reviewer_id     INTEGER REFERENCES t_user(user_id) ON DELETE RESTRICT,  -- 危化品复核人
    lab_name        TEXT,
    doc_date        TEXT NOT NULL,
    approver_at     TEXT,
    posted_at       TEXT,
    remark          TEXT,
    created_at      TEXT NOT NULL,
    CHECK (approver_id IS NULL OR approver_id <> applicant_id),
    CHECK (reviewer_id IS NULL OR reviewer_id <> applicant_id),
    CHECK (reviewer_id IS NULL OR operator_id IS NULL OR reviewer_id <> operator_id)
);
CREATE INDEX IF NOT EXISTS idx_doc_type_status ON t_document(doc_type, status, doc_date);
CREATE INDEX IF NOT EXISTS idx_doc_applicant ON t_document(applicant_id, status);

-- 10 领用申请明细（doc_type=2 使用；issued 为缓存，以流水为准）
CREATE TABLE IF NOT EXISTS t_doc_line(
    line_id                 INTEGER PRIMARY KEY AUTOINCREMENT,
    doc_id                  INTEGER NOT NULL REFERENCES t_document(doc_id) ON DELETE CASCADE,
    material_id             INTEGER NOT NULL REFERENCES t_material(material_id) ON DELETE RESTRICT,
    requested_qty_milli     INTEGER NOT NULL CHECK (requested_qty_milli > 0),
    approved_qty_milli      INTEGER CHECK (approved_qty_milli IS NULL OR
                                           (approved_qty_milli >= 0 AND approved_qty_milli <= requested_qty_milli)),
    issued_qty_milli        INTEGER NOT NULL DEFAULT 0 CHECK (issued_qty_milli >= 0),
    reason                  TEXT,                                -- 用途/原因
    UNIQUE (doc_id, material_id),
    CHECK (approved_qty_milli IS NULL OR issued_qty_milli <= approved_qty_milli)
);
CREATE INDEX IF NOT EXISTS idx_line_doc ON t_doc_line(doc_id);

-- 11 批次档案（不变信息，与结存分离）；status: 1待检 2合格 3冻结 4过期 5耗尽
CREATE TABLE IF NOT EXISTS t_batch(
    batch_id            INTEGER PRIMARY KEY AUTOINCREMENT,
    material_id         INTEGER NOT NULL REFERENCES t_material(material_id) ON DELETE RESTRICT,
    batch_no            TEXT NOT NULL CHECK (length(trim(batch_no)) > 0),
    prod_date           TEXT,
    expiry_date         TEXT,                                    -- NULL = 无保质期
    supplier_id         INTEGER REFERENCES t_supplier(supplier_id) ON DELETE RESTRICT,
    in_doc_id           INTEGER REFERENCES t_document(doc_id) ON DELETE RESTRICT, -- 来源入库/期初单
    unit_cost_cents     INTEGER NOT NULL DEFAULT 0 CHECK (unit_cost_cents >= 0),
    status              INTEGER NOT NULL DEFAULT 2 CHECK (status IN (1,2,3,4,5)),
    inbound_date        TEXT NOT NULL,
    created_at          TEXT NOT NULL,
    UNIQUE (material_id, batch_no),
    CHECK (expiry_date IS NULL OR prod_date IS NULL OR expiry_date >= prod_date)
);
CREATE INDEX IF NOT EXISTS idx_batch_fefo ON t_batch(material_id, status, expiry_date, inbound_date);

-- 12 结存缓存（派生数据，唯一写入口 applyChange 维护；按 物料+批次+库位 结存；version 乐观锁）
CREATE TABLE IF NOT EXISTS t_stock_balance(
    material_id     INTEGER NOT NULL REFERENCES t_material(material_id) ON DELETE RESTRICT,
    batch_id        INTEGER NOT NULL REFERENCES t_batch(batch_id) ON DELETE RESTRICT,
    location_id     INTEGER NOT NULL REFERENCES t_location(location_id) ON DELETE RESTRICT,
    qty_milli       INTEGER NOT NULL DEFAULT 0 CHECK (qty_milli >= 0),
    version         INTEGER NOT NULL DEFAULT 0,
    updated_at      TEXT NOT NULL,
    PRIMARY KEY (material_id, batch_id, location_id)
);
CREATE INDEX IF NOT EXISTS idx_balance_mat ON t_stock_balance(material_id);
CREATE INDEX IF NOT EXISTS idx_balance_batch ON t_stock_balance(batch_id);

-- 13 库存流水（唯一事实来源，只增不改；已合并原发放明细表 t_doc_issue_line）
-- change_type: 0期初 1入库 2领用出库 3报损出库 4盘盈 5盘亏 6对账调整 7退库入库
CREATE TABLE IF NOT EXISTS t_stock_ledger(
    ledger_id       INTEGER PRIMARY KEY AUTOINCREMENT,
    doc_id          INTEGER NOT NULL REFERENCES t_document(doc_id) ON DELETE RESTRICT,
    line_id         INTEGER REFERENCES t_doc_line(line_id) ON DELETE RESTRICT, -- 领用申请行；其他单据为 NULL
    material_id     INTEGER NOT NULL REFERENCES t_material(material_id) ON DELETE RESTRICT,
    batch_id        INTEGER NOT NULL REFERENCES t_batch(batch_id) ON DELETE RESTRICT,
    location_id     INTEGER NOT NULL REFERENCES t_location(location_id) ON DELETE RESTRICT,
    change_type     INTEGER NOT NULL CHECK (change_type BETWEEN 0 AND 7),
    delta_milli     INTEGER NOT NULL CHECK (delta_milli <> 0),
    qty_after_milli INTEGER NOT NULL CHECK (qty_after_milli >= 0),  -- 变动后该 物料+批次+库位 的结存快照
    unit_cost_cents INTEGER NOT NULL DEFAULT 0 CHECK (unit_cost_cents >= 0),
    operator_id     INTEGER NOT NULL REFERENCES t_user(user_id) ON DELETE RESTRICT,
    biz_time        TEXT NOT NULL,
    created_at      TEXT NOT NULL,
    remark          TEXT,
    CHECK (
        (change_type IN (0,1,4,7) AND delta_milli > 0) OR
        (change_type IN (2,3,5)   AND delta_milli < 0) OR
        (change_type = 6)
    )
);
-- 幂等：同一单据、同一明细行、同一批次+库位、同一变动类型只能记一次（line_id 为 NULL 时按 0 处理）
CREATE UNIQUE INDEX IF NOT EXISTS uq_ledger_move
    ON t_stock_ledger(doc_id, COALESCE(line_id, 0), batch_id, location_id, change_type);
CREATE INDEX IF NOT EXISTS idx_ledger_mat_batch_time ON t_stock_ledger(material_id, batch_id, biz_time);
CREATE INDEX IF NOT EXISTS idx_ledger_doc ON t_stock_ledger(doc_id);
CREATE INDEX IF NOT EXISTS idx_ledger_line ON t_stock_ledger(line_id);
CREATE INDEX IF NOT EXISTS idx_ledger_balance ON t_stock_ledger(batch_id, location_id, ledger_id);

-- 14 终端设备
CREATE TABLE IF NOT EXISTS t_terminal(
    terminal_id     INTEGER PRIMARY KEY AUTOINCREMENT,
    terminal_code   TEXT NOT NULL UNIQUE,                        -- 如 TERM-01
    terminal_name   TEXT NOT NULL,
    terminal_type   INTEGER NOT NULL CHECK (terminal_type IN (1,2)), -- 1 智能试剂柜  2 环境监测节点
    location_id     INTEGER REFERENCES t_location(location_id) ON DELETE RESTRICT,
    status          INTEGER NOT NULL DEFAULT 0 CHECK (status IN (0,1,2)), -- 0离线 1在线 2故障
    last_online     TEXT,
    remark          TEXT
);

-- 15 终端事件（两段式：先落原始事件，再幂等消费；event_id 由终端生成用于去重）
CREATE TABLE IF NOT EXISTS t_terminal_event(
    event_id        TEXT PRIMARY KEY,
    terminal_id     INTEGER NOT NULL REFERENCES t_terminal(terminal_id) ON DELETE RESTRICT,
    event_type      TEXT NOT NULL,   -- HEARTBEAT/CARD/DOOR/TEMP/HUMI/GAS/SMOKE/WEIGHT/ALARM
    payload_json    TEXT NOT NULL,
    event_time      TEXT,            -- 终端上报的发生时间
    received_at     TEXT NOT NULL,
    processed       INTEGER NOT NULL DEFAULT 0 CHECK (processed IN (0,1,2)), -- 0未处理 1已处理 2处理失败
    doc_id          INTEGER REFERENCES t_document(doc_id) ON DELETE RESTRICT, -- 消费后生成的单据
    error_msg       TEXT
);
CREATE INDEX IF NOT EXISTS idx_event_terminal_time ON t_terminal_event(terminal_id, event_time);
CREATE INDEX IF NOT EXISTS idx_event_processed ON t_terminal_event(processed);

-- 视图：库存总览
CREATE VIEW IF NOT EXISTS v_stock_summary AS
SELECT m.material_id, m.code AS material_code, m.name AS material_name,
       c.name AS category_name, c.kind, m.unit, m.safety_stock_milli, m.warn_days,
       COALESCE(SUM(b.qty_milli), 0) AS current_qty_milli,
       CASE WHEN COALESCE(SUM(b.qty_milli), 0) < m.safety_stock_milli THEN 1 ELSE 0 END AS low_stock,
       CASE WHEN hz.material_id IS NOT NULL THEN 1 ELSE 0 END AS is_hazard
FROM t_material m
JOIN t_category c ON c.category_id = m.category_id
LEFT JOIN t_material_hazard hz ON hz.material_id = m.material_id
LEFT JOIN t_stock_balance b ON b.material_id = m.material_id
GROUP BY m.material_id;

-- 视图：效期预警（仅显示结存 > 0 的批次）
CREATE VIEW IF NOT EXISTS v_expiry_alert AS
SELECT ba.batch_id, ba.batch_no, ba.material_id, m.code AS material_code, m.name AS material_name,
       b.location_id, l.code AS location_code, b.qty_milli, ba.expiry_date, m.warn_days,
       CAST(julianday(ba.expiry_date) - julianday(date('now','localtime')) AS INTEGER) AS days_left,
       CASE
         WHEN ba.expiry_date IS NULL THEN '无保质期'
         WHEN ba.expiry_date < date('now','localtime') THEN '已过期'
         WHEN ba.expiry_date <= date('now','localtime', '+' || m.warn_days || ' days') THEN '近效期'
         ELSE '正常'
       END AS expiry_state
FROM t_stock_balance b
JOIN t_batch ba ON ba.batch_id = b.batch_id
JOIN t_material m ON m.material_id = b.material_id
JOIN t_location l ON l.location_id = b.location_id
WHERE b.qty_milli > 0;

-- 流水不可变（改错只能调整/冲正）
CREATE TRIGGER IF NOT EXISTS trg_ledger_no_update
BEFORE UPDATE ON t_stock_ledger
BEGIN
    SELECT RAISE(ABORT, 't_stock_ledger is append-only');
END;

CREATE TRIGGER IF NOT EXISTS trg_ledger_no_delete
BEFORE DELETE ON t_stock_ledger
BEGIN
    SELECT RAISE(ABORT, 't_stock_ledger is append-only');
END;
