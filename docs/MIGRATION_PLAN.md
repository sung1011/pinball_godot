# Pinball Godot — 2.5D / 3D 迁移与演进路线图

本仓库是 [`sung1011/idea9_pinball`](https://github.com/sung1011/idea9_pinball)（骑士冲杀）的 **Godot 4.8 + GDScript · 2.5D/3D 完整重制版本（v1.0.0）**。

设计原则：**逻辑确定性 100% 对齐原版，表现全面升级为 2.5D/3D 立体骑士锦标赛场**。

---

## 1. 架构映射（Web PixiJS → Godot 4.8 2.5D/3D）

| 层级 | `idea9_pinball` (TS / PixiJS) | `pinball_godot` (GDScript / Godot 4.8) | 说明 |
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
- [x] Godot 4.8 工程骨架与自动化无头测试（`tests/run_tests.gd`）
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
- [x] **第 1–10 章 Boss 征途（`pve_ch1`–`pve_ch10`）**：每章独立剧情对白弹窗（开场/二阶段狂暴/通关尾声）、10 种章节专属机制（拔旗破防眩晕 / 磁暴涡流 / 圣泉回血 / 熔炉重甲 / 雷影瞬闪 / 峡谷绊索 / 圣镜折射 / 震岳岩震 / 青岚横风 / 三重星陨弹幕）、≤50% 血量二阶段狂暴护盾、3D 充能红圈轰击、顶部 Boss 血条与 S/A/B 战绩评级存档

### ✅ Phase 3 — 独立主大厅、局外养成、3D 卡通描边、移动端触控与局域网联机（v1.0.0）
- [x] **7 标签独立启动主大厅（`MainLobby`，`L` 键随时返回）**：启动呈现 3D 环绕全景球场之上的 `出战大厅` / `骑士战役` / `骑士团 & 科技树（全 10 英雄图鉴）` / `皇家马厩` / `铁匠铺` / `荣耀与悬赏` / `局域网联机` 完整大厅，并新增局内 **英雄必杀特写横幅（Ult Cut-In）**
- [x] **局外养成与持久化存档（`MetaProgression` + `user://save.json`）**：荣耀 7 段位、3 项每日悬赏、全 10 英雄双分支科技树、皇家马厩 6 匹战马（1★–3★ 合成与 3D 毛色染色）、铁匠铺 3 槽 × 5 阶锻造及 PvE 最佳评级存档
- [x] **Blender 4.0 雕刻级 3D 模型与 PBR 微表面材质全面重制**：
  - `tools/blender/`（`mesh_kit.py` / `build_heroes_glb.py` / `build_arena_props_glb.py`）生成全 10 位英雄关节 `.glb` 模型（`assets/models/heroes/hero_*.glb`）与 6 类中世纪战场机关 `.glb` 模型（`assets/models/props/*.glb`），完美保留 `NeckPivot` / `TailPivot` / `LegFL..HR` / `WingL/R` / `CapePivot` / `OrnamentSpin` / `WeaponRoot` 全部骨骼节点
  - `BattleMaterials`（`scripts/view/battle_materials.gd`）程序化合成 6 类无缝 `FastNoiseLite` 微表面法线贴图（`metal` / `cloth` / `organic` / `wood` / `stone` / `turf`），叠加 `DIFFUSE_TOON` + `SPECULAR_TOON` + 缘光（Rim）+ 反转法线黑墨描边 `ShaderMaterial`，并驱动阵营披挂色、皇家马厩毛色染色、Boss 暗金甲与武器尖端充能发光
  - `Arena3D` 场地草皮/石墙/橡木栏/旗帜全部接入 `BattleMaterials` 微表面法线，关键机关切换为 Blender 雕刻 `.glb`，边缘保留 160 丛低多边形草簇 `MultiMeshInstance3D` 单 DrawCall 渲染
  - `Knight3D` 优先加载 Blender `.glb` 英雄与雕刻金冠，并保留程序化模型作为优雅降级方案
- [x] **移动端触控适配**：左下角虚拟触控瞄准摇杆（`T` 键 / 工具栏一键开启），直接接入 `BattleController` 瞄准输入
- [x] **局域网联机大厅 + 帧同步（`NetSync` + `MainLobby` 联机页）**：内置创建/加入 `ENetMultiplayerPeer` 局域网房间界面、24 字节紧凑二进制输入帧实时收发与 FNV-1a 全场确定性状态校验码

### ✅ Phase 4 — WebGL2 部署、性能调优、架构模块化与视听打磨（P0 / P1 / P2 / P3）
- [x] **P0（Web 发布与兼容性）**：`NetSync` 增加 `WebSocketMultiplayerPeer` 与 Web 端 ENet 守卫、`index.pck` 压缩 70%（`12.01 MB → 3.60 MB`）、定制 `web/index_shell.html`、三档画质预设（`Q`）、`game_font.tres`（思源黑体 + Symbola 零缺字）与全屏自适应修复
- [x] **P1（渲染性能与稳定性）**：`BattleMaterials` GPU 共享静态材质缓存（首局命中率 65%+，复局 ~94%）、小部件选择性跳过描边、`F3` 性能监控浮层，彻底清除无头测试 0 报错 / 0 ObjectDB 泄漏
- [x] **P2（架构解耦与工程治理）**：本地校验升级至 **Godot 4.8.stable** 与 CI 对齐；`hook_caster.gd` 归位 `scripts/core/heroes/`；精简程序化兜底构造器（`1,130 → 246` 行）；`MatchSession` 拆出 `MatchRosterFactory` + `MatchWinRules`、`BattleHud` 拆出 `BattleHudModals`；`tests/run_tests.gd` 模块化为 `tests/suites/` 5 域套件并加入 **5 模式跨英雄确定性锁步回放矩阵** 与 `scripts/core/` 零未播种全局 RNG 审计
- [x] **P3（视听打磨、偏好持久化与 CI 门禁）**：`SoundSynth` 新增零包体增量程序化中世纪多利亚战乐循环 BGM、奔袭动态马蹄声、UI 轻敲音效与独立音量控制；`MetaProgression` v3 持久化全部玩家偏好（画质/镜头/音频/震动/顿帧/智能施法/上次英雄与玩法，完全兼容 v2 旧档）；新增 `O`/`F2` 系统设置与单人自动暂停弹窗、**技能智能施法（一键直放）**与单人高燃微顿帧（联机锁步自动旁路）；`web/index_shell.html` 增加全屏切换按钮、轮播提示与 PWA 移动元信息；重编 `noto_sans_sc_game.otf` 保持 0 缺字并内置 `game_font.tres` 自动化字形单测；双 GitHub Actions 升级至 Node24 原生 Actions（`checkout@v7`/`cache@v6`/`configure-pages@v6`/`upload-pages-artifact@v5`/`deploy-pages@v5`）并强化零 `ERROR:` / 零泄漏 CI 门禁

---

## 3. 自动化验证状态

- **测试套件**：`tests/run_tests.gd` + `tests/suites/*.gd`（Godot 4.8.stable Headless）
- **当前结果**：**`Passed: 307 | Failed: 0`**（0 报错 / 0 泄漏 / 0 缺字，覆盖核心物理与底盘、全 10 英雄技能、Blender GLB 骨架与共享材质缓存、精简兜底构造器、Web 字库字形完整性、全 12 玩法、11 关 PvE 专属机制与剧情评级、7 标签主大厅与 `BattleHudModals` 设置暂停弹窗、程序化 BGM/马蹄音效、智能施法与微顿帧联机旁路、局外养成 v3 偏好存档、ENet/WebSocket 联机、5 模式确定性锁步回放矩阵、核心零全局 RNG 静态检查及 `main.tscn` 全场景集成切换）
