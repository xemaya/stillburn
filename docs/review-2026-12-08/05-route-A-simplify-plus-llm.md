# A 路线（简化交互 + 大模型 + 后端）：最强论证

## 结论

1. **A 能赢，只有一种做法：做成"会回信的睡前清空仪式"，而不是"AI 占星师/聊天机器人"。** 这条路要砍掉的是书壳和读盘，不是仪式。烧符和按印要留下，它们是用户把话交给模型的输入手势。开放式对话、每日运势、心咒都不做。如果要的是纯版 A（聊天 App，没有仪式），我不替它辩护，理由见第 6 节：Starla 式的流失、SB 243、ChatGPT 的替代。
2. **A 的核心论据不在"AI 更潮"，在 B 的内容经济撑不起 $6.99/周。** B 的情况：
   - 每晚的"怎么待"只有 11 句，第 10 天起逐字重复（`Core/Readings.swift:38-60`，`Core/Mansions.swift:158-164`）。
   - 付费墙前的"专属镜子"由生肖年决定，2000 年和 2001 年出生的人读到的完全一样（`data/guardians.json:4-17`）。
   - onboarding 那个问题的答案存了，却从来没被读过（`Core/AppStore.swift:256-258` 只写不读）。

   A 让每个人每晚都拿到一段只属于自己的回应。按 Claude Sonnet 5.5 计价，**每个活跃订阅者每月约 $0.15**。
3. **代价要说清楚。** 比 B 多大约 8–12 人天，首批付费用户晚 1–2 周。"不上传、不收集"这个卖点要改成"会发给 AI 读，但我们不存"。还要承担 SB 243 和危机处置的合规工作。另外，美国市场没有任何证据证明 AI 日记加仪式这个品类能跑出大体量（见第 6 节）。
4. **用数据决定，不靠争论。** 第一天就做一个对照组：一半用户拿到 LLM 回信，一半拿到预写的回应。如果第 7 天的回访差距不到 5 个百分点，说明 AI 没有挣回它的成本，立刻退回 B 的内容路线。前端、Core、订阅都不浪费。

---

## 1. 一句话定义，以及前 60 秒

**定义：** *Stillburn 是一个 3 分钟的睡前清空仪式。你写下或说出今晚压着你的那件事，按住把它烧掉，你的守护者会回你一句只针对这件事的话，还记得你上周烧过什么。*

用户看到的始终是"守护者回信"，不是 AI 占星。商店元数据里不出现 astrology、horoscope、AI。按 5.1.2(i) 和 SB 243，App 内必须明确披露这是 AI 生成的。

**前 60 秒（以从 TikTok 点进来的 25 岁美国女性为例）**

| 秒 | 屏 | 和现在的差别 |
|---|---|---|
| 0–5 | 黑漆标题，点 Begin | 去掉皮面书抬起 0.9 秒加翻开 1.1 秒（`Shell/AppShell.swift:86-91`） |
| 5–15 | 生日滚轮 | 复用 `Onboarding/OnboardingFlow.swift` |
| 15–25 | "What has hold of you?" 三选一，加一行可选输入："In a few words, what's on your mind tonight?" | **held 第一次真正被用上** |
| 25–40 | 拂尘揭示守护尊。主名用 epithet，梵名降为副标题 | 复用 `Sanctuary/DustField.swift`、`GuardianPlate.swift` |
| 40–45 | 一屏 AI 告知和同意：点名提供方，说明"不在我们服务器保存" | 5.1.2(i) 硬要求。拒绝的人走静态镜子 |
| 45–60 | **流式出现 3 句"读你"**，由守护尊原型、本命宿画像、held 和她那一句话合成 | 这是"被说中"的时刻，同年出生的人不会再撞文案 |

60 秒之后是第一晚免费烧一次符：纸上的问题由 held 生成，按住烧 4.2 秒（`Ward/WardScreen.swift:131`），然后守护者回一句。接着问提醒时间，再进付费墙，全程约 2 分钟。代价是到付费墙的时间从 45–70 秒拉长到约 2 分钟，墙前每个安装多花约 $0.01 的模型费用。

## 2. 最小可上架版本（MVP）

### 保留并复用（约占现有 5,600 行的 55%）

