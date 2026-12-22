# 卡牌战斗框架 · Card Battle Framework

**一个面向 Godot 4 的数据驱动回合制卡牌战斗核心。**

[![CI](https://github.com/mzy-sky/A-Wuxia-Dream-An-Open-Source-Turn-Based-Card-Battle-Game-Development-Framework/actions/workflows/ci.yml/badge.svg)](https://github.com/mzy-sky/A-Wuxia-Dream-An-Open-Source-Turn-Based-Card-Battle-Game-Development-Framework/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

> English README: [README.md](README.md)

> **完整游戏参考实现**：[《一个武侠梦》A Wuxia Dream](https://github.com/mzy-sky/A-Wuxia-Dream) — 同一战斗设计的完整开源 2D 像素武侠卡牌游戏（Windows / Android / Godot 4 / MIT）；[游戏 README](https://github.com/mzy-sky/A-Wuxia-Dream#readme) · [v2.0.0 发行](https://github.com/mzy-sky/A-Wuxia-Dream/releases/tag/v2.0.0)。

本仓库是从一款卡牌对战游戏开发过程中抽离、重构并清理出来的**核心战斗逻辑层**，供其他开发者更低成本地制作回合制卡牌对战游戏。它**不包含**原游戏的卡牌、敌人、角色、剧情、美术、音频、UI 界面、经济/养成、存档、联网等上层内容。

## 它解决什么

- **纯逻辑**：所有类只继承 `RefCounted`，不依赖场景树、autoload、资源或全局状态，可在工具脚本、服务端、无头测试中直接运行。
- **数据驱动**：卡牌、敌人由你提供的 Dictionary 定义；`CardBattleContent.validate()` 在开局前报告完整错误。
- **可复现、可恢复**：一个 seed 决定洗牌；`serialize()` 保存完整状态与随机数游标，经过 JSON 后可无损恢复并继续推演。
- **封装严谨**：只通过 `start_battle / play_card / end_turn` 三个动作改变状态；失败动作不改任何状态；`get_state()` 返回深拷贝；`get_view(side)` 隐藏对方私有牌堆。
- **内容表达力**：9 种效果操作、10 种条件、多段攻击、状态层数、卡牌打出条件、消耗与衍生牌。
- **敌人意图导演**：循环 pattern + 条件 specials + 伤害预估。
- **信号与结构化事件**：每个动作返回 `CardBattleResult`，并通过信号发出适合 UI/日志/分析的事件。
- **MIT、零依赖**：复制一个文件夹即可使用。

## 一分钟试跑

```bash
git clone https://github.com/mzy-sky/A-Wuxia-Dream-An-Open-Source-Turn-Based-Card-Battle-Game-Development-Framework.git
cd A-Wuxia-Dream-An-Open-Source-Turn-Based-Card-Battle-Game-Development-Framework

godot --headless --path . --import
godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . --script res://examples/demo_battle.gd
```

测试：`SUMMARY: 341 PASS, 0 FAIL`；演示脚本会自动打完一场对局并打印日志。

## 用它做你的游戏

把 `addons/card_battle_framework/` 复制进你的 Godot 项目，然后：

```gdscript
var content := CardBattleContent.from_dict(your_content_dictionary)
var errors := content.validate()
if not errors.is_empty():
    push_error(str(errors)); return

var engine := CardBattleEngine.new(content)
engine.state_changed.connect(func(snapshot): render(snapshot))
engine.event_emitted.connect(func(event): play_effects(event))
engine.battle_ended.connect(func(winner): end_screen(winner))

var result := engine.start_battle({
    "seed": 42,
    "enemy_id": "training_guard",
    "player": {"name": "Apprentice", "max_hp": 40, "start_deck": ["strike", "strike", "guard", "jab"]},
})
# 出牌：engine.play_card(uid)  结束回合：engine.end_turn()
# 合法动作：engine.get_legal_actions() / get_playable_card_uids()
```

完整内容 schema 见 [docs/CONTENT_SCHEMA.md](docs/CONTENT_SCHEMA.md)；架构、状态机与不变量见 [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)；接口与事件见 [docs/API_REFERENCE.md](docs/API_REFERENCE.md)；手把手教程见 [docs/QUICKSTART.md](docs/QUICKSTART.md)。

## 内置规则速览

- 1v1：玩家 0 号位用牌堆；敌人 1 号位按意图模式行动。
- 回合开始顺序：Block 清零 → Regen → Poison → Stun 跳过 → 抽 `draw_per_turn` 张 → 回满能量。
- 伤害：`max(0, 基础 + 力量)` → 虚弱 `×0.75` → 易伤 `×1.5`，再以护盾抵挡。
- 6 种状态：strength / weak / vulnerable / poison / regen / stun；详情见内容 schema。
- 抽牌堆顶 = 数组末尾；抽牌堆空时把弃牌堆洗回；手牌上限时停止抽牌。
- 9 种效果：damage / block / heal / apply_status / draw / gain_energy / cleanse / lose_hp / add_card。
- 敌人 special 优先于循环 pattern，同一意图不会连续选两次；被眩晕时意图保留。
- 快照经 JSON 往返后仍保持整数类型，随机数游标一并保存。

## 仓库边界

| 在框架里 | 不在框架里（属于游戏层） |
|---|---|
| 战斗状态机、抽弃消耗牌堆、伤害与状态 | 具体卡牌/敌人/角色/剧情内容 |
| 内容校验、条件与效果、敌人意图 | 美术、音频、字体、UI 场景 |
| 可复现随机数、快照恢复、结构化事件 | 商城、打造、秘境、周目等外围系统 |
| 341 条自动化测试与通用示例内容 | 存档档案、账号、网络对战 |

## 安全与质量

- CI 在每次 push/PR 上执行 `--import`、测试与演示；所有 GitHub Actions 均固定完整 commit SHA，采用最小权限。
- 启用 CodeQL（actions）、OpenSSF Scorecard、Dependabot、secret scanning / push protection、私有漏洞报告与 main 分支保护。
- 仓库内有 `tools/check_public_repo.py` 公共仓库卫生/密钥扫描脚本，CI 运行失败即阻断。
- 漏洞报告方式见 [SECURITY.md](SECURITY.md)，扫描与脱敏记录见 [docs/SECURITY_AUDIT.md](docs/SECURITY_AUDIT.md)。

## 生态

- **[《一个武侠梦》A Wuxia Dream](https://github.com/mzy-sky/A-Wuxia-Dream)** — 完整游戏：源码、原创美术/音频、完整 UI 与内容数据、Windows/Android 发行；本框架即从其战斗核心抽离。
- **Card Battle Framework** — 本仓库：无游戏内容的可复用战斗核心，含 341 条测试与文档。两者均 MIT，互相链接。

## 许可

[MIT](LICENSE) © 2026 MZY。可商用、可私有使用；保留版权与许可声明即可。仓库不含第三方美术、音频、字体或原游戏内容。
