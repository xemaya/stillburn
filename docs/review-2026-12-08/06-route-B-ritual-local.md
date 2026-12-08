# B 路线的最强论证（坦白版）

## 结论先行

1. **我主张的不是现在仓库里这个 B，而是"B+"**：保留宿曜星盘、守护尊、三个仪式瞬间（拂尘揭示、按住烧符、按印立誓），纯本地、确定性内容、不要后端。同时做两处改动：
   - **内容量提一个数量级。** 用 LLM 离线起草，人工定稿，打包进 App，运行时不调模型。
   - **付费墙前的体验重排。** 现在这个 B 照原样上线会失败：每人每天只有 11 种句子，第 10 天就逐字重复（`Core/Mansions.swift:158-164`、`Core/Readings.swift:38-60`）；最能"说中"人的宿画像锁在墙后（`Readings.swift:82-85`）；onboarding 问题的答案存了没人读（`AppStore.swift:256`）。这些对 B 不利的证据我全部接受。
2. **B+ 最硬的理由是速度和窗口。** 从今天算约 12–18 人天可以提审，能赶上 1 月 1 日"新年只立一条誓"和 2027-02-06 农历新年这两个现成的传播节点。A 要 15–25 人天开发，外加一整层合规：5.1.2(i) 第三方 AI 同意、加州 SB 243 和纽约的陪伴型聊天机器人法、伊利诺伊和内华达的 AI 心理服务限制、隐私承诺全部重写。这些做完，两个节点都赶不上。
3. **这个品类里，确定性内容本来就是赚钱的主流做法。** Co-Star 的每日解读是把人写的短句按天象规则拼出来的，不是现场生成：Inverse 报道是"自由撰稿人和占星师把行星数据浓缩成短句"（https://inverse.com/article/54991-costar-astrology-app-how-it-works ，另见 https://en.wikipedia.org/wiki/Co%E2%80%93Star ）。美国收入第一的 CHANI 是真人撰写。B+ 走的是同一条路，只是把星象换成了宿曜。
4. **LLM 不是不要，而是后置。** 框架已经给它留了入口（`AppStore.lastSpoken`，`docs/v1-core-framework.md:136`）。等 Day-7 数据证明仪式留得住人，再把"对每晚说的那句话回应一句"作为 v1.1 的增量加上去。这样可以先拿到 AI 带来的 LTV 溢价，同时不背 AI App 月订留存差 36% 的包袱（RevenueCat 2026，见市场审查）。
5. **需要掉头的信号很具体**，见第 6 节：Day-7 一周守誓 3 晚以上的比例低于 25%，或 3 天试用转付费低于 15%。出现这类数字就说明确定性内容撑不住，这时按 §5 的条件把 LLM 回应提前上线，而不是全面转 A。

---

## 1. 产品一句话，和前 60 秒

**一句话：** 生日算出你在月亮星宿里的位置。每晚三分钟：读一句今晚怎么待，把一件放不下的事写下来烧掉，在守护者面前按印守一条誓。全部在手机上完成，什么都不上传。

对外的卖点顺序按合规审查的建议重排：先"烧掉"，再"守誓"，最后"今晚的星"。这样可以降低被 4.3(b) 归为算命类的观感。

**前 60 秒（新顺序，全部用现有代码重排）：**

| 秒 | 屏 | 拿到什么 | 复用 |
|---|---|---|---|
| 0–3 | 封面，开书 | 只在首启播放开书动画 | `AppShell.swift:86-91` |
| 3–15 | 生日滚轮 | — | `OnboardingFlow.swift:39` |
| 15–20 | 一个问题：此刻卡在哪（3 选 1） | 答案这次真的被用上（见下） | `OnboardingFlow.swift:89-100` |
| 20–30 | 拂尘揭示守护者 | 镜子后面加一句按卡点写的尾句（8 位 × 3 种卡点 = 24 种），2000 年和 2001 年出生的人不再读到同样两句 | `DustField`、`ShrineCard` |
| 30–40 | **新增：你的宿** | 星图上自己的那一宿，加 "The old East read the moon, not the sun"、西方星名、画像。这一步从墙后挪到墙前，同时生成一张可分享的竖版卡 | `SkyChart`、`Readings.swift:82-85` |
| 40–55 | **新增：今晚第一张符纸** | 提示语由卡点和今晚的日子决定，按住 4.2 秒烧掉 | `WardScreen.swift:131` |
| 55–60 | 付费墙 | "明晚：月亮进入 X，是你的 Bloom 日"，再加上未来 7 晚的日子名（模糊显示） | `OfferScreen.swift` 重写文案 |

