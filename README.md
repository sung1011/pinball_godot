# pinball_godot — 骑士冲杀 2.5D / 3D (Godot 4.8)

**🌐 在线试玩（GitHub Pages · WebGL2）**：https://sung1011.github.io/pinball_godot/

[`idea9_pinball`](https://github.com/sung1011/idea9_pinball)（骑士冲杀）的 **Godot 4.8 + GDScript · 2.5D/3D 完整重制版（v1.0.0）**。

保留原版极具手感的确定性战马惯性物理、枪尖单向穿刺与非对称拼枪压制机制，并在 Godot 4.8 中完整重建为集 **全 10 位英雄 × 全 12 大 PvP/娱乐玩法 × 11 关 PvE Boss 战役 × 局外养成存档 × 3D 视觉升级 × 触控摇杆 × 联机帧同步底座** 于一体的 2.5D/3D 中世纪骑士锦标赛场。

## 当前版本（v1.0.0 · 全部迁移计划 100% 完成）

- **纯确定性仿真核心（`scripts/core/`）**：
  - `43.45 × 20` 逻辑场地、圆角围栏、3 轮迭代分离碰撞、撞墙后 `0.3s` 强拧借力折返
  - 枪刃胶囊单向判定 + 中距先手穿刺 + 非对称有效冲刺伤害（`1.6×己 + 0.4×敌`）+ 同帧拼枪破势压制 + 英雄专属普攻联动
  - 三段战马运动学（直道加速 / 中角压弯卸力 / 大角勒马急刹回旋）+ 四大底盘（重装 `heavy` / 轻骑 `light` / 均衡 `balanced` / 异能 `arcane`）差异化血量、质量、半径、极速与转向手感
- **全 10 位英雄完整技能组 + 必杀 + 场地实体（`scripts/core/heroes/` & `arena_fields.gd`）**：
  - **均衡底盘**：**钩刺（`hook`）**（钩矛/连刺/盾冲/蓄势/无畏冲锋）、**井绳（`well`）**（索爆/易位/物理索桩/绊马回索/天罗蛛网）
  - **重装底盘**：**钉壳（`nail`）**（甲垒/刺盾反击/霸体顶冲/钉锚/铁壁撼地）、**震锤（`quake`）**（动量摆锤/裂地减速带/腾空踏岳/怒铠/陨星贯阵）
  - **轻骑底盘**：**闪弧（`arc`）**（侧闪绕背/掠刃淬毒/回印引爆/雷影虚影/千雷穿影）、**风镰（`gale`）**（回旋双斩旋镰/顺风滑轨/燕返折跃/游走龙卷/暴风骑阵）
  - **异能底盘**：**磁环（`ring`）**（辉环/斥波撞壁/壁行超导/物理囚环/沉磁井）、**链生（`chain`）**（愈链/盾脉吸血/援勾/扰锋沉默/圣链均血）、**镜卫（`mirror`）**（折光记账/反照光束/裂镜/物理镜壁/圣镜棱光）、**折星（`prism`）**（折射飞梭/锁舵镖/物理弹力斜板/弹壁星棱/星轨台球连弹）
- **原版全 12 种 PvP & 娱乐玩法 100% 迁移（`scripts/core/modes/`，按 `M` 打开玩法大厅随时切换）**：
  - **经典竞技（5 种）**：**八杀（`eight_kill`）**、**圣坛（`control_point`）**、**破阵擂台（`arena_brawl`）**、**皇家马球（`royal_polo`）**、**三骑车轮擂（`kof_duel`）**
  - **大混战与生存（3 种）**：**四军争霸（`four_teams` · 2v2v2v2）**、**八骑赏金（`bounty_8`）**、**铁骑吃鸡（`iron_royale`）**
  - **趣味娱乐（4 种）**：**炙弹传劫（`bomb_tag`）**、**疾驰挑金环（`ring_tilt`）**、**铁蹄狂飙（`iron_rally`）**、**圣殿弹珠台（`royal_pinball`）**
- **独立启动主大厅（`scripts/ui/main_lobby.gd`，按 `L` 随时返回/切出）**：
  - 启动即进入 3D 环绕全景镜头之上的 **7 标签中世纪锦标赛主大厅**：`出战大厅` / `骑士战役 (11关)` / `骑士团 & 科技树（全 10 英雄图鉴）` / `皇家马厩` / `铁匠铺` / `荣耀与悬赏` / `局域网联机`
  - 局内释放必杀技自动触发 **英雄必杀特写横幅（Ult Cut-In）**，结算出战支持一键重开或返回大厅
- **PvE 骑士战役（`scripts/core/modes/pve_campaign_mode.gd`，按 `P` 或大厅战役页进入）**：
  - **新手引导（`pve_tutorial`）**：三步交互式训练（撞毁木靶 → 释放技能 → 击败校场总教官）
  - **第 1–10 章 Boss 征途（`pve_ch1`–`pve_ch10`）**：每章配备 **专属开场/二阶段狂暴/战败剧情对白弹窗**、**10 种章节独有机制**（拔旗破防眩晕 / 磁暴涡流 / 圣泉回血 / 熔炉重甲 / 雷影瞬闪 / 峡谷绊索 / 圣镜折射 / 震岳岩震 / 青岚横风 / 三重星陨弹幕）与 **S / A / B 战绩评级存档**
- **局外养成与持久化存档（`scripts/core/meta/meta_progression.gd` + `scripts/ui/meta_modals.gd`，按 `U` 打开养成大厅）**：
  - **荣耀大道与每日悬赏**：青铜骑士 → 荣耀王者 7 大段位奖杯体系 + 3 项自动追踪每日悬赏
  - **全 10 英雄双分支科技树**：锋锐（伤害）/ 铁骑（生命与极速）各 Lv.0–3 永久强化
  - **皇家马厩（6 匹中世纪名驹）**：支持 1★–3★ 合成升星，默认保留英雄原生坐骑外观，装备特殊名驹后实时同步 3D 战马毛色与属性
  - **铁匠铺装备锻造**：骑士长枪 / 板甲胸铠 / 精钢马蹄 3 槽 × 5 阶品质（普通 → 神话）
  - **本地持久化**：自动读写 `user://save.json`（含 PvE 最佳 S/A/B 评级）
- **Blender 4.0 雕刻级 3D 战斗模型、材质细节增强、移动端触控与局域网联机**：
  - **Blender 4.0 可复现 Python 建模管线（`tools/blender/` → `assets/models/`）**：使用 Blender 4.0 `bmesh` 曲面放样/旋转成型雕刻全 10 位英雄关节 `.glb` 模型（`assets/models/heroes/hero_<id>.glb`：含专属定制坐骑、骑士双臂/靴甲/发须/头盔/褶皱披风/副手与 10 把标志性武器）以及 6 类中世纪战场机关 `.glb` 模型（`assets/models/props/*.glb`：圣殿铜钟、比武立柱、浮雕石柱、皇家金冠、圣杯药瓶、弹珠铜铃缓冲器）
  - **PBR 微表面法线 + 卡通黑边描边材质引擎（`scripts/view/battle_materials.gd`）**：程序化生成 6 类无缝 `NoiseTexture2D` 微表面法线贴图（锻钢 `metal` / 织布 `cloth` / 毛皮 `organic` / 橡木 `wood` / 石砌 `stone` / 赛场草皮 `turf`），叠加 `DIFFUSE_TOON` + `SPECULAR_TOON` + 轮廓缘光（Rim）+ 反转法线黑墨描边 `ShaderMaterial`，同时支持阵营披挂色、皇家马厩毛色染色、Boss 暗金甲与武器尖端充能发光实时驱动
  - `MultiMeshInstance3D` 单 DrawCall 场地边缘 160 丛 3D 草簇、Boss 放大体型与 Blender 雕刻旋转金冠
  - **移动端虚拟触控瞄准摇杆（按 `T` 开启/关闭）**：左下角拖拽瞄准，无缝接入 `BattleController` 输入管线
  - **完整局域网联机大厅 + 帧同步（`scripts/net/net_sync.gd` + `MainLobby` 联机标签页）**：支持一键创建/加入 `ENetMultiplayerPeer` 局域网房间、24 字节紧凑二进制输入帧广播与实时 FNV-1a 全场确定性校验

## 快速开始

1. 安装 **Godot 4.8**（或更高 4.8.x 稳定版）。
2. 在 Godot 项目管理器中导入本仓库根目录的 `project.godot`。
3. 点击右上角 **运行（F5）**，主场景 `res://scenes/main.tscn` 启动进入主大厅，选择英雄与玩法即可出战。

### 重新生成 Blender 3D 模型（可选）

仓库已内嵌导出的全部 16 个 `.glb` 模型，无需安装 Blender 即可直接运行 Godot。若需二次迭代造型，可在安装 Blender 4.0+ 后执行：

```bash
blender -b -P tools/blender/build_heroes_glb.py
blender -b -P tools/blender/build_arena_props_glb.py
```

### 操作说明

| 操作 | 功能 |
| --- | --- |
| **移动鼠标 / 左下触控摇杆** | 引导战马转向与直道加速，控制武器尖端朝向与落点技能坐标 |
| **`1` / `2` / `3` / `4`** | 当前英雄四普通技能（按一次进瞄准预览，再按同键或左键释放） |
| **`5` 或 `空格`** | 满 100 能量释放英雄必杀技（触发必杀特写横幅） |
| **`L` / 右上大厅按钮** | 打开或返回「7 标签中世纪主大厅」（出战/战役/骑士图鉴/马厩/铁匠铺/荣耀/联机） |
| **`C` / `Tab` / 左下头像** | 打开「10 英雄骑士花名册」查看底盘与技能并换将出战 |
| **`M` / 右上玩法按钮** | 打开「12 大玩法大厅」即时切换任意竞技或娱乐模式 |
| **`P` / 右上战役按钮** | 打开「PvE 骑士战役」选择新手引导或第 1–10 章 Boss 关 |
| **`U` / 右上养成按钮** | 打开「养成大厅」（荣耀段位与悬赏 / 英雄科技树 / 皇家马厩 / 铁匠铺） |
| **`T` / 右上触控按钮** | 开启或关闭移动端虚拟触控瞄准摇杆 |
| **`[` / `]`** | 在 10 位英雄间一键快速轮换 |
| **鼠标左键** | 确认释放瞄准中的技能 / 提前触发蓄势、壁行或盾脉 / 跳过倒计时 |
| **鼠标右键 / `Esc`** | 取消技能瞄准 / 关闭弹窗 / 跳过倒计时 |
| **`R`** | 立即重开本局 |
| **`V`** | 循环切换「2.5D 全景 / 2.5D 跟随 / 经典俯视」三档镜头 |
| **`Q` / 顶栏画质按钮** | 循环切换「低 / 中 / 高」三档画质（实时开关阴影、描边、法线与泛光，自动保存） |
| **`O` / `F2` / 设置按钮** | 打开系统设置弹窗（单人局内自动暂停；支持调节战乐 BGM/音效音量、智能施法一键直放、震动与微顿帧，并持久化至本地存档） |
| **`F3`** | 开关性能监控浮层（实时显示 FPS、DrawCalls、三角面数与材质共享率） |
| **`H` / `F1` / 右上 `?`** | 打开或关闭玩法与操作说明 |

## 运行自动化无头测试

使用 Godot 4.8 命令行可无界面校验全部物理、拼枪公式、战马步态、全 10 英雄 Blender GLB 骨架与 `BattleMaterials` 共享材质缓存/选择性描边、精简兜底构造器、三档画质实时切换、场地道具 GLB、全 12 玩法、11 关 PvE 专属机制与剧情对白、7 标签主大厅（含 Web 端 WebSocket 联机守卫）、`BattleHudModals` 局内弹窗与单人设置暂停、智能施法与微顿帧联机旁路、程序化中世纪 BGM/马蹄音效、`game_font.tres` 中文字形完整性、局外养成 v3 偏好存档、ENet/WebSocket 联机主机、**5 模式跨英雄确定性锁步回放矩阵** 与 `scripts/core/` 零未播种全局 RNG 审计（**307 项断言 · 0 报错 · 0 内存泄漏**）：

```bash
godot --headless --path . --import
godot --headless --path . -s tests/run_tests.gd
```

## 目录结构

```text
pinball_godot/
├── project.godot
├── export_presets.cfg        # Godot 4.8 单线程 WebGL2 导出预设
├── web/index_shell.html      # 定制中世纪风格 HTML5 加载页与移动端触控/横屏适配
├── assets/
│   ├── fonts/                # 精简内嵌思源黑体 + Symbola 符号字集（WebGL 零缺字）
│   ├── models/
│   │   ├── heroes/           # Blender 4.0 雕刻导出的全 10 位英雄关节 .glb 模型（按材质合批）
│   │   └── props/            # Blender 4.0 雕刻导出的 6 类中世纪战场机关 .glb 模型
│   └── textures/             # 迁移自 idea9_pinball 的英雄头像、立绘与技能图标
├── tools/blender/            # Blender 4.0 可复现 Python bmesh 建模与 GLB 导出脚本
├── docs/MIGRATION_PLAN.md    # 全量迁移与架构演进路线图
├── scenes/
│   ├── main.tscn             # 主入口场景
│   ├── world/                # Arena3D 与 Knight3D 场景
│   └── ui/                   # BattleHud 场景
├── scripts/
│   ├── core/                 # 纯确定性 GDScript 仿真层（无渲染依赖，含 MatchRosterFactory / MatchWinRules）
│   │   ├── heroes/           # 全 10 位英雄技能控制器（含 hook_caster.gd）与目录
│   │   ├── modes/            # 12 大 PvP/娱乐玩法 + 11 关 PvE 战役（专属机制/对白/评级）
│   │   └── meta/             # 局外养成与 user://save.json 持久化管理
│   ├── net/                  # NetSync 二进制输入帧、确定性校验码、ENet LAN 与 WebSocket 联机
│   ├── audio/                # 程序化战斗音效合成器
│   ├── view/                 # 3D 场景、Blender GLB 绑定、BattleMaterials 共享材质/三档画质引擎与精简兜底构造器
│   └── ui/                   # 7 标签主大厅（MainLobby）、羊皮纸 HUD、BattleHudModals、对白/必杀特写与触控摇杆
└── tests/
    ├── run_tests.gd          # 无头测试统一入口与 main.tscn 实时集成测试（307 项断言 · 0 报错 · 0 泄漏）
    └── suites/               # 5 个分域测试套件（核心物理 / 10 英雄 / 12+11 玩法 / 成长联机与锁步矩阵 / 3D 渲染）
```

完整里程碑记录请查看 [docs/MIGRATION_PLAN.md](docs/MIGRATION_PLAN.md)。
