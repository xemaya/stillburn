# Stillburn 上架与合规风险审查（只读，未改任何文件）

## 结论

1. **最大的上架风险是 4.3(b)，不是订阅。** 指南原文把 fortune telling 列为饱和品类："will not accept new submissions unless they offer a meaningfully different or improved experience"。Stillburn 现在给审核员的第一条路径是：生日 → 本命宿/守护尊揭示 → 硬付费墙，付费墙第一条卖点写的是 "Your sign in the old sky, and each day read for it"（OfferScreen.swift:26）。这几乎就是 Apple 拒信模板里的 "primarily features astrology, horoscopes … zodiac reports"。
2. **A 路线解决不了 4.3(b)，还会让情况更糟。** "AI 占星/AI 塔罗聊天"是近两年最拥挤的子类，论坛上一个带 AI 解读的塔罗日记 App 就被按占星类拒过。界面一简化，审核员唯一能认出的差异（拂尘、烧符、按印立誓这些手势仪式）也没了。A 路线还额外带来一整层新的监管：5.1.2(i) 第三方 AI 要单独明示同意；加州 SB 243 和纽约的陪伴型聊天机器人法有自伤处置协议，加州还有个人诉权；伊利诺伊、内华达禁止 AI 提供心理治疗；华盛顿州 My Health My Data Act。此外还有隐私文案要整体重写、账号与服务器端删除等。
3. **从合规和速度看，B 路线明显更容易过审，但必须"去占星化包装"。** 要卖的是"睡前把事放下的手作仪式"，星盘只作每晚的引子。具体是：付费墙卖点重排；元数据里不用 horoscope/astrology/fortune/zodiac；运势文案去掉 "sign nothing" 这类吉凶指令；审核备注附演示视频。另外梵文/心咒核对（§6.3）在任何路线下都是上架前必须完成的事：它直接对应指南 1.1.5 "inaccurate or misleading quotations of religious texts"。
4. **订阅实现整体合规度高。** 价格从 StoreKit 取、试用资格有校验、有恢复购买、显示了到期后扣费金额。要补的主要有四处：隐私政策只是 App 内弹层，没有托管 URL；法律链接字号和对比度偏低；拉不到商品时没有任何出口；求助入口在付费墙之后，没订阅的人看不到。
5. **商业计划里有一处会推翻"纯本地"承诺：** 用 TikTok Spark Ads 按 RevenueCat 试用事件优化投放（business-and-gtm-plan.md:62）。这意味着要接 ATT 和 tracking，PrivacyInfo、隐私标签、App 内隐私说明 "nothing is sent to us"（KeeperSheets.swift:174）都得同步改。两条路线都受影响。

---

## 1. 4.3(b) 饱和品类

**指南原文要点**（https://developer.apple.com/app-store/review/guidelines/ ，4.3(b)）：fortune telling 与 dating、flashlight 等并列，"meaningfully different or improved experience" 是唯一的通过条件；反复提交可能被移出开发者计划。

**近年案例**
- 2026-08，Asterly（后来改名 Dark Hours）因含 "Tarot card of the day" 被拒，审核委员会维持原判。Gruber 先撰文批评 Apple，次日撤回，承认拒审正确。https://daringfireball.net/2026/08/retraction_app_store_rejection_of_the_week
- 2026-10，AstroCure 删掉娱乐功能、只留真人占星咨询，仍被认为 "not offering anything new"，审核员电话建议撤回提交。https://developer.apple.com/forums/thread/852875
- 2026-11，一个以游戏为主、占星为辅的 App 被 4.3(b) 拒了多次，并收到"反复提交可能被移出计划"的警告。社区建议：只要 App 里有 readings，就会继续被归为占星。https://developer.apple.com/forums/thread/855260
- 2024-10，带 AI 解读的塔罗日记 App 被归入 astrology/fortune telling。有人二手转述它后来过审，但没有确认；Apple 员工建议去约 Meet with Apple 的 App Review 咨询。https://developer.apple.com/forums/thread/767200
- 更早的一批：https://developer.apple.com/forums/thread/751877 、/737999 、/758591 。2020 年 Struck（Co-Star 风格的约会 App）也是多次被拒才过：https://techcrunch.com/2020/07/20/after-numerous-rejections-strucks-dating-app-for-the-co-star-crowd-hits-the-app-store/amp