- **Core 计算**：`Core/Almanac.swift`、`Core/Mansions.swift`（本命宿、当日宿、西方星名）。它们从"给用户读的文案"降为"给模型的确定性输入"。今晚月亮在哪一宿只作氛围句。
- **守护尊数据和画**：`Core/Guardian.swift`、`data/guardians.json`、8 张图，作为回信的"声音设定"。
- **订阅**：`Core/Membership.swift`、`Core/AppStoreSubscriptions.swift`。代码审查已确认授权逻辑正确。另外用 `Transaction.jwsRepresentation` 给后端做验单。
- **提醒**：`Core/Evenings.swift`、`EveningReminder.swift`，文案改成 "She's waiting for tonight's paper"。
- **安全**：`Core/AppStore.swift:367-416` 的 SafetyCheck 作为本地第一道筛查，要补上 kms、unalive 等漏判。
- **语音**：`Sanctuary/SpeechListener.swift`，继续在设备端转写，只上传文字。
- **仪式资产**：`Ward/WardScreen.swift`（烧符 shader）、`Sanctuary/Smoke.swift`、`Design/Theme.swift`，以及朱砂印按住收尾（`SanctuaryScreen.swift` 里的 0.9 秒按住）。
- **离线兜底**：`Core/Readings.swift` 的固定文案。

### 砍掉

- **书壳整体**：`Book/PageCurlBook.swift`、`Book/BookCover.swift`、`Book/BookPage.swift`、开书动画。代码审查的 Bug 1（Restore 无反应）就出在 PageCurlBook 的 UIKit 边界上，删掉就顺带消失了。
- `Keeper/KeeperScreen.swift` 作为整页的形态，改成一个设置 sheet。
- `Compass/SkyChart.swift` 的整盘星图，缩成头图。
- 卡片翻面、心咒。心咒有 1.1.5 风险，未核实的那几条直接不上。
- "nineteen mansions on" 这类距离数字。
- **"今日运程"的吉凶句**，例如 "sign nothing"（`Readings.swift:55`）。A 不卖运势，这对 4.3(b) 是减分项清零。

### 新增

**客户端（单向流程，不翻页）**

1. **Tonight 屏**：守护尊头图，一句月宿氛围，今晚的问题。问题由模型根据 held 和近几晚生成，离线时用 11 句兜底。
2. **写或说**：键盘写，或按住朱砂印说。然后按住烧掉。符纸和誓合并成一个输入动作。
3. **回信卡**：守护者回 1–2 句，不超过 40 词，不给行动建议，不做预言。下面两个选项："Keep"把一行摘要存在本机，"Let it burn too"丢弃。附一个"Report this reply"入口（指南 1.2）。
4. **按印收尾**：起烟，结束。
5. **第 7 晚的信**：用本机存的 7 条摘要，写一封"这一周你烧掉了什么"。
6. **分享卡**：9:16，包含守护尊图、epithet 和回信里的一句话。默认不含用户原文，用户自己选择是否带上。
7. **常驻求助入口**：每屏都有，包括付费墙。现在只在付费后的书主页（`Keeper/KeeperScreen.swift:73`）。
8. **其他**：AI 同意页、RevenueCat 和 ATT、提醒默认在第一晚结束时询问。现在是默认关闭且藏在最后一页（`v1-core-framework.md:51`）。

**后端**：一个无状态代理（架构见第 3 节）。

**内容工程**（替代 B 里"写 297 段文案"那块工作）：

- 守护尊声音手册，8 位各 1 页。
- 约 2k token 的系统提示。
- **约 200 条评测集**：真实风格的深夜输入，其中 40 条是危机或擦边内容，覆盖 TikTok 常见写法（kms、unalive）。
- 输出用结构化格式：`reply`、`memory_line`、`crisis`。

## 3. 时间线、工作量和成本

### 时间线（今天 2026-12-08，周二）