这样用户在付钱之前已经被说中一次（宿画像），也已经被解脱一次（烧符），并且看到了一个只属于她、可以核对的明天。前两样在现在的版本里都要付费后才见得到。

---

## 2. 最小可上架版本：保留、砍掉、新增

**保留（代码原样复用，约占 5,600 行的 85%）**
- 纯逻辑层 Core：
  - `Almanac`、`Mansions`（宿曜推算，代码审查已核对正确）、`Guardian`、`data/guardians.json`
  - `AppStore`、`Membership`、`AppStoreSubscriptions`（StoreKit 2 授权判断已核对正确）
  - `Evenings`、`EveningReminder`、`SafetyCheck`
  - 41 个 `@Test`
- 仪式层：`WardScreen`（烧符）、`DustField`、`Smoke`、`ShrineCard`、`SanctuaryScreen`（按印立誓）、`SpeechListener`（设备端识别）、`SkyChart`。
- 书的翻页 `PageCurlBook`：保留。理由是它已经能用，而且"一本书"本身就是截图上的辨识度。代价是要修 Bug 1。

**砍掉或降级**
- 每次冷启动都播的开书动画（约 2.4 秒）：改成只在首启播放。
- 卡背心咒：v1 直接删。三条是通用拼法，Vairocana 那条查不到出处（`v1-core-framework.md` §6.3）。删掉后，1.1.5"错误引用宗教文本"的风险和等外部专家的时间一并消失。种子字和日本惯例一致，保留。
- 星图外圈的梵文缩写：第 2 周结束前没人核对完，就先换成纯星点。
- "nineteen mansions on from yours"这类步数说法（`Readings.swift:23,27`）：删掉，只说"月亮在哪一宿"。
- 带吉凶意味的文案：sign nothing、risk、travel、luck（`Readings.swift:53,55`、`Mansions.swift:84`）。这一步同时回应 4.3(b) 和"不预言"的自我规定（AGENTS.md:16）。
- 守护尊梵名降为副标题，主名用 epithet。
- 不适合当身份标签的宿名（the Ladle、the Basket、the Neck 等，`Mansions.swift:35-38`）：分享卡上改用"西方星名 + essence"作主标题，比如 "Antares-born · All in, or not at all"。

**新增（全部在客户端，不需要服务器）**
1. **内容矩阵**，从 Swift 里的 switch 挪成包内 JSON。约 230 段短文案，LLM 起草、人工定稿：
   - 27 条"今晚月亮在哪一宿"：当晚所有人共用，但每晚不同
   - 日子姿态：8 种常规日子各 4 个变体，3 种特殊日子各 3 个，共 41 条
   - 符纸提示：11 种日子 × 3 种卡点，共 33 句
   - 月相句 4 条：农历初一是新月、十五是满月，可以本地直接算
   - 27 宿各配画像、要留意的一点、分享卡短句
   - 镜子尾句 24 条，建议誓言补到 48 条

   效果：日子姿态按"本周期内第几次出现 + 第几个周期"轮换变体。按我的推算，3–4 个月内不会出现整段逐字重复（月宿每个农历月初一会重新对表，所以周期不是严格的 27 天）。现在的版本是 9 天就重复。