**能过审的写法（共同点）**：占星/命理只是一个更大品类的功能（日记、正念、游戏、教育），不是产品主体；元数据、截图、审核备注都围绕核心交互；不出现每日运势或吉凶判断。

**Stillburn 现状里触发 4.3(b) 的点**
- 框架文档把星盘定成"付费理由"（v1-core-framework.md:15），付费墙也把它排第一（OfferScreen.swift:26）。
- "今日运程"本质是宿曜吉凶日：Readings.swift:53 "risk nothing you could not stand to lose"，:55 "Begin nothing and sign nothing"。这和 KeeperSheets.swift:126 "makes no predictions" 以及框架 §6.4 自相矛盾。Mansions.swift:84 还出现了 luck。
- 付费墙标题行直接显示 "\(mansion.name) · \(guardian.name)"（OfferScreen.swift:38）。
- 营销稿 "Eastern metaphysics says one of 8 Guardians has walked behind you…"（business-and-gtm-plan.md:51）、"If you were born in 1998…"（:58）。2.3.1 规定站外营销也必须和 App 实际一致，这类稿件会进一步把产品定性为命理。

**B 路线怎么过**
1. 定位：Lifestyle 类，"一个 3 分钟的睡前放下仪式"。卖点顺序改成 Ward（写下、烧掉）→ Sanctuary（一条誓）→ Compass（今晚的提示）。
2. Compass 文案只写"今晚可以问自己什么"，不写"今天宜/忌"。删掉 sign nothing、travel、risk、luck 等吉凶词。
3. 商店名称、副标题、关键词、截图不用 astrology/horoscope/zodiac/fortune/tarot。截图首屏放烧符和按印的动态。
4. 审核备注写清楚三个互动机制和"无预测"声明，附 30 秒演示视频，并提供沙盒账号说明（硬付费墙必须让审核员能走通）。
5. 首次提交被拒时，在 Resolution Center 回复，要求对方指出"哪部分不可区分"，并申请 App Review 咨询。不要换个皮反复提交。

**A 路线怎么过**：要过只能靠"AI 反思日记/睡前情绪整理"定位，并完全去掉命理外观。但这样一来同时踩进 AI 陪伴和心理健康的监管区（见第 3 节），而且"AI 每晚回应你"在 4.3(b) 下也不构成"meaningfully different"。

---

## 2. 订阅（3.1.1 / 3.1.2 / Schedule 2）逐条核对 OfferScreen.swift

| 要求 | 实现 | 结论 |
|---|---|---|
| 用 IAP 解锁（3.1.1） | StoreKit 2，AppStoreSubscriptions.swift:31-51 | 合规 |
| 恢复购买（3.1.1） | 付费墙 "Restore"（OfferScreen.swift:66）调用 `AppStore.sync()`（AppStoreSubscriptions.swift:63-66）；书主页也有 | 合规 |
| 周期 ≥7 天（3.1.2(a)） | 周订 P1W、年订 P1Y（Stillburn.storekit） | 合规 |
| 持续价值（3.1.2(a)） | B 路线是 27 宿 × 11 种日子的确定性文案，约 27 天一轮，而且目前全是占位（框架 §4 表格） | **风险**：$6.99/周对静态文案，审核员可能质疑"ongoing value"。要把仪式本身、每晚不同的提示、季节内容写进审核备注 |
| 付费前说清得到什么（3.1.2(c)） | 三条卖点（:25-29） | 基本合规，建议按第 1 节重排 |
| 订阅名称、时长、价格（Schedule 2 §3.8(b)） | 卡片上有 "Yearly/Weekly"、价格、"a year/a week"（:157-160） | 合规。名称是 9.5pt 的 meta 样式，偏小 |
| 实际扣费金额是最显眼的价格元素 | 价格 26pt 大字；年订的折合周价只在无试用时出现在小字里（:87） | 合规 |
| 试用说明 | 按钮 "Begin 3-day trial"，下方 "3 days free, then $49.99 a year. Renews until you cancel."（Membership.swift:32-37）；周订标注 "No free trial"（:89） | 合规。建议加 "Cancel anytime in Settings" |
| 只对有资格的账号显示试用 | `isEligibleForIntroOffer`（AppStoreSubscriptions.swift:20-22） | 合规（这是常见拒因，这里做对了） |
| 隐私政策与 EULA 的可用链接 | Terms 指向 Apple 标准 EULA（:18），Privacy 只是 App 内弹层（:68, :75） | **要补**：5.1.1(i) 要求在 ASC 元数据里填托管的隐私政策 URL（README 的 "Before sale" 也写了）。付费墙最好直接给 URL；ASC 的描述或 EULA 字段也要放 Terms 链接 |
| 法律文字清晰醒目 | Restore/Terms/Privacy 是 9.5pt、72% 不透明度（:148），条款文字 12pt、78% | **中风险**：3.1.2 常见拒因之一是"不够 clear and conspicuous"。建议 ≥11pt、不透明度 ≥85% |
| 硬付费墙 | 无关闭按钮（:7 注释 "There is no way past it"） | 指南不禁止硬付费墙，但会放大 4.3(b) 观感 |
| 商品加载失败 | 只显示 "Try again"（:109-115），无其他出口 | **风险**：审核时 IAP 没随版本提交或拉取失败，审核员会卡死在这里，按 2.1 拒。IAP 商品必须和首个版本一起提交 |
| 设备 | `TARGETED_DEVICE_FAMILY = 1`（project.pbxproj:204,236），仅 iPhone | 审核员常在 iPad 兼容模式下测，要检查布局 |
| RevenueCat 接入后 | README 已注明隐私文本、PrivacyInfo、隐私标签要跟着改 | 待办 |

