# 2026-12-08 审查与方向讨论

这份审查针对 `0b05d38` 时的仓库，全程只读，没有构建：审查用的机器上没有 Xcode。

| 文件 | 内容 |
| :--- | :--- |
| [00-verdict.md](00-verdict.md) | 裁判结论：两条路线各自站不住的地方、推荐的走法、30 天计划、必修的 5 件事 |
| [01-code.md](01-code.md) | 代码与工程：完成度、确认过的 bug（带文件:行号）、上架缺口、两条路线下各自能复用什么 |
| [02-product.md](02-product.md) | 产品与体验：从 TikTok 点进来的用户视角，看到价值的路径、认知负担、留存、可分享性 |
| [03-market.md](03-market.md) | 市场：美国占星/灵性类 App 的收入与模式，AI 进入后这个品类的变化，定价，带来源链接 |
| [04-app-review-and-compliance.md](04-app-review-and-compliance.md) | 上架与合规：审核指南 4.3(b)、订阅、心理健康相邻风险、宗教内容、新加坡主体 |
| [05-route-A-simplify-plus-llm.md](05-route-A-simplify-plus-llm.md) | A 路线（简化 + 大模型）的最强论证 |
| [06-route-B-ritual-local.md](06-route-B-ritual-local.md) | B 路线（仪式 + 纯本地）的最强论证 |

## 当时的结论

- 两条路线都不原样走。要切开的是"仪式"和"算命"，不是界面复杂还是简单。
- 最大的风险是审核指南 4.3(b)（算命类饱和），开发量反而是次要的。
- 今日运程只有 11 种句子，同一用户第 10 天就会重复。
- 必修的问题：
  - 书主页上的 Restore purchases 点了没反应；
  - 安全词检查漏掉 kms、unalive 等常见写法；
  - 凌晨 4 点换日只对守誓生效，星盘和符纸没有跟着换；
  - onboarding 问题的答案存下了，但没有任何地方读取；
  - 四条心咒没有核实。

后续的方向讨论：
- [07-selling-point.md](07-selling-point.md)：卖点（说法、破法、护法），以及 2026-12-08 定下的四条：肯定的断、不要今日运程、按次包不包月、专名意译。
- [08-the-asking.md](08-the-asking.md)："问"这一步的交互。
- [09-the-opening.md](09-the-opening.md)：开场。先暖场，说几句必中的话；再请护法：报生辰、拂尘、点睛、按印。生肖不出现，只在后台用来定守护尊。
- [10-the-old-rules.md](10-the-old-rules.md)：老规矩。把"断"做成固定骨架：64 支签按梅花法起，五等都不是凶；挡名、断语、松动的晚上、六种破法都由规则定，模型只填两格。研究的完整笔记在 [10a-research-notes.md](10a-research-notes.md)。
- [11-the-web-prototype.md](11-the-web-prototype.md)：网页原型。"第一次"的完整流程；服务端的匿名账号、邀请和鉴权，模型只从服务器走；存什么、不存什么；上线前必须处理的风险；要量的数。