2. **让卡点答案（held）真正生效。** 它要驱动镜子尾句、符纸提示和建议誓言。`Guardian.sampleVows` 要从平铺数组改成按卡点分组（`Guardian.swift:16`）。
3. **分享卡**：`ImageRenderer` 加 `ShareLink`，9:16 竖版，内容是宿、星名、一句 essence、守护尊木刻。烧完符后另给一个"只导出灰烬动画、不带文字"的选项。
4. **"你的这一周"**：星盘页底下一行 7 个日子名，不用数字，不违反 AGENTS.md:38 的"不显示连续天数"。另加一条可选的周日提醒。
5. **提醒的问法**：第一次守誓之后直接问"每晚几点提醒你"。这需要改框架里"默认关闭"的规定（`v1-core-framework.md:51`）。
6. **上架必需项**：
   - RevenueCat，只埋 trial_start、试用转付费、续订这几个事件
   - 托管的隐私和条款页（静态页面）
   - 付费墙也放求助入口
   - SafetyCheck 补上 kms、kys、unalive 等写法（代码审查已实测漏判）
   - 第三次守誓后调用 `requestReview`
   - 首发只上美国区（741741 只在美国有效）
7. **修 3 个已确认的 bug**：
   - Restore 拿不到 environment：在 `PageCurlBook` 的 page 闭包里补 `.environment(membership)`
   - 星盘没按 04:00 换日：`AppStore.swift:134` 改用 `ritualDay`
   - 安全词漏判：见第 6 项

---

## 3. 时间线和成本（今天是 2026-12-08）

| 周 | 日期 | 做什么 | 人天 |
|---|---|---|---|
| W1 | 12-08–12-14 | 修 3 个 bug，held 生效，onboarding 重排（宿和首张符纸放到墙前），删心咒和吉凶词。签名、Bundle ID、ASC 里两个订阅产品和 3 天试用。内容矩阵 LLM 起草完 | 5–6 |
| W2 | 12-15–12-21 | 人工定稿文案，分享卡，RevenueCat，隐私页，商店元数据和截图（首屏放烧符和按印）。外部 TestFlight 30–100 人。**12-18 前提审**，附 30 秒演示视频和沙盒说明。TikTok 账号用模拟器录屏开始发 | 6–8 |
| W3 | 12-22–12-28 | 圣诞前后审核可能变慢，以 ASC 公告为准。如果被 4.3(b) 拒，在 Resolution Center 申辩，并申请 App Review 咨询。不要换个皮反复提交 | 1–2 |
| W4 | 12-29–01-04 | **目标上线。** "One vow for 2027" 一波，这是**第一批付费用户**的窗口 | — |
| W5–W6 | 01-05–01-18 | 看 Day-0 试用率。只有自然播放超过 5 万、主页点击率超过 1.5% 的帖子才投 Spark Ads（按 `business-and-gtm-plan.md:62` 的门槛） | 持续 |
| W7–W8 | 01-19–02-01 | 两期 Day-7 数据到手，按第 6 节决定是否开 v1.1 的 LLM 回应 | — |
| W9 | 02-06 | 农历新年第二波 | — |

**合计：** 开发约 12–16 人天，另加文案 4–6 人天（可以并行）。如果 4.3(b) 被拒一轮，第一批付费用户推迟到 1 月中下旬。另外，本机没有 Xcode，签名、真机测试和提审必须在装了 Xcode 26 的 Mac 上做。

**后端：不需要。** 最省的架构就是三样东西：
- RevenueCat（订阅事件，兼做付费墙远程配置和价格 A/B）
- 一个静态站（Cloudflare Pages 或 GitHub Pages 免费层），放隐私页、条款、支持页，以及第 5 节的宿查询网页
- 文案随版本发布；真要热更新，也只是一个静态 JSON

**月度成本**（假设按人数 70% 年订、30% 周订，每个订阅者每月平均流水约 $12）：

| 订阅者 | 月流水 | RevenueCat（≤$2.5k 免费，超出收 1%，见 revenuecat.com/pricing） | 基础设施 | Apple 佣金 |
|---|---|---|---|---|
| 1k | 约 $12k | 约 $120 | 约 $0–10（域名） | 15%（Small Business Program），约 $1.8k |
| 10k | 约 $120k | 约 $1.2k | 约 $0–20 | 年收益超过 $1M 后按 30% 计（第二年起续订的部分为 15%），这是最大的一笔 |

零推理成本，没有服务器运维。两个规模下需要人值守的只有客诉和文案更新。

---

## 4. 变现模型

