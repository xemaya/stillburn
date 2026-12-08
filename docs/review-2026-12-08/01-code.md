## 结论（先说）

1. **工程底子比"两天雏形"扎实，但它是一个"B 形"的产品。** 纯逻辑层 Core（约 1,250 行，含宿曜推算、守护尊映射、04:00 换日、StoreKit 2 授权、晚间通知排程、安全词检查）写得干净，有 41 个 `@Test`。UI 层（约 4,300 行）几乎全部花在仪式感上：翻书、尘、烟、烧纸、星盘手绘。
2. **离 TestFlight 内测：约 3–4 人天**（签名和 ASC 产品、修 3 个确认的 bug、真机冒烟）。**离能提交审核、能投 TikTok：约 12–18 人天**，另外还要等外部专家核对宿曜和梵文。主要缺的是文案、分析和归因、托管隐私页、分享卡，不是代码。
3. **B 最大的结构性问题在内容，不在代码。** 每人每天的"今日运程"只有 11 种句子，按 9 天一轮重复（`Mansions.swift:158-164`、`Readings.swift:38-60`）。onboarding 那个问题的答案存了却**从来没有被读取**。$6.99/周的价值目前全压在占位文案上。
4. **转 A 时 Core、订阅、通知、安全检查、语音转写都能原样保留。** v1 已经给 LLM 留了入口（`AppStore.lastSpoken`）。要扔或大改的是书本外壳和翻页。从工程上看，"B 的仪式 + 一个薄后端，只对每晚说的话做 LLM 回应"是增量改动，不用推倒重来。

---

## 1. 实际完成度（对照 ios/README.md 核对）

| README 说法 | 核实结果 |
|---|---|
| Core 已建成、有单测 | **属实**。`CoreTests.swift` 有 34 个 `@Test`，`MembershipTests.swift` 有 7 个，共 41 个。README 写的 "29 unit tests" 已过时。本机跑不了（见下）。 |
| 只靠 CLT 就能 build/test | **本机不成立**。整个包里唯一的 SwiftUI 宏是 `Compass/SkyChart.swift:21` 的 `@Entry`。CLT 只带 `libObservationMacros` 和 `libSwiftMacros`（`/Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/`），没有 SwiftUI 宏插件。改成手写 `EnvironmentKey`，或者把 Core 拆成独立 target，大概率就能在 CLT 上跑测试（未构建验证）。 |
| 宿曜推算 | **算法正确**。27 宿顺序、12 个月初一宿表、"三九"分类（`Mansions.swift:139-165`）我都核对过。我把纯逻辑拷到 scratchpad 编译验证：2026-12-08 为箕（basket），12-09 为斗（ladle）。1990–2005 每天的本命宿分布在 204–228 之间，比较均匀。闰月按同号月处理，2023 年闰二月算成奎（stride），和文档 §6.2 说的"待专家确认"一致。 |
| 守护尊映射 | 和日本本命佛传统一致（`guardians.json` 的 `zodiac_branch_mapping`）。文档 §6.1 说要内置 1930–2015 新年表，实际用的是系统中国农历，没有表，这样更好。 |
| Offer 接了 StoreKit 2，硬付费墙 | **属实，判断逻辑正确**（见第 2 节）。 |
| 书主页的 Restore purchases 通过 StoreKit 2 | **实际失效**，见 Bug 1。README 自己也说 Restore 没在模拟器上点过。 |
| RevenueCat 未接 | 属实。但 `docs/v1-core-framework.md` §2 写的是"唯一的外部依赖是订阅(RevenueCat)"，`business-and-gtm-plan.md:35,62` 的定价远程配置和 Spark Ads 按 Trial-Start 事件优化都依赖它。**代码里零分析、零归因**。 |
| 文案是占位 | 属实：`Mansions.swift:55-97`（27 条 essence 和 portrait）、`Readings.swift:38-78`（11 条 stance 和 11 个符纸问题）。建议誓言每位守护尊只有 2 条，共 16 条（目标是 48 条）。 |
| 语音、触感、VoiceOver、拨号未验证 | 属实，需要真机。 |
| 模拟器手测记录 | 本机无 Xcode，无法复核。`.build/out/Intermediates.noindex` 说明曾经用 Xcode 构建过。 |
| prototype/ | 已过时：还是 28 宿加地支六合那一版，文档已作废。只能看结构，不用复用。 |

## 2. 确认过的真实 bug 和风险（文件:行号，触发场景）