另外：免费部分只有揭示和镜子（AppShell.swift:30-33）。指南不要求付费前给免费价值，但为了 4.3(b) 的观感，建议**第一晚开放一次烧符**作为体验。

---

## 3. 心理健康相关：v1 现状，以及 A 路线带来的变化

**指南**
- 1.4.1 只管"诊断/治疗类医疗 App"。Stillburn 只要不宣称缓解焦虑、不用 therapy/diagnosis 等词，就不进入医疗审查。代码里没有找到 anxiety/therapy/diagnos 字样，合规。
- 5.1.1(ix)：healthcare 属于受监管领域，"应由提供该服务的法律实体提交"。A 路线一旦宣传成"帮你处理焦虑"就会碰到这条。
- 5.1.2(i)（2025 新增）原文："You must clearly disclose where personal data will be shared with third parties, including with third-party AI, and obtain explicit permission before doing so."

**v1（B 路线）现状**
- 求助页只写了美国号码（SanctuaryScreen.swift:633-640：988 电话/短信、741741）。但计划首发还包括 UK/CA/AU（business-and-gtm-plan.md:6）。741741 只在美国有效，英国、加拿大、澳洲各有自己的危机热线（英国 Samaritans 116 123、澳洲 Lifeline 13 11 14 等，号码请再核实）。**上架这些区之前要按 storefront 做本地化，否则就只上美国区。**
- 求助入口 "Talk to someone tonight" 只在书主页（KeeperScreen.swift:73），而书主页要订阅后才能进。没订阅或订阅过期的人在付费墙上找不到求助入口。建议在付费墙或封面上也放一个低调入口。
- SafetyCheck（AppStore.swift:367-416）只覆盖英文、只做短语匹配。漏判举例："kms"、"unalive"、"hang myself"、"overdose"、"can't go on"（wishes 里只有 "want to go on" 的否定形式）、"no one would miss me"。README 自己也写了上线前需要有人审。对 B 路线来说够当底线，但要扩词表并由专人审核。
- 好的一面：Ward 的文字从不落盘，每晚的话只存最近一条且只在本机，语音强制在设备端识别（`requiresOnDeviceRecognition`）。和 PrivacyInfo 里"不收集数据"的声明、两条用途说明（project.pbxproj:187-188）一致。

**A 路线（LLM 回应深夜倾诉）风险怎么变**

