## 结论

**两条路都不选纯版本。建议以 B 为底：保留仪式核心，删掉操作上的麻烦，不删仪式本身。LLM 只放在两个位置：一是离线生产文案，二是对"每晚说的那句话"做一次简短回应。不做开放式"AI 占星师聊天"。**

依据有四条：

1. **美国这个品类里稳定赚钱的，靠的都是"作者声音 + 仪式/习惯"，AI 在它们那里只是附加项。**
   - CHANI 是 2025 年 11 月美国占星类收入第一，Co-Star 第二（来源：[Statista/AppMagic](https://www.statista.com/statistics/1451664/top-horoscope-apps-us-market-revenue/)）。CHANI 由真人撰写，带日记提示和冥想。
   - Co-Star 2023 年才加了 AI 问答 "The Void"，按次收费，是附加功能，不是主体（来源：[App Store](https://apps.apple.com/us/app/id1264782561?l=en-us)、[Daily Nexus 2026-05](https://dailynexus.com/2026-05-14/opinion-does-ai-have-a-place-in-astrology/)）。
2. **以 AI 为主体的占星产品，美国这边有两种结局：**
   - 爆一下就掉：Starla 6 月中峰值约 10 万下载/天、约 11.2 万美元净收入/天，到 7 月中跌到约 2 万/天。Appfigures 原话是 "not looking very sticky"（来源：[Appfigures 2025-07](https://appfigures.com/resources/insights/20250711)）。
   - 靠"真人/AI 按分钟计费 + 订阅暗坑"：Nebula 的母公司 Genesis 体系在 2026 年 6 月被 FTC 起诉（ROSCA），法院已发出 TRO 并冻结资产（来源：[FTC](https://ftc.gov/news-events/news/press-releases/2026/06/ftc-sues-stop-sprawling-enterprise-operating-unlawful-subscription-schemes)、[TNW](https://thenextweb.com/news/ftc-genesis-tech-subscription-schemes)）。
3. **"AI 读盘"本身被免费的 ChatGPT 替代了。**
   - 4 成 Gen Z 用过 ChatGPT 写星座或预测未来，只有 1/5 觉得准（EduBrain 调查，经 [AOL](https://www.aol.com/articles/gen-z-turning-chatgpt-predict-110000851.html) 转述）。
   - Gartner 2025 年 10 月调查：50% 的美国消费者更喜欢在面向消费者的内容里不用 GenAI 的品牌（来源：[Gartner 2026-03](https://www.gartner.com/en/newsroom/press-releases/2026-03-16-gartner-marketing-survey-finds-50-percent-of-consumers-prefer-brands-that-avoid-using-genai-in-consumer-facing-content0)）。
   - 所以，把"我们接了大模型"当卖点没有差异化。
4. **AI 确实能提高收入，但留存更差。**
   - RevenueCat 2026：AI App 第一年实际 LTV 高 41%（中位数 $30.16 对 $21.37），但月订留存差 36%（来源：[RevenueCat](https://www.revenuecat.com/blog/growth/subscription-app-trends-benchmarks-2026.md)）。
   - 能把这份"溢价"拿到又不掉留存的做法，是 Headspace 的 Ebb、Moonly 的免费 AI 那样，把 AI 嵌进已有的习惯里，而不是让 AI 本身当产品。

**对 Stillburn 的具体含义：**
- 星盘的价值"几乎全在文案上"，而 27 宿画像、11 种日子文案、符纸提示全是占位（`docs/v1-core-framework.md:91`、`:96-99`）。这是现在最大的风险，比 A/B 之争更急。
- LLM 最划算的第一个用法是"离线批量生成 + 人工改定"，把这几百条文案做出来。这样不需要后端，也不破坏"纯本地"。
- 第二步再在 `docs/v1-core-framework.md:136` 预留的入口上线"守护者对今晚那句话的一句回应"。这才需要后端，属于 v1.1/v2 的付费增量。

---

## 1. 美国占星/灵性/冥想订阅 App：谁在赚钱、靠什么

| 产品 | 模式与价格 | 量级（均为第三方估算，除非注明） | 来源 |
|---|---|---|---|
| **CHANI** | 纯订阅：$11.99/月、$107.99/年；真人占星师撰写 + 冥想/日记 | 2025-11 美国占星收入第一，Co-Star 第二；约 $40万–50万/月（Adapty 2026-10 估 $500K/月）；Inc. 估年收入约 $1400 万（二手转引） | [Statista](https://www.statista.com/statistics/1451664/top-horoscope-apps-us-market-revenue/)、[Adapty](https://adapty.io/paywall-library/chani/)、[Foundry 转引](https://www.builtbyfoundry.io/blog/chani-nicholas-chani-astrology-app) |
| **Co-Star** | 免费 + Pro 订阅（约 $8–8.99/月）+ AI "Void" 按次付费（5 问 $2.99、25 问 $6.99） | 约 430 万 MAU；2026 年春被 Midjourney 收购，条款未披露。收入估算差距极大（月收入 <$1万 到年收入 $880 万），**拿不准** | [Engadget](https://www.engadget.com/2222797/midjourney-is-buying-horoscope-app-co-star/)、[Gizmodo](https://gizmodo.com/were-at-a-crazy-moment-in-history-midjourney-buys-astrology-app-co-star-2000790434)、[Daily Nexus](https://dailynexus.com/2026-05-14/opinion-does-ai-have-a-place-in-astrology/) |
| **Nebula (OBRIO/Genesis)** | 多档订阅 + 真人/顾问聊天按分钟扣点数（约 $2–10/分钟，点数包 $19.99/$49.99/$99.99） | 2024-07 美国占星收入第一（Statista）；2023-12 ARR 约 $5000 万（公司口径）；2026-06 被 FTC 起诉（ROSCA：误导性"免费试用"、难以取消）；Adapty 标注"已从 App Store 下架"，**未能独立核实** | [Statista topic](https://statista.com/topics/12325/horoscope-and-astrology-apps)、[TNW 2024](https://thenextweb.com/news/ukrainian-startup-astrology-app-nebula-thriving-despite-war)、[FTC](https://ftc.gov/news-events/news/press-releases/2026/06/ftc-sues-stop-sprawling-enterprise-operating-unlawful-subscription-schemes)、[Adapty](https://adapty.io/paywall-library/nebula-horoscope-astrology/)、[Trustpilot](https://uk.trustpilot.com/review/asknebula.com) |
| **The Pattern** | $14.99/月、$83.99/年，另有一次性"合盘包"等消耗品 | 2026-10 约 $10 万/月，明显在下滑 | [Adapty](https://adapty.io/paywall-library/the-pattern/) |
| **Sanctuary** | 真人按分钟（首 5 分钟 $4.99）+ 订阅 $14.99/月、$49.99/年 | 无近期收入数据；融资约 $450万–650万 | [App Store](https://apps.apple.com/app/id1417411962)、[AlleyWatch 2021](https://alleywatch.com/2021/05/sanctuary-virtual-text-online-astrological-taror-psychic-readings-ross-clark/) |
| **Moonly** | AI 聊天免费，深度内容/个性化解读/课程付费，订阅 $198（周期未说明，推测为年） | 创始人自述累计下载超 1000 万、累计收入 $2000 万、30 日留存约 24%；第三方估约 $10 万/月，两者对不上 | [白鲸出海](https://www.baijing.cn/article/55812)、[Screensdesign](https://screensdesign.com/apps/moonly-moon-phases-calendar/) |
| **Hint** | AI + 真人占星师订阅 | 未找到收入数据 | [Entrepreneur](https://uk.entrepreneur.com/technology/how-hint-app-brings-astrology-and-ai-together-for-emotional/498740) |
| **Starla（AI 占星）** | $14.99/月 | 2025-06 起几周内约 220 万用户、$250 万流水，随后快速回落 | [Appfigures](https://appfigures.com/resources/insights/20250711) |
| 对照：**Calm** | 订阅 | 2023 年约 $3 亿（Business of Apps 估），付费用户约 450 万 | [BoA](https://www.businessofapps.com/?p=60332) |
| 对照：**Headspace** | 订阅 + B2B；AI 伴侣 Ebb | 2025 年 App Store 消费端约 $3900 万（AppMagic，不含 B2B）；Ebb 用户参与度高 34%（公司口径） | [Udonis](https://www.blog.udonis.co/statistics/headspace)、[BusinessWire](https://www.businesswire.com/news/home/20241010397470/en/Mental-Health-Company-Headspace-Launches-Empathetic-AI-Companion) |
| 对照：**Hallow**（祷告仪式） | $8.99/月 | 2025 年净收入约 $4000 万（Appfigures） | [Appfigures](https://appfigures.com/resources/insights/hallow-lent-surge-prayer-app-revenue) |
| 对照：**Waking Up** | $19.99/月、$149.99/年 | 2026 年初 iOS 约 $70 万/月（Sensor Tower，二手转引） | [Foundry](https://www.builtbyfoundry.io/blog/sam-harris-waking-up-meditation-app-empire) |

**市场量级：**
- 能找到的 Sensor Tower 占星专项数据只到 2019 年：美国前 10 名合计 $3970 万（来源：[TechCrunch](https://techcrunch.com/2020/03/02/top-10-u-s-astrology-apps-drew-in-40m-in-2019-up-65-from-2018)）。
- 2025 年 Statista 榜单的金额在付费墙后。
- 头部单个 App 大致在每月几十万美元量级，与冥想/祷告类的头部（每月数百万美元）差一个数量级。
- 各种"全球占星 App 市场 $12.6 亿–$47.5 亿"的报告口径混乱，不可信。

**变现模式小结：**
- 美国头部（CHANI、Co-Star、The Pattern）以订阅为主，单次付费读盘/合盘作为补充。
- 按分钟计费的真人/AI 聊天在美国集中在 Nebula、Sanctuary 这类"psychic"市场型产品，口碑和监管风险都高。
- 这个模式在印度效果最好：AstroSage 的 AI 占星师 11 个月收入超 ₹60 crore，占其收入约 60%（来源：[Outlook India](https://www.outlookindia.com/national/astrosage-ai-rahasya-veda-ai-astrologer-1-million-followers-rs-60-crore-revenue-astrology-app-india)）。但这是印度市场，不能直接类比美国。

## 2. LLM 进来之后发生了什么

- **AI 被做成附加层的（效果可以）：**
  - Co-Star Void：2023 年起按次付费，没有看到大规模反弹的报道。
  - Headspace Ebb：2025 年对话 1150 万分钟（来源：[Headspace](https://www.headspace.com/articles/headspace-2025-year-in-review)）。
  - Moonly：AI 免费作为引流，30 日留存约 24%（自述）。
- **AI 就是产品本身的（爆发后流失）：** Starla 在 TikTok 爆红后数周内回落（见上）。
- **需求端：**
  - Pew 2025：美国 30% 成年人每年至少看一次占星/塔罗/算命，其中占星 28%。
  - 18–49 岁女性 46% 看占星。
  - 但 20% 只是"为了好玩"，10% 认为"有帮助"；30 岁以下认为有帮助的占 17%（来源：[Pew](https://www.pewresearch.org/religion/2025/05/21/3-in-10-americans-consult-astrology-tarot-cards-or-fortune-tellers/)）。
- **反感点：**
  - 不准，只有 1/5 认为 ChatGPT 预测得对。
  - "AI 不懂这门手艺的细微之处"，AI 把解读压扁成算法输出（来源：[Daily Nexus](https://dailynexus.com/2026-05-14/opinion-does-ai-have-a-place-in-astrology/)）。
  - 有从业者以"保证是真人"作为卖点（来源：[Digital Trends](https://www.digitaltrends.com/computing/ai-psychics-readings-human-pushback/)）。
  - Gen Z 中 41% 看到明显由 AI 生成的营销会降低对品牌的信任（来源：[Klaviyo](https://klaviyo.com/blog/how-gen-z-use-ai)）；30% 认为用 AI 的品牌"不真诚"（来源：[IAB/Tubefilter](https://www.tubefilter.com/2026/01/15/iab-generative-ai-protocol-consumer-study)）。
- **接受度：** 也有人正是想要 AI 的"客观解读"（来源：[PBS](https://www.pbs.org/newshour/arts/more-tarot-readers-are-turning-to-ai-for-advice-another-sign-of-our-growing-reliance-on-chatbots-for-emotional-support)）。所以接受度不是零，但对 Stillburn 来说，"AI"这个词不应出现在卖点里。
- **对焦虑用户的额外成本：** 开放聊天需要危机内容审核。Co-Star 拒答约 20% 的问题，原因是自伤风险。这会给一个"纯本地、不收集数据"的产品带来后端、隐私、安全三重成本。

## 3. 仪式感/触感/美学型 App 的表现

- **成功案例：**
  - Hallow（祷告仪式）：2025 年约 $4000 万，四旬期出现可预测的收入高峰。
  - Finch（养宠式自我照顾）：约 $100 万/月，估算无日期（来源：[Adapty](https://adapty.io/paywall-library/finch/)）。
  - CHANI（仪式化日记 + 冥想 + 真人声音）：占星类收入第一。
  - 共同点：每天都有一个固定动作，有一个稳定的"声音/人格"，内容持续更新。
- **失败/警示：**
  - The Pattern：以深度画像和音频为卖点，估算降到约 $10 万/月。
  - Starla：靠噱头传播，留存不住。
  - 没有找到"重美学、轻内容"的独立成功案例。**拿不准**是否存在反例。
- **含义：** 仪式感能撑住留存，前提是每晚有新内容可拿。Stillburn 圣所的誓不变（`docs/v1-core-framework.md:33`），那么每晚的新鲜感只能来自星盘文案。而这部分现在全是占位。

## 4. 东方元素是加分还是门槛

- **加分的证据：** 2025–26 年 "very Chinese time / Chinamaxxing" 在 TikTok 上走红，美国年轻人追捧中式养生的审美与生活习惯（来源：[NBC News](https://www.nbcnews.com/pop-culture/viral/turning-chinese-trend-tiktok-social-media-rcna255478)、[Korea Times 2026-02](https://www.koreatimes.co.kr/amp/world/20260210/a-very-chinese-time-how-memes-are-paving-way-for-soft-power-shift)）。但没有资料把这股潮流和八字/占星直接联系起来。
- **门槛的证据：**
  - 没有找到任何 Bazi、I Ching、生肖类 App 在美国有可观下载或收入的数据。现存的这类 App 都是长尾小产品（如 [The Origin](https://apps.apple.com/us/app/-/id6755220499)、[E-Bazi](https://apps.apple.com/us/app/e-bazi-ai/id1363080916)）。
  - 宿曜在美国几乎没有认知度，**没有数据**。
  - 美国占星收入头部全是西方占星。
  - 美国 Gen Z 对佛教兴趣的量化数据也没找到，只有零散报道（来源：[Lion's Roar](https://lionsroar.com/spiritual-free-agents-the-buddhists-of-gen-z/)）。
- **判断：** 东方元素作为"材质和图像的神秘感"是加分项；作为需要理解的术语体系是门槛。这和 `docs/v1-core-framework.md:21` 的定稿一致（"神秘感来自材质和图像，不来自陌生术语"），应坚持。梵文标记、守护尊画像可以保留，但不要求用户理解。

## 5. 价格与硬付费墙

现定价在 `ios/README.md:137`（`app.stillburn.ios.yearly` $49.99 含 3 天试用、`weekly` $6.99），定价策略在 `docs/business-and-gtm-plan.md:36-37`。

- **周订 $6.99：** 低于 Adapty 统计的北美周订中位数 $8.49。2025 年周订占全部订阅收入 55.5%，但 D380 留存只有 5.5%，年订为 19.9%（来源：[Adapty](https://adapty.io/blog/weekly-monthly-annual-subscription-plan/)）。价格合理，有上调空间。
- **年订 $49.99：** 高于全球年订中位数 $38.42，远低于 CHANI 的 $107.99 和 The Pattern 的 $83.99。对"轻度焦虑、20–35 岁"这群人可以接受，可以测到 $59.99–69.99。
- **3 天试用：**
  - RevenueCat 2026：短于 4 天的试用转化中位数 25.5%，17–32 天为 42.5%；3 天试用 55.4% 的取消发生在第 0 天。
  - Adapty：Lifestyle 类加试用反而让 LTV 降 21.2%；Health & Fitness 类年订占收入 60.6%。
  - 两份数据方向不完全一致。建议做 A/B：年订 7 天试用 vs 3 天试用；周订不带试用。
- **硬付费墙：** 数据支持保留。RevenueCat 2026：D35 试用转付费 10.7% 对比免费增值 2.1%；D60 每安装收入 $3.09 对比 $0.38；而年订 12 个月留存 27% 对比 28%，几乎没差别。"揭示 + 镜子免费"作为可分享的瞬间（`docs/v1-core-framework.md:76`）是正确的折中。
- **合规红线：** FTC 正在严打"周订 + 试用 + 难取消"（Genesis/Nebula 案）。现有条款文案 "3 days free, then $49.99 a year. Renews until you cancel."（`ios/StillburnKit/Sources/StillburnKit/Core/Membership.swift:36`）是清楚的。务必保持：价格清楚写出、不用 $0.99 之类的诱饵价、取消路径一步可达。

## 拿不准的地方

- 所有单个 App 的收入都是第三方模型估算（AppMagic、Appfigures、Adapty、Screensdesign），彼此差距常达 10 倍以上。
- Co-Star 收入、Nebula 是否已下架都无法核实。
- 没有找到美国 AI 占星 App 的留存/付费率公开数据，只有 Starla 的趋势和 Moonly 的自述。
- 东方玄学 App 在美国的表现没有任何量化数据。