**Bug 1：书主页的"Restore purchases"点了没反应**
- `KeeperSheets.swift:109` 用 `@Environment(Membership.self) var membership: Membership?` 取 Membership，`:153-154` 在取不到时 `guard let membership else { return }` 静默返回。
- Membership 只在 `AppShell.swift:62` 通过 `.environment(membership)` 注入。但书页是 `PageCurlBook.swift:29-36,98` 为每一页新建的 `UIHostingController<AnyView>`（由 `AppShell.swift:160-161` 传入）。SwiftUI 的自定义 environment 不会穿过这个 UIKit 边界。
- 快照工具在 `KeeperSheets.swift:249` 手动注入了 Membership，所以快照看起来正常，把问题盖住了。
- 场景：已订阅用户换了机或退了款，到书主页点 Restore，什么都不发生。付费墙上的 Restore（`OfferScreen.swift:66`）是好的，所以审核风险低。但这是"我付了钱却恢复不了"一类的客诉源。
- 修法：在 `PageCurlBook` 的 `page` 闭包里补 `.environment(membership)`。上线前在模拟器上点一次确认。

**Bug 2：所谓"04:00 换日"只对守誓生效，星盘和符纸在午夜就换了**
- `AppStore.swift:134` 的 `today` 用的是民用日期，`:147-149` 的 `reading` 基于 `today`。`:108-111` 的 `ritualDay`（减 4 小时）只用于 `keptTonight` 和符纸状态。
- `AppShell.swift:136-138` 收到 `NSCalendarDayChanged` 就刷新。
- 场景：21:00 通知写"Tonight: Bloom"，用户 00:15 点开，星盘已经变成下一宿（12-08 是箕，12-09 是斗）。还没烧的符纸留着，但纸上的问题（`WardScreen.swift:317`）换了。
- 修法：`today` 改用 `ritualDay(of: now())`，同时让 `Evenings.swift:62-63` 对 0–4 点的提醒也按仪式日取 reading。

**Bug 3：SafetyCheck 漏判常见说法（我已编译实测）**
- 词表在 `AppStore.swift:370-380`，"愿望 + 否定"规则在 `:394-395`。
- 下面这些全部返回 false：`kms`、`kys`、`unalive myself`、`hanging myself`、`overdose`、`slit my wrists`、`jump off a bridge`、`no one would miss me`、`I want to disappear forever`、`I want to end myself`、`I have no desire to live`、`selfharm`、`i dont wanna be alive`（愿望表里有 "want to be alive"，没有 "wanna be alive"）。
- 面向轻度焦虑的 20–35 岁美国用户，`kms`、`unalive` 恰好是 TikTok 上最常见的写法。这是上线前必须补的。

**设计缺陷（不是崩溃，但影响变现）**
- **onboarding 的问题答案没有被读取。** `setHeld`（`AppStore.swift:256`）只在 `OnboardingFlow.swift:95` 被调用，全包没有任何地方读 `store.held`。`Guardian.sampleVows` 是一个平铺的 `[String]`（`Guardian.swift:16`），以后写好的 48 句也没法按卡点分发，要改数据结构。
- **运程每 9 天一模一样。** 8 种日子在 27 天里各出现 3 次，每种只有 1 句 stance。用户第 10 天就会读到第 1 天的原话。
- **晚间通知不看订阅状态**（`Evenings.swift:52` 只检查 `opened`、`onboarded`）。订阅过期后，已排好的最多 30 条通知照常推送，点开是付费墙。可以当作召回，但要是有意为之。

**检查过、没发现问题的部分**
- StoreKit 2 授权：`AppStoreSubscriptions.swift:53-61` 用 `currentEntitlements` 加 verified 加 `revocationDate == nil`，过期、退款、宽限期都处理对了。`Transaction.updates` 在根视图的 `.task` 里监听（`AppShell.swift:64`），会收到未完成的交易。Pending（家长批准）有提示。没找到绕过付费墙的路径：未知状态时只显示空白页（`AppShell.swift:48`）。
- 通知排程：0–4 点的提醒和"今晚已守"的去重是对的。重复 ID 会覆盖，并发调用重排没有坏影响。
- 语音：强制设备端识别。小问题是 `SpeechListener.swift:26` 写死了 en-US，`:139` 在设备不支持设备端识别时静默置为 `.denied`，用户授权后语音入口会无声消失。
- 并发：Swift 5 语言模式，`SBFont.cache`（`Theme.swift:52`）是没加锁的静态可变字典，只在主线程用，风险低。
- UserDefaults：Erase 会清掉所有键，包括旧的登录键，并撤销通知（`AppShell.swift:72-76`）。

## 3. 上架前的硬缺口