- **价格：**
  - 周订 $6.99，不带试用。Adapty 统计的北美周订中位数是 $8.49，所以有上调空间。
  - 年订 $49.99 含 3 天试用，默认选中。
  - 用 RevenueCat 做两组 A/B：年订 $49.99 对 $59.99；3 天试用对 7 天试用。
- **付费墙位置：** 放在"宿画像 + 第一次烧符"之后。整个 App 只有这一面墙，墙后没有任何东西是免费的。数据支持硬付费墙：RevenueCat 2026 的 D35 付费率 10.7% 对 2.1%，D60 每安装收入 $3.09 对 $0.38。
- **为什么第一次打开就付：**
  - 她刚被说中一次，也刚把一件事烧掉。墙上卖的不是三个陌生页名，而是一个具体、带日期、只属于她的明天："Tomorrow the moon enters the Ladle: a Bloom day for you"，外加 7 个日子名。
  - 这个"明天"是日历算出来的，可以核对，而且每个人不同。这一点免费的 ChatGPT 做不出来：问它十次，答案十个样。
  - 坦白说：这个转化逻辑目前没有数据支撑，第 1–2 周的 Day-0 试用率才是第一个检验。
- **第 7 天为什么还在：**
  1. 每晚的星文案不同，3–4 个月内不会逐字重复。
  2. "这一周"那行日子名让人对后面某一天有期待，比如"周四是 Bloom"。
  3. 第一晚就问好了提醒时间。
  4. 离开 3 天以上，卡上会落尘，回来时有一个"入场"动作。
  5. 每逢新月、满月有专门的一句。

  坦白说：按 AGENTS.md:38 和框架 §3 的设计，产品不计连续天数、不留历史，所以"没有东西在累积"这个弱点 B+ 解决不了。只能靠内容新鲜度和仪式习惯去撑。这正是第 6 节第一条止损信号要检验的东西。

---

## 5. 冷启动获客：素材从哪一刻来

1. **按住烧符的录屏**（`WardScreen.swift:131`，4.2 秒从下往上烧）。比如打上"my manager's 9pm Slack"，然后烧掉。
   - 坦白说：单靠"写下来烧掉"不构成护城河。商店里已经有 Burn Notes、WorryBox、Release your burden，没有证据表明它们火过（https://apps.apple.com/us/app/-/id6754650355 、https://apps.apple.com/us/app/id6443819802 、https://apps.apple.com/us/app/id6746893568 ）。
   - 所以视频的钩子必须是"日子 + 烧"，比如："Tonight is a Break day for the Tether. Burn what is already over."
2. **拂尘揭示守护尊**：暗房手持拍摄的 ASMR 视频，对应 GTM 计划里的格式 2（`business-and-gtm-plan.md:53-54`）。
3. **"你一直在读错的那片天"**：用 "The old East read the moon, not the sun"（`Readings.swift:84`）开头，做一组"找你的月宿"轮播图。27 宿每个都配一个西方人认识的星名（Pleiades、Antares），评论区自然会冒出"我是哪个"。
   - 难点：月宿由农历日期决定，用户没法从公历生日心算出来。
   - 解决办法：做一个静态查询网页，用浏览器自带的 `Intl` 中文历换算，加一段 `monthOpens` 表，全部在本地算，不需要服务器。结果页给出分享卡和 App Store 链接。
4. **每天一条的自动选题，这是 B 独有的。** 今晚的月宿对所有人都确定，于是可以每天发一条："Tonight the moon is in the Ladle. Hearts: a Break day. Wings: Bloom." 素材取之不尽，而且可以核对。一个由 LLM 生成、千人千面的产品做不出这种"所有人同一片天"的共同话题。
5. **节点：**
   - 1 月 1 日："Don't make ten resolutions. Make one vow, and burn the rest." 圣所"同一时间只有一条誓"的设计（`v1-core-framework.md:33`）正好对上这个话题。
   - 2 月 6 日农历新年。
6. **要先修的冲突：** GTM 计划里 "Rabbit card" 这类说法（`business-and-gtm-plan.md:52`）和"生肖永不出现"冲突，改用出生年份或月宿来点名。对外不要用 "Eastern metaphysics" 这种泛化说法（`:51`），要写明具体来源（日本守り本尊、宿曜经），以降低文化挪用的批评。