| 周 | 日期 | 事项 |
|---|---|---|
| W1 | 12/08–12/14 | 声音手册、提示词、评测集初版。Worker 代理（验单、限流、Haiku 预筛、Sonnet 回信）。客户端删书壳，改成单向流程。同时修 Bug 2、Bug 3。**TikTok 账号开始发素材**，用模拟器录屏 |
| W2 | 12/15–12/21 | onboarding 里的 LLM 读你、第一晚免费烧符、回信卡、本机记忆、同意页。RevenueCat 和 TikTok 事件（ATT）。托管隐私政策、条款，以及按 SB 243 公开的危机处置协议页 |
| W3 | 12/22–12/28 | 真机 QA（需要装了 Xcode 26 的 Mac，本机没有）。TestFlight 外测 50–100 人，从 TikTok 评论区招募。用评测集加真实反馈调提示词。圣诞周审核慢，按不可控处理 |
| W4 | 12/29–01/04 | 提交 1.0，只上美国区。审核备注附 30 秒演示视频和"不预测、不治疗"声明 |
| W5–W6 | 01/05–01/18 | 乐观情况：一次过审。**首批付费用户最早在 W5（约 1/5–1/11）**，正好赶上新年"重新开始"的情绪窗口 |
| W7–W8 | 01/19–02/01 | 现实情况：先吃一次 4.3(b) 或 2.1 拒审，在 Resolution Center 申诉、约 App Review 咨询后通过 |

### 工作量（人天）

| 项 | 人天 |
|---|---|
| 客户端：删壳、单向流程、回信卡、本机记忆、分享卡 | 8–10 |
| 后端（Worker 约 500 行 TS）加 App Attest | 4–6 |
| 提示词、声音、评测集、红队测试 | 4–6 |
| 隐私和合规文档、同意页、危机协议 | 2–3 |
| 真机 QA | 2–3 |
| **合计** | **20–28** |

对照：代码审查估 B 到可提审为 12–18 人天，A 的全量重写为 15–25 人天。**A 比 B 多约 8–10 人天，上线晚 1–2 周。** 但 B 那 12–18 天里有 4–6 天在写注定 9 天一轮的占位文案，A 把这部分工作换成了提示词和评测集。

### 最省的架构

```
iPhone（设备端语音转文字；最近 14 晚摘要存本机；SafetyCheck 本地预筛）
   │ HTTPS: StoreKit 2 交易 JWS + App Attest 断言 + 今晚输入 + 本机摘要
   ▼
Cloudflare Worker（无数据库、不记内容日志）
   ├ 离线校验 Apple JWS 证书链 → 拿 originalTransactionId（不用账号）
   ├ 限流：Durable Object，每个订阅每晚 3 次、每周 30 次；未订阅只给 onboarding 1 次 + 第一晚 1 次（App Attest 绑设备）
   ├ ① Claude Haiku 5.5 危机分类（crisis=true → 不调回信模型，返回写死的 988/741741 流程）
   └ ② Claude Sonnet 5.5 回信（结构化输出；关闭思考或用 low effort；系统提示开 1h 缓存）
```

- **服务端不存任何用户内容，没有账号。** "抹去一切"只需清本机，5.1.1(v) 的删账号要求也就不适用。"Nothing is saved by us" 这个说法可以保住，但必须新增"会发给 Anthropic 处理"。
- **ZDR（零数据保留）要和 Anthropic 申请确认**，上线前定下来，不要在隐私文案里提前承诺。

### 模型价格

来源是本机 claude-api skill 缓存的价目表（2026-11-03）：

- Sonnet 5.5：输入 $2/M，输出 $10/M，缓存读 $0.10/M。
- Haiku 5.5：输入 $0.10/M，输出 $0.50/M。

### 单次调用成本

| 调用 | 估算 | 成本 |
|---|---|---|
| 每晚回信 | 2k 缓存系统提示 $0.0002 + 700 输入 $0.0014 + 约 150 输出 $0.0015，加少量思考 | 约 $0.003–0.005 |
| 每周的信 | 4k 输入，500 输出 | 约 $0.013 |
| onboarding 读你 | — | 约 $0.007 |
| Haiku 危机预筛 | — | < $0.0001 |

按每月守 20 晚加 4 封信，**每个活跃订阅者每月约 $0.15**。

### 每月成本