| 维度 | 变化 |
|---|---|
| 自伤内容 | 从"命中关键词就弹求助页"变成"模型会对自伤内容生成回应"。需要三层：输入侧分类器（`is_crisis`）、输出侧过滤、危机分支用写死的流程而不是模型生成。加州 SB 243（2026-01-01 生效）要求陪伴型聊天机器人有防止产出自伤内容的协议、转介危机服务、在官网公开协议，并有个人诉权（每次违规最低 $1,000）。纽约陪伴型聊天机器人法（2025-11 生效）要求识别自杀意念并转介，州检察长可按每天 $15,000 罚。"守护尊每晚回应你"拟人化、跨多晚延续，很可能落进陪伴型聊天机器人的定义。来源：https://legiscan.com/CA/text/SB243/2025 ，https://stateline.org/2026/01/15/ai-therapy-chatbots-draw-new-oversight-as-suicides-raise-alarm/ |
| 幻觉建议 | 模型可能就药物、分手、辞职、财务给出具体指令。确定性文案已经有 "sign nothing"，模型只会更不可控。要限定输出形态（例如只输出一句反思、不给行动建议），并做评测集 |
| 执业限制 | 伊利诺伊《Wellness and Oversight for Psychological Resources Act》（2025-08）、内华达 AB 406 禁止 AI 提供相当于心理治疗的服务，有评论认为冥想、日记类 App 也可能被波及。只要"缓解焦虑 + AI 回应倾诉"出现在营销里，就有被认定为"治疗性沟通"的风险。https://www.dlapiper.com/en-ca/insights/publications/2025/08/ai-mental-health-chatbots |
| 责任 | 现在 Character.AI、OpenAI 都有与青少年自杀相关的诉讼，原告律师很活跃。要上 18+ 年龄门槛、AI 身份披露、免责条款，也要考虑保险 |
| 指南 1.2 | 1.2 明确包括 "AI content creation apps"，要有内容过滤、举报机制和公开联系方式。私密的一对一生成是否适用有争议，保守做法是加上"举报这条回应" |
| 隐私 | 语音可以继续在设备端转写、只上传文字，但现有承诺都要重写："录音不保存、不上传；文字只存在本机"（v1-core-framework.md:142），"There is no account and no server: nothing is sent to us"（KeeperSheets.swift:174），用途说明 "Nothing is sent anywhere"（project.pbxproj:188）。不改就违反 5.1.1/2.3.1，还可能构成 FTC 法第 5 条的欺骗（先例：2023 年 FTC 因 BetterHelp 违规共享心理健康数据罚 780 万美元）。还需要：5.1.2(i) 的独立同意页，点名 AI 提供方；PrivacyInfo 里的 `NSPrivacyCollectedDataTypes` 要加 Other User Content（可能还有 Health）；隐私标签同步；有账号或服务端数据时，"抹去一切"必须同时删服务器数据，且 App 内要能删账号（5.1.1(v)）；和 LLM 厂商签 DPA，选零数据保留；华盛顿州 MHMDA 把心理健康信息列为消费者健康数据，有个人诉权，要单独同意和单独的隐私声明；英国 GDPR 下心理健康属于第 9 条特殊类别，需要明示同意；CCPA 对小公司可能未达门槛，但敏感个人信息的条款要看清 |
| 成本 | Token 成本不是问题。按每晚约 2k 输入 + 300 输出估算：Sonnet 5.5（$2/$10 每百万 token）约 $0.007/晚，约 $0.21/月/活跃用户；Haiku 5.5（$0.10/$0.50）约 $0.01/月。年订扣掉 15% 佣金后每月约 $3.5。真正的成本在后端、内容安全分类、监控与事件响应、法务和隐私文件，以及 SB 243 的年度报告（2027-07 起）。商业计划里 "<$0.02/subscriber/month"（business-and-gtm-plan.md:41）只在 Haiku 级模型、调用很少时成立 |

---

## 4. 宗教与文化挪用

