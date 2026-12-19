# Pinball Godot — 2.5D / 3D 迁移与演进路线图

本仓库是 [`sung1011/idea9_pinball`](https://github.com/sung1011/idea9_pinball)（骑士冲杀，v0.0.163）的 **Godot 4.4 + GDScript · 2.5D/3D 重制版本**。

设计原则：**逻辑确定性 100% 对齐原版，表现全面升级为 2.5D/3D 立体骑士锦标赛场**。

---

## 1. 架构映射（Web PixiJS → Godot 4.4 2.5D/3D）

| 层级 | `idea9_pinball` (TS / PixiJS) | `pinball_godot` (GDScript / Godot 4.4) | 说明 |
| --- | --- | --- | --- |
| 核心常量与坐标 | `src/core/constants.ts`, `arenaBounds.ts` | `scripts/core/constants.gd` | 逻辑平面 `(logic_x, logic_y)` → 3D 地面 `(x, 0, z)` |
| 实体状态 | `src/core/ballBody.ts` | `scripts/core/knight_body.gd` | 纯 `RefCounted` 状态，零 SceneTree 依赖 |
| 物理与碰撞 | `wallBounce.ts`, `physicsStep.ts`, `stallFences.ts` | `scripts/core/arena_physics.gd` | 3 轮迭代分离 + 圆角墙 / 胶囊柱 / 圆桩 / 圣坛铜钟 |
| 拼枪与能量 | `collisionDamage.ts`, `ultEnergy.ts` | `scripts/core/combat_damage.gd` | 枪刃胶囊 `1.42..2.24`、非对称冲刺、同帧拼枪压制 |
| 战马步态 | `warhorseGait.ts`, `openingCharge.ts` | `scripts/core/warhorse_gait.gd` | 三段步态（直道加速 / 压弯卸力 / 勒马掉头）+ 撞墙强拧提速 |
| 英雄技能 | `heroes/*Kit.ts`, `core/*Caster.ts` | `scripts/core/hook_caster.gd`（后续拆 `heroes/`） | 先完成钩刺全 4 技能 + 无畏冲锋必杀 |
| Bot AI | `src/core/simpleBot.ts` | `scripts/core/simple_bot.gd` | 提前量瞄准、残血/赏金选敌、玩法目标决策 |
| 对局会话 | `src/core/matchSession.ts`, `potionField.ts` | `scripts/core/match_session.gd`, `potion_field.gd` | 八杀 + 圣坛拔河双玩法完整闭环 |
| 3D 渲染与特效 | `src/render/*.ts` (Pixi 2D Canvas) | `scripts/view/arena_3d.gd`, `knight_3d.gd`, `battle_vfx_3d.gd` | 3D 球场光影、关节战马骑士、3D 技能预警/链条/冲击波 |
| UI 与音效 | `src/ui/*.ts`, `src/audio/*.ts` | `scripts/ui/battle_hud.gd`, `scripts/audio/sound_synth.gd` | 羊皮纸木框 HUD + 无外部依赖程序化 WAV 合成 |

---

## 2. 分阶段迁移里程碑

### ✅ Phase 0 — 可玩 2v2 垂直切片（当前版本 v0.1.0）
- [x] Godot 4.4 工程骨架与自动化无头测试（`tests/run_tests.gd`）
- [x] 迁移 `hero_avatars`、`hero_standees`、`skill_icons` 全部美术资产
- [x] 确定性物理核心、枪尖胶囊判定、非对称拼枪破势、三段战马步态
- [x] 钩刺（`hook`）完整技能组：钩矛 / 连刺×3 / 盾冲 / 蓄势 / 无畏冲锋必杀
- [x] 2.5D/3D 中世纪骑士锦标赛场地、程序化关节战马骑士、3D 技能预告与特效
- [x] 双玩法 2v2 闭环：**八杀**（折返圆桩 + 定时圣杯神符 + 赏金终结）与 **圣坛**（移动拔河圣坛 + 中央铜钟撞钟寸进）
- [x] 羊皮纸木框 HUD、2.5D/俯视双镜头切换、程序化战斗音效

### 🔜 Phase 1 — 全 10 英雄与四大底盘体系
按原版 `heroArchetype.ts` 的四大底盘（重装 `heavy` / 轻骑 `light` / 均衡 `balanced` / 异能 `arcane`）拆分 `scripts/core/heroes/`：
1. **均衡 / 异能优先**：`ring`（磁环：辉环/斥波/壁行/囚环/沉磁井）、`chain`（链生：愈链/盾脉/援勾/扰锋/均血）、`nail`（钉壳：甲垒/刺盾/顶冲/钉锚/铁壁必杀）
2. **高机动与博弈**：`arc`（闪弧）、`well`（井绳）、`mirror`（镜卫）
3. **重装与新锐**：`quake`（震锤）、`gale`（风镰）、`prism`（折星）
4. 每个英雄配专属 3D 武器外观（战锤、风镰、折星棱盾、圣镜等）+ 专属 3D 场地实体（困圈光牢、索桩、镜壁、弹力斜板）

### 🔜 Phase 2 — 玩法矩阵扩展
- **经典竞技**：`arenaBrawl`（破阵擂台）、`royalPolo`（皇家马球，3D 物理马球与球门网）、`kofDuel`（三骑车轮擂）
- **大地图镜头跟随**：`fourTeams`（四军争霸 + 烈焰缩圈）、`bounty8`（八骑赏金 Elo 悬赏）、`ironRoyale`（铁骑吃鸡空投构筑）
- **趣味娱乐**：`ironRally`（铁蹄狂飙竞速）、`bombTag`（炙弹传劫）、`royalPinball`（圣殿弹珠台）、`ringTilt`（疾驰挑金环）
- **PvE 战役**：新手引导 + 第 1–10 章 Boss 战（含第三人称/2.5D 镜头运镜与场地机关）

### 🔜 Phase 3 — 局外养成与 3D 视觉精修
- **局外大厅**：骑士花名册（展示已迁移的 10 张立绘 `hero_standees/`）、荣耀大道、双分支科技树、皇家马厩（合成坐骑 + 局内换乘）、铁匠铺装备锻造、`user://save.json` 持久化存档
- **3D 视觉升级**：
  - 将程序化 `Knight3D` 替换为 Blender 导出的低多边形 / 卡通 PBR `.glb` 骨骼模型与动画状态机（`AnimationTree`）
  - 添加中世纪卡通描边 / 边缘光（Rim + Toon Shader）、地面草丛 MultiMesh、马蹄轨迹 Decal 与 GPU 粒子
  - 移动端触控虚拟瞄准摇杆与自适应横屏 UI，支持 Android / iOS / Web / Desktop 多端导出
- **联机扩展**：依托纯确定性 `scripts/core/` 仿真层，后续可直接接入 Godot `ENetMultiplayerPeer` 或回滚帧同步（Rollback Netcode）实现真人 2v2 联机
