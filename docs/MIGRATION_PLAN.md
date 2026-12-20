# Pinball Godot — 2.5D / 3D 迁移与演进路线图

本仓库是 [`sung1011/idea9_pinball`](https://github.com/sung1011/idea9_pinball)（骑士冲杀）的 **Godot 4.4 + GDScript · 2.5D/3D 完整重制版本（v1.0.0）**。

设计原则：**逻辑确定性 100% 对齐原版，表现全面升级为 2.5D/3D 立体骑士锦标赛场**。

---

## 1. 架构映射（Web PixiJS → Godot 4.4 2.5D/3D）

| 层级 | `idea9_pinball` (TS / PixiJS) | `pinball_godot` (GDScript / Godot 4.4) | 说明 |
| --- | --- | --- | --- |
| 核心常量与坐标 | `src/core/constants.ts`, `arenaBounds.ts` | `scripts/core/constants.gd` | 逻辑平面 `(logic_x, logic_y)` → 3D 地面 `(x, 0, z)` |
| 实体状态 | `src/core/ballBody.ts` | `scripts/core/knight_body.gd` | 纯 `RefCounted` 状态，支持 Boss 缩放与战马毛色染色 |
| 物理与碰撞 | `wallBounce.ts`, `physicsStep.ts`, `stallFences.ts` | `scripts/core/arena_physics.gd` | 3 轮迭代分离 + 圆角墙 / 胶囊柱 / 圆桩 / 熔岩坑 / 球门 / 赛道岩岛 |
| 拼枪与能量 | `collisionDamage.ts`, `ultEnergy.ts` | `scripts/core/combat_damage.gd` | 枪刃胶囊 `1.42..2.24`、非对称冲刺、同帧拼枪压制与全英雄普攻联动 |
| 战马步态 | `warhorseGait.ts`, `openingCharge.ts` | `scripts/core/warhorse_gait.gd` | 三段步态 + 四大底盘差异化操控 + 撞墙强拧提速 |
| 全 10 英雄技能 | `heroes/*Kit.ts`, `core/*Caster.ts` | `scripts/core/heroes/*` + `arena_fields.gd` | 全 10 位英雄 50 技能与 11 类 3D 场地物理实体 |
| 玩法与 PvE 战役 | `src/core/modes/*`, `pveCampaign*` | `scripts/core/modes/*` | 全 12 大 PvP/娱乐玩法 + 11 关 PvE Boss 战役 |
| 局外养成与存档 | `src/meta/*`, `localStorage` | `scripts/core/meta/meta_progression.gd` | 段位、悬赏、科技树、皇家马厩、铁匠铺与 `user://save.json` |
| 联机同步底座 | — | `scripts/net/net_sync.gd` | 二进制输入帧封包、FNV-1a 状态校验码、`ENetMultiplayerPeer` LAN 封装 |
| 3D 渲染与特效 | `src/render/*.ts` (Pixi 2D Canvas) | `scripts/view/arena_3d.gd`, `knight_3d.gd`, `battle_vfx_3d.gd` | MultiMesh 草簇、Rim 卡通高光、Boss 金冠、坐骑毛色与 3D 技能预警 |
| UI、触控与音效 | `src/ui/*.ts`, `src/audio/*.ts` | `scripts/ui/battle_hud.gd`, `meta_modals.gd`, `scripts/audio/sound_synth.gd` | 羊皮纸木框 HUD、选将/玩法/战役/养成弹窗、触控摇杆与程序化 WAV 音效 |

---

## 2. 分阶段迁移里程碑（全部完成 · v1.0.0）

### ✅ Phase 0 — 可玩 2v2 垂直切片（v0.1.0）
- [x] Godot 4.4 工程骨架与自动化无头测试（`tests/run_tests.gd`）
- [x] 迁移 `hero_avatars`、`hero_standees`、`skill_icons` 全部美术资产
- [x] 确定性物理核心、枪尖胶囊判定、非对称拼枪破势、三段战马步态
- [x] 钩刺（`hook`）完整技能组与双玩法 2v2 闭环（八杀 + 圣坛）
- [x] 2.5D/3D 中世纪骑士锦标赛场地、程序化关节战马骑士、羊皮纸 HUD 与程序化战斗音效

### ✅ Phase 1 — 全 10 英雄与四大底盘体系（v0.2.0）
- [x] **统一抽象与底盘**：`HeroCatalog`、`HeroCaster`、四大底盘数值（`heavy` / `light` / `balanced` / `arcane`）接入全物理与战斗管线
- [x] **全 10 英雄技能闭环**：`hook`、`ring`、`chain`、`nail`、`arc`、`well`、`mirror`、`quake`、`gale`、`prism`
- [x] **3D 表现与选人**：全 10 英雄专属 3D 武器与徽饰、11 类 3D 场地物理实体、10 英雄花名册弹窗（`C` / `Tab`）与全英雄 Bot AI

### ✅ Phase 2A & 2B — 全 12 种 PvP & 娱乐玩法矩阵 + 3 档跟随镜头（v0.4.0）
- [x] **经典竞技（5 种）**：`eight_kill`（八杀）、`control_point`（圣坛拔河）、`arena_brawl`（破阵擂台）、`royal_polo`（皇家马球）、`kof_duel`（三骑车轮擂）
- [x] **大混战与生存（3 种）**：`four_teams`（四军争霸 2v2v2v2）、`bounty_8`（八骑赏金）、`iron_royale`（铁骑吃鸡）
- [x] **趣味娱乐（4 种）**：`bomb_tag`（炙弹传劫）、`ring_tilt`（疾驰挑金环）、`iron_rally`（铁蹄狂飙）、`royal_pinball`（圣殿弹珠台）
- [x] **三镜头系统（`V`）**：`2.5D 全景` / `2.5D 跟随` / `俯视`

### ✅ Phase 2C — PvE 骑士战役模式（v1.0.0）
- [x] **新手引导（`pve_tutorial`）**：三步交互式训练（撞毁木靶 → 释放技能 → 击败校场总教官）
- [x] **第 1–10 章 Boss 征途（`pve_ch1`–`pve_ch10`）**：对应全 10 位英雄的巨型首领、随从阵型、≤50% 血量二阶段狂暴（护盾 + 极速/伤害提升）、3D 充能红圈范围轰击预警、可摧毁场边能量塔回血充能、顶部 Boss 血条与首通赏金

### ✅ Phase 3 — 局外养成、3D 视觉升级、移动端触控与联机底座（v1.0.0）
- [x] **局外养成与持久化存档（`MetaProgression` + `MetaModals` + `user://save.json`）**：
  - 荣耀大道 7 大段位奖杯体系 + 3 项自动追踪每日悬赏
  - 全 10 英雄双分支科技树（锋锐 / 铁骑，Lv.0–3）
  - 皇家马厩 6 匹战马（1★–3★ 合成升星，装备后实时同步 3D 战马毛色与局内属性）
  - 铁匠铺 3 槽 × 5 阶品质装备锻造（普通 → 神话）
- [x] **3D 视觉精修**：
  - `KnightMountBuilder` + `KnightRiderBuilder` 全 10 英雄定制 3D 坐骑（白战马/银霜灵鹿/黄金狮鹫/黑铁战猪/暗影黑豹/巨角盘羊/晶钻独角兽/青铜战犀/青岚天马/星穹紫猞猁）、定制面容发饰与副手、飘扬披风、动态羽翼、自转饰件及 10 把标志性武器
  - `Arena3D` 场地边缘 160 丛低多边形草簇 `MultiMeshInstance3D` 单 DrawCall 渲染
  - `Knight3D` PBR 卡通边缘高光（`rim_enabled`）、Boss 巨型缩放、暗金首领甲、永久旋转金冠（Boss & 4★+ 赏金王）与坐骑毛色实时染色
  - `BattleVfx3D` PvE 能量塔/训练木靶、Boss 地面充能红圈预警与狂暴/轰击/破塔爆发特效
- [x] **移动端触控适配**：左下角虚拟触控瞄准摇杆（`T` 键 / 工具栏一键开启），直接接入 `BattleController` 瞄准输入
- [x] **联机帧同步底座（`NetSync`）**：24 字节紧凑二进制输入封包/解包、FNV-1a 全场确定性状态校验码（已通过双会话 60 帧零误差校验）、`ENetMultiplayerPeer` LAN 主机/客户端开房接口

---

## 3. 自动化验证状态

- **测试套件**：`tests/run_tests.gd`（Godot 4.4.1 Headless）
- **当前结果**：**`Passed: 214 | Failed: 0`**（覆盖坐标映射、四大底盘、物理碰撞、战马步态、全 10 英雄技能与定制 3D 骨架、全 12 玩法、11 关 PvE 战役、局外养成持久化存档、联机确定性校验及 `main.tscn` 全场景实时切换）