**事实核对**
- 8 位守护尊和十二支的对应关系，与日本"十二支守り本尊"一致：千手→子，虚空蔵→丑寅，文殊→卯，普賢→辰巳，勢至→午，大日→未申，不動→酉，阿弥陀→戌亥。来源可以写成"日本守护本尊习俗"。
- 但 Mansions.swift:5 和框架 §4 说守护尊与宿曜经"同出一脉"，这点存疑。宿曜经确由空海于 806 年带回，但"生肖守り本尊"是后来的民俗。对外文案（KeeperSheets.swift:124-125）目前把两者分开写，问题不大；代码注释和营销里不要合并成同一传统。
- 心咒（guardians.json）：不動 `namaḥ samanta vajrāṇāṃ hāṃ` 与日本通行真言一致。千手用的是 `oṃ maṇi padme hūṃ hrīḥ`，这是藏传六字真言后面加了千手的种子字，属于拼接。据我所知日本通行的千手真言是 oṃ vajra-dharma hrīḥ。虚空藏、普贤、势至三条是框架 §6.3 自己承认的"通用构造"。日本通行版本据我了解分别是：虚空藏 namo ākāśagarbhāya oṃ ārya kamari mauli svāhā，普贤 oṃ samaya stvaṃ，势至 oṃ saṃ zaṃ zaṃ saḥ svāhā。大日 `oṃ vairocana māla svāhā` 查不到出处，通行的是 oṃ a vi ra hūṃ khaṃ（胎藏）或 oṃ vajra dhātu vaṃ（金刚界）。阿弥陀 `oṃ amitābha hrīḥ` 接近藏传写法。**以上通行版本都需要真言宗或梵文专家确认。** 种子字（hrīḥ/trāḥ/dhīḥ/aṃ/saḥ/vaṃ/hāṃ）与日本惯例一致。星图上二十七宿的梵文缩写（Mansions.swift:22-28）也要一起审。
- 上架层面的意义：编造或拼接的真言如果被定性为"misleading quotations of religious texts"，就踩到 1.1.5；而且社群很容易拿这个挑错。

**反弹风险**：中等，可控，主要看包装。
- 风险点：把菩萨、明王改称 "Guardian Archetype" 并塞进 $6.99/周的产品；营销里把神祇写成"知道毁掉你平静的那个防御习惯"（business-and-gtm-plan.md:51）；ASMR 视频里按住写着 ॐ 的印（:54）。2018 年 Sephora 的 "Starter Witch Kit" 因白鼠尾草和把灵性实践商品化被批，两天内撤下，这是最接近的先例：https://www.buzzfeednews.com/article/laurenstrapagiel/sephora-starter-witch-kit-pinrose-white-sage
- 有利的一面：日本本就有把守り本尊做成护符出售的商业传统；烧掉写有种子字的纸，也有寺院"お焚き上げ"焚化旧护符的先例。
- 框架定的"宗教来源只写进协议、About 和商店描述，界面不提"（v1-core-framework.md:34）可以理解，但"刻意淡化来源 + 收费"正是挪用批评的主要角度。

**缓解办法**：真言/梵文完成核对，并请一位日裔或亚裔佛教背景的顾问署名；About 写明具体来源（日本守り本尊、宿曜经）；营销不用 "Eastern metaphysics" 这类泛化说法；守护尊揭示保持免费（现在就是）；神像不做成戏谑贴纸或分享模板。

---

## 5. 新加坡主体面向美国卖订阅：需要注意的点

- Apple 是记录卖方（merchant of record），美国各州销售税由 Apple 代收代缴。佣金：加入 Small Business Program 是 15%，订阅满一年后也是 15%。
- ASC 里要填 W-8BEN-E。新加坡和美国没有全面的所得税协定。App Store 收入是否会被美国预扣，网上说法不一，没能核实，**请会计或 Apple Finance 确认**。参考：https://developer.apple.com/help/app-store-connect/provide-tax-information/provide-us-tax-information
- 新加坡公司所得税 17%（有部分豁免）。新加坡用户的 GST 由 Apple 作为电子平台代收；海外 B2C 收入通常零税率，需会计确认。
- 美国自动续订法：加州 ARL 修订版自 2025-07 生效；ROSCA 仍然适用。FTC 的 click-to-cancel 规则已于 2025-07 被第八巡回法院撤销。试用和续订的披露按第 2 节做到位即可，退订由 Apple 处理。
- 纽约刑法 §165.35 把收费算命列为 B 级轻罪，但有"纯娱乐"豁免，州议会也有废除法案。实际执法风险低，但条款里应写明 "for reflection and entertainment; no predictions"。来源：https://nysenate.gov/legislation/laws/PEN/165.35
- 如果开放欧盟区，必须声明 DSA trader 身份并公开地址和电话。建议首发只上美国，或美、英、加、澳。
- 接入 TikTok 归因或事件回传：需要 ATT 弹窗，PrivacyInfo 里 `NSPrivacyTracking` 设为 true 并列出 tracking 域名，隐私标签改为"用于追踪"。
- 年龄分级：2025 年起问卷增加了 13+/16+/18+ 档和 medical/wellness 话题的题项。A 路线建议 18+。
- 出口合规：只用 HTTPS 时设置 `ITSAppUsesNonExemptEncryption=NO`。