1. **签名和 ID**：`PRODUCT_BUNDLE_IDENTIFIER = app.stillburn.ios` 是占位（`project.pbxproj:199,231`），没有 `DEVELOPMENT_TEAM`，版本 0.1.0。还缺 `ITSAppUsesNonExemptEncryption`。
2. **App Store Connect**：两个产品、订阅组、3 天试用都要按 `Stillburn.storekit` 里的 ID 建。两个产品在同一组、同一级（`groupNumber` 都是 1），要确认这是有意的。
3. **隐私和条款**：隐私说明只有应用内的一个 sheet（`KeeperSheets.swift:170-193`），ASC 要求托管的隐私政策 URL，目前没有。条款直接用 Apple 标准 EULA（`OfferScreen.swift:18`），可以，但商店描述里也要放链接。
4. **分析和归因：零。** 文档 §8 的两个成功指标（Day0 试用率、Day7 每周 3 晚守誓）**现在根本测不了**，TikTok 投放也没有归因（没有 RevenueCat、没有 SKAN/AdAttributionKit 配置）。补上后，"纯本地、不收集数据"的隐私说法、`PrivacyInfo.xcprivacy` 和商店隐私标签都要跟着改。
5. **没有分享**：全包没有 `ShareLink` 或分享卡片，也没有 `requestReview`。GTM 依赖 TikTok，但揭示那一刻没法分享出去。
6. **Dynamic Type 不支持**，字号是写死的（`Theme.swift:70-73`），meta 文字只有 9.5pt。
7. **本地化**：只有 en。日期格式 "d MMMM yyyy"（`KeeperScreen.swift:21`）是英式写法，美国用户习惯 "December 8, 2026"。
8. **审核风险**：App Review Guideline 4.3(b) 点名"算命类已饱和，除非体验独特且高质量"（https://developer.apple.com/app-store/review/guidelines/#4.3 ）。B 路线必须靠质感过这一关。
9. **外部核对**：宿曜闰月、星盘上的梵文标记、三条通用构造的心咒和 Vairocana 那条（文档 §6.2–6.3）。

## 4. 可复用性和工作量

**转 A（简化 UI + LLM + 后端）**

- **可以保留**：
  - Core 里的 Almanac、Mansions，作为给 LLM 的确定性输入。
  - Guardian、`guardians.json`、8 张守护尊图。
  - `SubscriptionStore` 协议、Membership、AppStoreSubscriptions。协议本来就是给 RevenueCat 留的。
  - Evenings、EveningReminder、SafetyCheck（作为调 LLM 前的本地预筛）、SpeechListener。
  - `AppStore` 里的 vow 和 lastSpoken。
  - Ward 烧纸可以保留，作为唯一的仪式动作。
- **扔掉或重写**：PageCurlBook、BookCover、StillburnRoot 的开书动画、KeeperScreen 的版权页形态、`check-screens.py` 的规则、`Readings.swift` 的固定文案（降级为离线兜底）。SkyChart 可以缩成一个头图。
- **新增**：
  - LLM 代理（限流按订阅身份：`appAccountToken` 或 originalTransactionId）。
  - 服务端验单（App Store Server API 或 RevenueCat webhook）。
  - 内容审核和危机分类。
  - 匿名身份。
  - 重写隐私政策和标签。Guideline 5.1.2(i) 要求把个人数据发给第三方 AI 之前先明确告知并取得同意。
- **估算**：后端 MVP 8–12 人天，客户端 5–8 人天，隐私和合规 2 人天，**合计约 15–25 人天**。另外还要承担长期的 LLM 成本，以及"不收集数据"这个卖点失效。

**走 B，到 TestFlight 还差多少**

| 事项 | 人天 |
|---|---|
| Team 和 bundle id、ASC 产品和组、沙盒购买 | 1 |
| 修 Bug 1–3，让 held 生效，拿掉 `@Entry` 让测试能在 CLT 上跑 | 1–1.5 |
| 真机 QA：语音、通知、购买、SE 小屏、VoiceOver | 2–3 |
| **到内部 TestFlight 小计** | **约 3–4** |
| 文案：27 宿 × 2、11 种日子 × 每种 3 条以上变体、22 句符纸文案、32 句誓言，含审校 | 4–6 |
| RevenueCat 加最小事件埋点、改隐私标签 | 1.5–2 |
| 托管隐私页、商店元数据、截图 | 1–2 |
| 揭示分享卡（TikTok 回流） | 1–2 |
| **到可提审、可投放合计** | **约 12–18**（另加专家核对的日历等待） |

注意：本机没有 Xcode，签名、真机和提审都要在装了 Xcode 26 的 Mac 上做。

**工程侧建议**：先按 B 把 bug 和硬缺口补完，上 TestFlight。同时把 `lastSpoken` 接一个薄后端，只对"每晚说的话"做 LLM 回应，作为订阅的差异化。这只需要新增，不用推翻 UI，比 A 的全面重写便宜一半以上，也直接补上了"内容 9 天一轮"这个变现短板。

相关路径：
- ios/StillburnKit/Sources/StillburnKit/Core/AppStore.swift
- ios/StillburnKit/Sources/StillburnKit/Keeper/KeeperSheets.swift
- ios/StillburnKit/Sources/StillburnKit/Book/PageCurlBook.swift
- ios/StillburnKit/Sources/StillburnKit/Core/Mansions.swift
- ios/StillburnKit/Sources/StillburnKit/Core/Readings.swift
- ios/StillburnKit/Sources/StillburnKit/Core/Evenings.swift
- ios/Stillburn.xcodeproj/project.pbxproj
- 安全词和宿曜的验证脚本（只是 scratchpad，不属于项目）：/private/tmp/claude-501/s/208859370430/scratchpad/chk/main.swift