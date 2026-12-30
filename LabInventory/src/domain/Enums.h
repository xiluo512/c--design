#pragma once
#include <QString>

namespace domain {

// 数量最小单位换算：1 显示单位 = 1000 milli
constexpr int QTY_SCALE = 1000;

// 金额：整数分
constexpr int MONEY_SCALE = 100;

enum class Role { Requester = 1, Keeper = 2 };            // 领用人 / 管理员(库管)

enum class MaterialKind { Consumable = 1, Reagent = 2 };  // 耗材 / 试剂（t_category.kind）

// 批次状态：FEFO 只取 Qualified 且未过期
enum class BatchStatus {
    Pending = 1,     // 待检
    Qualified = 2,   // 合格
    Frozen = 3,      // 冻结/召回
    Expired = 4,     // 过期
    Depleted = 5     // 已耗尽
};

enum class DocType {
    Inbound = 1,      // 入库
    Requisition = 2,  // 领用
    Scrap = 3,        // 报损（已知原因）
    Stocktake = 4,    // 盘点（账实差异，预留）
    Return = 5,       // 退库（预留）
    Opening = 6       // 期初建账
};

enum class DocStatus {
    Draft = 1,            // 草稿
    PendingApproval = 2,  // 待审批
    Approved = 3,         // 已批准
    Rejected = 4,         // 已驳回（终态）
    PartialIssued = 5,    // 部分发放（预留）
    Posted = 6,           // 已过账（终态）
    Cancelled = 7         // 已取消（终态）
};

// 流水变动类型：delta 正=增，负=减
enum class ChangeType {
    Opening = 0,   // 期初（+）
    Inbound = 1,   // 入库（+）
    Issue = 2,     // 领用出库（-）
    Scrap = 3,     // 报损出库（-）
    TakeGain = 4,  // 盘盈（+）
    TakeLoss = 5,  // 盘亏（-）
    Adjust = 6,    // 对账调整（±，须挂盘点单）
    Return = 7     // 退库入库（+）
};

inline QString docTypeName(DocType t) {
    switch (t) {
    case DocType::Inbound:     return QStringLiteral("入库单");
    case DocType::Requisition: return QStringLiteral("领用单");
    case DocType::Scrap:       return QStringLiteral("报损单");
    case DocType::Stocktake:   return QStringLiteral("盘点单");
    case DocType::Return:      return QStringLiteral("退库单");
    case DocType::Opening:     return QStringLiteral("期初单");
    }
    return QStringLiteral("未知");
}

inline QString docNoPrefix(DocType t) {
    switch (t) {
    case DocType::Inbound:     return QStringLiteral("PK");
    case DocType::Requisition: return QStringLiteral("LY");
    case DocType::Scrap:       return QStringLiteral("BS");
    case DocType::Stocktake:   return QStringLiteral("PD");
    case DocType::Return:      return QStringLiteral("TK");
    case DocType::Opening:     return QStringLiteral("QC");
    }
    return QStringLiteral("XX");
}

} // namespace domain