---

## 6. 三大风险和止损信号

止损阈值是我的判断；有行业基准的，已在括号里注明。

1. **确定性内容撑不住留存**，这是最大的风险。市场审查没有找到任何"重美学、轻内容"的成功案例，The Pattern 也在下滑。
   - **止损：**
     - 订阅者中第一周守誓 3 晚以上的不足 25%；或
     - 年订 3 天试用转付费低于 15%（RevenueCat 2026 统计的 4 天以内试用中位数是 25.5%）；或
     - 周订第 2 周续订低于 30%。
   - **掉头方向：** 按框架 §5 立即开发 v1.1 的 LLM 回应，只回应 `lastSpoken` 和烧掉的那件事，不做开放式对话。不是全面转 A。
2. **4.3(b) 被拒。** Asterly 改名 Dark Hours 之后仍被拒，就是先例（https://daringfireball.net/2026/08/retraction_app_store_rejection_of_the_week ）。B 看上去就是一个占星 App，这个风险是真实存在的。
   - 缓解：按第 2 节做去占星化包装，归入 Lifestyle 类，元数据不用 astrology、horoscope、zodiac、fortune。
   - **止损：** 按"烧掉、守誓优先"重新定位并申请 App Review 咨询之后仍被拒两次，就把星盘降为"今晚的一个问题"，产品改成睡前仪式日记。
   - 补充一点：转 A 解决不了这个问题。"AI 解读"恰恰是最拥挤的那个子类。
3. **东方月宿在美国没有认知度，素材刷不出来。** 市场审查承认，这方面没有任何量化数据。
   - **止损：**
     - 3 个账号累计 30 条帖子，没有一条超过 1 万播放，且主页点击率低于 1%：钩子失败，换素材方向。
     - 揭示完成的人里开始试用的不到 5%（样本至少 1,000 人，至少试过 2 版付费墙）：付费墙或身份钩子失败。
     - 付费投放时，每个试用的成本超过约 $8：停投。算法是年订净收入约 $42.5，乘以约 25% 的转付费率，每个试用的期望值约 $10.6，成本必须明显低于它。

---

## 7. 对 A 路线最有力的一句反驳

A 卖的是任何人在 ChatGPT 里免费就能拿到的"AI 解读"：只有 1/5 的 Gen Z 觉得它准，50% 的美国消费者更喜欢不用 GenAI 的品牌。为了它，A 要先付出后端、陪伴型聊天机器人法和"什么都不上传"这个承诺作废的代价，还会错过新年窗口。反过来，B+ 可以在拿到 Day-7 数据之后，把"守护者回应一句"加到已经预留好的 `lastSpoken` 上；A 却没法把砍掉的仪式再补回来。

---

**相关文件**
- docs/v1-core-framework.md
- docs/business-and-gtm-plan.md
- AGENTS.md
- ios/StillburnKit/Sources/StillburnKit/Core/Readings.swift
- ios/StillburnKit/Sources/StillburnKit/Core/Mansions.swift
- ios/StillburnKit/Sources/StillburnKit/Onboarding/OfferScreen.swift
- ios/StillburnKit/Sources/StillburnKit/Onboarding/OnboardingFlow.swift

**新补的来源**
- Co-Star 的人写短句加规则拼接：[Inverse](https://inverse.com/article/54991-costar-astrology-app-how-it-works)、[Wikipedia](https://en.wikipedia.org/wiki/Co%E2%80%93Star)、[Vice](https://www.vice.com/en/article/this-ai-can-write-your-horoscope)
- RevenueCat 定价：[revenuecat.com/pricing](https://www.revenuecat.com/pricing/)
- 已有的烧纸类 App：[Burn Notes](https://apps.apple.com/us/app/-/id6754650355)、[WorryBox](https://apps.apple.com/us/app/id6443819802)、[Release your burden](https://apps.apple.com/us/app/id6746893568)

其余数据引用自上游市场审查和合规审查，未重复核实。2027 年农历新年是 2 月 6 日，这是我凭记忆写的，请再核一次。