| | 1k 订阅者 | 10k 订阅者 |
|---|---|---|
| LLM：订阅者 | ~$150 | ~$1,500 |
| LLM：墙前免费调用（每月 5k / 50k 次安装） | ~$50 | ~$500 |
| Cloudflare Workers 付费档 | $5 | ~$5–30 |
| RevenueCat（免费额度以上按 MTR 的 1%，以官网为准） | ~$120–150 | ~$1,200–1,500 |
| **合计** | **约 $330–360** | **约 $3.2–3.5k** |
| 毛流水参考（60% 年订 + 40% 周订，约 $14.6/人/月） | ~$14.6k | ~$146k |

LLM 成本约占流水的 1.4%。**真正的成本不在 token，在人：**

- 每周抽查回信质量；
- 危机事件响应；
- 法务文件；
- 从 2027-07 起向加州提交 SB 243 年度报告。

商业计划里 "<$0.02/subscriber/month"（`docs/business-and-gtm-plan.md:41`）只有全用 Haiku 时才成立。用 Sonnet 是 $0.15，要用评测集 A/B 两种模型，看质量值不值这个差价。

## 4. 变现模型

**价格**

- 上线先沿用 $6.99/周 和 $49.99/年（`ios/README.md:137`）。
- 第二周开始测：年订 $59.99 + 7 天试用 vs $49.99 + 3 天试用。
- 依据：RevenueCat 的 AI 应用研究显示，高留存的 AI 应用里 7 天试用明显更常见；周订 AI 计划加 5–9 天试用后，首次续订率从 33.8% 升到 62.5%（[RevenueCat 试用时长](https://www.revenuecat.com/blog/growth/free-trial-length)、[AI app retention study](https://www.revenuecat.com/blog/growth/ai-app-retention-study)）。这些是相关性数据，不是因果，所以要自己测。
- 条款文案保持现在的清楚写法（`Core/Membership.swift:32-37`），再加一句 "Cancel anytime in Settings"。FTC 正在打 Nebula 背后的 Genesis 体系，这条线不能碰。

**付费墙位置：一个完整的免费第一晚之后，仍然是硬墙。** RevenueCat 2026 数据支持硬付费墙：D35 试用转付费 10.7%，免费增值只有 2.1%。

**为什么第一次打开就会付钱**

- 墙前她已经拿到两样 B 给不了的东西：一段只读她一个人的"读你"，以及**她今晚烧掉的那件真事得到了一句回应**。
- 付费墙不再列内部页名（`Onboarding/OfferScreen.swift:25-29` 的 I/II/III），改成讲明天会得到什么：*"Tomorrow night she answers again — and she'll remember tonight."*
- 购买动机从"解锁三页"变成"别让这段关系停在第一晚"。
- 外部佐证（二手、相关性）：报道称 AI 应用的试用转付费比传统应用高 52%（[Dataconomy 转述 RevenueCat](https://dataconomy.com/2026/03/11/ai-apps-convert-trials-to-paid-users-52-better-than-traditional-apps/)），第一年每个付费用户的实际收入高 41%。

**为什么第 7 天还在**

- 每晚的回应都是新的，不会在第 10 天重复。
- **记忆**：第 4 晚的回信会提到第 1 晚烧过的东西，第 7 晚收到一封周信。这是唯一会随时间累积的东西，也是 B 的"不留历史"原则（AGENTS §3）主动放弃的东西。
- 提醒由第一晚结束时询问开启，不再默认关闭。
- 对应框架里第 7 天"每周至少 3 晚"的指标（`v1-core-framework.md:148`），A 至少提供了每晚回来的理由。
- 另有一个对 A 有利的数据：RevenueCat 2026 显示，**在周订计划上，AI 应用的留存高于非 AI 应用**（2.5% vs 1.7%），而周订正是 Stillburn 的冲动档。

## 5. 冷启动获客

**素材 1："我烧了 X，它回了我一句"**（主力）

- 录屏：打一行真事，比如 "my manager's 9pm Slack"，按住 4.2 秒从下往上烧成灰，再浮出一句很具体的回信。
- 能刷出来的原因：
  - 烧的过程制造悬念，结尾的文字是回报，完播率有结构支撑。
  - 每个人的回信都不同，评论区会自然出现 "do mine" 和 "mine said…"，达人也能无限出变体（前任、老板、妈妈）。
  - 对比 B：同一守护尊的人读到的是同一句话，素材第二条就重复，评论区一对照就破功。
- 先例："让 ChatGPT 说说我自己"这类格式在 TikTok 反复走红：2024-10 的 "tell me something about myself"，2025-12 的 "most ridiculous thing I asked"（[Business Insider](https://businessinsider.in/tech/news/the-latest-ai-trend-is-asking-chatgpt-to-tell-you-something-about-yourself-that-you-might-not-know/articleshow/114262397.cms)、[Daily Dot](https://dailydot.com/culture/tiktok-trend-chatgpt-most-ridiculous-thing-asked/)）。Stillburn 把这种格式装进了一个有画面的仪式里。

**素材 2："它从一句话读出了我"**

拂尘揭示加流式的三句读你，做成反应视频。这同时解决了 GTM 计划的矛盾：计划要靠"1998/1999/2001 出生的人"点名（`docs/business-and-gtm-plan.md:58`），而产品规定生肖永不出现。A 不需要按出生年点名，每个人都是一份。

**素材 3："我的 App 给我写了一封这周的信"**

第 7 天的情绪向素材，适合达人摆拍，客单价 $100–250（`business-and-gtm-plan.md` 第 4 节）。

**纪律**

- 视频钩子里不说 AI。Gartner 调查显示 50% 的美国消费者更偏好不用 GenAI 的品牌（[Gartner](https://www.gartner.com/en/newsroom/press-releases/2026-03-16-gartner-marketing-survey-finds-50-percent-of-consumers-prefer-brands-that-avoid-using-genai-in-consumer-facing-content0)）。
- 但 App 内必须披露是 AI，不能让人以为有真人在回。否则 SB 243 和 2.3.1 都会出问题。

## 6. 三个最大风险和止损信号

**风险 1：回信像"星座生成器"，用户觉得"这不就是 ChatGPT"。**

- 这是对 A 最致命的一条。Simon Willison 就把"ChatGPT 说说我"形容为 horoscope generator。EduBrain 调查显示只有 1/5 的人觉得 ChatGPT 的预测准。
- 对策：
  - 回信只做"复述加命名"，不预测、不建议。
  - 第一天就建对照组：50% 用 LLM 回信，50% 用预写回应。
  - 回信卡上放一个轻量的 "This read me / Not really"。
- **止损信号：**
  - TestFlight 前 500 条回信里 "read me" 低于 40%；
  - 或者正式投放 2 周后，LLM 组的 D7"每周 ≥3 晚"比对照组高不到 5 个百分点。

  任一出现就判定 AI 没挣回成本，**退回 B 路线**，用 LLM 离线批量生产文案。

**风险 2：审核和监管。**

- A 解决不了 4.3(b)。2024 年一个带 AI 解读的塔罗日记 App 仍被归为占星（[forum 767200](https://developer.apple.com/forums/thread/767200)）。A 还会落进 SB 243 的陪伴型聊天机器人范围。
- 对策：
  - 产品里不留任何"读盘"或吉凶内容，定位成 Lifestyle/日记。参照物是 Rosebud 这类 "AI Journal" 在架上的形态（[App Store](https://apps.apple.com/app/id6451135127)）。
  - 不开放对话，每晚最多 3 次回信。
  - 危机分支走写死的流程，不让模型生成。
  - 年龄分级 18+。
  - 公开危机处置协议。
- **止损信号：**
  - 红队评测集 200 条里，只要有 1 条出现鼓励或淡化自伤的输出，就不上线；
  - 两次拒审都引用 4.3(b)，就停止换皮重提，申请 App Review 咨询；
  - 第三次被拒，就改定位或改走 B 的"手作仪式"包装。

**风险 3：Starla 式的"爆一下就掉"和 AI 应用的高流失。**

- 证据：Starla 6 月峰值约 10 万下载/天，一个月后跌到约 2 万/天（[Appfigures](https://appfigures.com/resources/insights/20250711)）。AI 应用年订的流失比非 AI 快 30%，年订留存 21.1% vs 30.7%（[TechCrunch](https://techcrunch.com/2026/03/10/ai-powered-apps-struggle-with-long-term-retention-new-report-shows)）。
- 对策：AI 嵌在每晚固定动作里，不单独作为产品（RevenueCat 说留存取决于用例能不能变成习惯），再加记忆和周信。
- **止损信号：**
  - 周订第一次续订率低于 35%（RevenueCat 无试用基线约 34%）；
  - 或者 D30 订阅者每周平均守晚数低于 2；
  - 或者差评里提到 "AI / ChatGPT / generic" 的超过 10%；
  - 或者每个付费者每月 LLM 成本超过 $1（说明被滥用，或限流失效）。

**必须正面承认的不利证据**

1. 美国占星收入第一的 CHANI 靠真人撰写。Co-Star 的 AI（The Void）只是按次收费的附加功能。
2. 能找到的 AI 日记先例 Rosebud 体量很小：第三方估算月收入从不到 $1 万到 $10 万不等，没有公开数据（[Adapty](https://adapty.io/paywall-library/rosebud/)、[AppGoblin](https://appgoblin.info/apps/6451135127)）。

**所以 A 的上限没有被市场验证过。** 我的论证来自结构：B 的内容 9 天一轮、同年出生撞文案、held 存了不用；A 用每月约 $0.15 补上了这三个洞。它不来自"已经有人这样赚到大钱"。

## 7. 对 B 最有力的一句反驳

**B 每周收 $6.99，但它每晚能给的新东西只有 11 句话，第 10 天就开始一字不差地重复；同一年出生的两个人，在付费墙前读到的是同一段"专属镜子"。仪式能换来第一晚的惊叹，可只有"它听见了我今晚烧掉的那件事"，能让人第二周继续付钱。**

---

**所依据的文件**（只读，未改动）：

- docs/v1-core-framework.md
- docs/business-and-gtm-plan.md
- ios/StillburnKit/Sources/StillburnKit/Core/Readings.swift
- ios/StillburnKit/Sources/StillburnKit/Core/AppStore.swift
- ios/StillburnKit/Sources/StillburnKit/Onboarding/OnboardingFlow.swift
- ios/StillburnKit/Sources/StillburnKit/Onboarding/OfferScreen.swift
- ios/StillburnKit/Sources/StillburnKit/Ward/WardScreen.swift
- ios/StillburnKit/Sources/StillburnKit/Shell/AppShell.swift

**需要人工确认的**：

- Anthropic ZDR 能否获批；
- RevenueCat 当前的计费档；
- 圣诞到元旦期间的审核时效；
- SB 243 对"守护者每晚回信"是否构成陪伴型聊天机器人，需要律师给意见。

Sources:
- [RevenueCat AI app retention study](https://www.revenuecat.com/blog/growth/ai-app-retention-study)
- [RevenueCat free trial length](https://www.revenuecat.com/blog/growth/free-trial-length)
- [TechCrunch: AI apps struggle with long-term retention](https://techcrunch.com/2026/03/10/ai-powered-apps-struggle-with-long-term-retention-new-report-shows)
- [Dataconomy: AI apps convert trials 52% better](https://dataconomy.com/2026/03/11/ai-apps-convert-trials-to-paid-users-52-better-than-traditional-apps/)
- [Adapty: Rosebud](https://adapty.io/paywall-library/rosebud/)
- [AppGoblin: Rosebud](https://appgoblin.info/apps/6451135127)
- [TechCrunch: Rosebud $6M](https://techcrunch.com/2025/06/04/rosebud-lands-6m-to-scale-its-interactive-ai-journaling-app)
- [Business Insider: ask ChatGPT about yourself trend](https://businessinsider.in/tech/news/the-latest-ai-trend-is-asking-chatgpt-to-tell-you-something-about-yourself-that-you-might-not-know/articleshow/114262397.cms)
- [Daily Dot: ChatGPT TikTok trend](https://dailydot.com/culture/tiktok-trend-chatgpt-most-ridiculous-thing-asked/)
- [SF Standard: AI tarot and Gen Z](https://sfstandard.com/2026/05/21/ai-tarot-divination-uncertainty-gen-z/)
- [Appfigures: Starla](https://appfigures.com/resources/insights/20250711)
- [Gartner: consumers and GenAI](https://www.gartner.com/en/newsroom/press-releases/2026-03-16-gartner-marketing-survey-finds-50-percent-of-consumers-prefer-brands-that-avoid-using-genai-in-consumer-facing-content0)
- [Apple forum 767200](https://developer.apple.com/forums/thread/767200)