---

## 6. 上架阻断项清单

**B 路线（纯本地 + 仪式）**
1. 【4.3(b)】付费墙卖点重排、去掉吉凶文案（OfferScreen.swift:26；Readings.swift:50-57；Mansions.swift:84）；元数据和截图去命理词；审核备注加演示视频。
2. 【1.1.5】§6.3 的心咒和星宿梵文标记完成专家核对，或换成通行版本（guardians.json；Mansions.swift:27-28）。
3. 【内容】27 宿画像、11 种日子、符纸提示语目前都是占位（框架 §4 表格）。带占位内容提交会按 2.1 被拒，也撑不起 3.1.2(a) 的"持续价值"。
4. 【5.1.1(i)】托管的隐私政策 URL 填进 ASC，并在付费墙上给出链接。
5. 【3.1.2】放大法律链接和条款文字（OfferScreen.swift:102, :148）；IAP 商品和订阅组随首个版本提交。
6. 【安全】求助热线按 storefront 本地化，否则只上美国区；未订阅用户也要能找到求助入口；SafetyCheck 词表扩充并由专人审核。
7. 【元数据】正式的 Bundle ID 和 Team（README 注明 `app.stillburn.ios` 是占位）。
8. 如果按计划接 RevenueCat 和 TikTok 归因：PrivacyInfo、隐私标签、App 内隐私说明 KeeperSheets.swift:172-175 同步更新，并加 ATT。

**A 路线（简化界面 + LLM，需要后端）**：B 的第 2、4、5、7、8 条全部照样需要。第 1 条也需要，而且更难过，因为同时要去掉 AI 占星的外观。另外还要：
9. 【5.1.2(i)】发送到第三方 AI 之前有独立的明示同意页，点名提供方；拒绝时仍能使用基础功能（5.1.1(ii) 规定付费功能不能依赖授权数据）。
10. 【隐私声明重写】用途说明（project.pbxproj:187-188）、App 内隐私说明、框架 §7 的"不上传"承诺；PrivacyInfo 的 `NSPrivacyCollectedDataTypes`；隐私标签；与 LLM 厂商的 DPA 和零数据保留。
11. 【SB 243 / 纽约】自伤处置协议在官网公开、写死的危机转介、AI 身份披露；守护尊不以第一人称"神"的口吻持续对话，以免被认定为陪伴型聊天机器人。
12. 【伊利诺伊 / 内华达 / 1.4.1 / 5.1.1(ix)】营销和 App 内不出现 anxiety relief、therapy、heal；回应限定为"一句反思"，不给行动建议。
13. 【1.2】回应的举报入口、内容过滤、公开联系方式。
14. 【5.1.1(v)】有账号或服务端数据时，App 内能删账号；"抹去一切"同时删除服务端数据。
15. 【华盛顿 MHMDA / 英国 GDPR 第 9 条】心理健康类数据单独同意、单独的健康数据隐私声明。
16. 18+ 年龄门槛、免责条款、事件响应流程，2027-07 起向加州提交年度报告。

**来源补充**：指南原文 https://developer.apple.com/app-store/review/guidelines/ ；4.3(b) 案例 https://developer.apple.com/forums/thread/751877 、https://www.imore.com/apple-rejects-developers-horoscope-app-says-app-store-has-enough 、https://mjtsai.com/blog/2026/08/07/dark-hours-rejected-from-the-app-store/ ；SB 243 解读 https://www.fenwick.com/insights/publications/chatbot-compliance-wave-californias-new-law-not-only-one-watch ；各州 AI 心理健康立法 https://www.manatt.com/insights/newsletters/ai-use-in-mental-health-what-tech-companies-need-to-know-about-how-states-are-legislating 。

**未核实，需人工确认的**：新加坡主体的美国预扣税；英、加、澳危机热线号码；日本通行真言的具体写法；2025 年新版年龄分级问卷的具体题项；SB 1119（2026-09）的细节。