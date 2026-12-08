## 结论先行（以一个从 TikTok 点进来的 25 岁美国女性用户的视角）

1. **付费墙前，她拿到的只是一张守护尊图和两句"镜子"，而这两句是同一出生年份的人共用的。** 两个真正的卖点（星盘、符纸）她一眼都没见到。最有可能让她觉得"被说中"的二十七宿画像，被放在了付费墙后面。
2. **每晚的确定性文案空间非常小。** 一个用户这辈子总共只会读到 11 段"今日运程"和 11 句符纸提示。第 10 天起逐字重复（只换月宿名），一个 27 天周期里，8 种日子各出现 3 次。按 $6.99/周卖，第二周就露底。
3. **仪式里最值钱的是三个瞬间：拂尘揭示、按住烧符、按印立誓并起烟。** 书的外壳（封面开书动画、翻页卷曲、无标签的三页、最后一页藏设置）、梵文名、心咒、"nineteen mansions on" 这类数字，大多只是门槛，不是神秘感。
4. **可分享性几乎为零。** 全包没有任何分享入口（`grep ShareLink|UIActivity` 无结果）。身份结果没有做成可截图的卡片，部分宿名也不适合拿来当身份标签。
5. **对 A/B 的建议：不要二选一。** 保留 B 的三个仪式瞬间做视觉和传播钩子，其余外壳按 A 的思路大幅简化。内容引擎这块，B 现在的量撑不起周订阅：要么上 LLM，至少回应"烧掉的那句话"和"每晚说的话"；要么 v1 先补一个数量级的人工文案。从这个用户的视角看，A 的"模型回应"是第 7 天、第 30 天还回来的唯一实质理由。

---

## 1. 从安装到看见价值的路径

注：`docs/design/` 下有几张截图已经过时，与代码不符，我以代码为准：
- 封面还画着十二生肖和 Sign in with Apple（`book/book-closed-simulator.jpg`）
- `page-turning-simulator.jpg` 上还有日期行和 HORSE
- Keeper 页还是 "Its keeper / Close the book"
- `compass-directions/built/` 还是生肖盘

实际路径（`Shell/AppShell.swift:38-92`、`Onboarding/OnboardingFlow.swift`）：

| 步 | 屏 / 动作 | 估时 |
|---|---|---|
| 0 | 封面点 "Open the book"，书抬起 0.9 秒、翻开 1.1 秒（`AppShell.swift:86-91`） | 约 3 秒 |
| 1 | 生日滚轮，默认 1998-03-15（`OnboardingFlow.swift:39`），滚年份，点 Continue | 8–15 秒 |
| 2 | "What has hold of you right now?" 三选一（`:89-100`） | 3–5 秒 |
| 3 | 蒙尘卡（dust 0.92），"Wipe the dust away"，手指擦，守护尊显现（`:126-128,147`） | 5–10 秒 |
| 4 | "Turn the card"，点卡翻面（`ShrineCard.swift:128`），读 32–40 词的镜子 | 10–15 秒 |
| 5 | Continue，进硬付费墙 `OfferScreen` | — |

合计 6–7 次交互，约 45–70 秒到付费墙。

**"被说中"的那一刻**只有第 4 步，也就是卡背的守护尊镜子。问题有三个：
- **镜子是同龄人共用的。** `data/guardians.json:4-17` 把 12 生肖映射到 8 尊，核心人群 22–29 岁（1997–2004 年生）的 8 个出生年份只对应 5 位守护尊：Ox/Tiger 同为 Ākāśagarbha，Dragon/Snake 同为 Samantabhadra，Goat/Monkey 同为 Vairocana。2000 年和 2001 年出生的人读到的是完全相同的两句话。在 TikTok 评论区一对照，"专属感"立刻破掉。
- **镜子本身偏抽象。** 例："Mahāsthāmaprāpta draws raw fire back into the spine, turning scattered speed into poised weight."（截图 `sanctuary-back-simulator.jpg`）。相比之下，二十七宿画像更具体、更容易让人认出自己，例如 `Mansions.swift:95`："You see the detail, the gap, the better arrangement, and you quietly fix it. Not everything needs improving tonight." 可这一段只有付了费、进了星盘才看得到（`Readings.swift:82-85`）。
- **第 2 步那个问题的答案没有被用到任何地方。** `store.held` 只被写入 UserDefaults，全包没有读取它（`Core/Guardian.swift:89-97`，`AppStore.swift:82,256-258`）。用户以为自己在做个性化，其实什么都没变。框架里规划的 48 句"守护尊 × 卡点"建议誓言目前只有 16 句（`docs/v1-core-framework.md:100`），而且 Sanctuary 用的是 `guardian.sampleVows`，也不看 held（`SanctuaryScreen.swift:221`）。

**付费墙本身**（`OfferScreen.swift:25-40`）：
- 顶部是一行 mono 小字 "The Tether · Mahāsthāmaprāpta"。这是她第一次看到自己的"星座"名，没有任何解释。
- 卖点是 "I The Compass / II The Ward / III The Sanctuary"，都是她没见过的内部名词，配一句抽象描述。
- 没有任何试看。框架里写的付费理由（星盘、符纸，`v1-core-framework.md:15-16`）在墙前完全不可见。
- 周订没有试用（`:89`），年订才有 3 天。

**建议**：
- 把"Your sign"画像和今晚的一次符纸焚烧放到墙前，可以直接烧掉第 2 步选的那件事。这样那个问题有了用处，也让她先体验一次最强的仪式。
- 付费墙改成"你明晚会得到什么"，用具体内容说话，不用页名。

## 2. 认知负担清单（神秘感 vs 门槛）

| 元素 | 位置 / 文案 | 判断 |
|---|---|---|
| 皮面书封面 + 每次启动的开书动画 | `AppShell.swift:67-71,86-91`，每次冷启动约 2.4 秒 | 第一次是神秘感，之后每晚都是门槛。建议只在首启播放 |
| 二十七宿英文意译名 | `Mansions.swift:35-38` | 一半能用（the Heart, the Star, the Willow, the Wings, the Tether）；一半当身份标签很尴尬（the Basket, the Ladle, the Neck, the Beak, the Three, the Ghost, the Void, the Granary）。没人愿意在 TikTok 上说"I'm a Ladle" |
| 西方星名桥接 | "the head of Aries"、"Antares"（`Mansions.swift:45-52`） | 有价值：让西方人一秒定位，应该保留 |
| "The old East read the moon, not the sun" | `Readings.swift:84` | 好钩子，可以直接拿去做 TikTok 第一句 |
| "nineteen mansions on from yours" | `Readings.swift:23,27`，提醒文案也用它 | 纯门槛：一个无法理解也无法核对的数字。保留"月亮在 the Basket"即可 |
| 11 种日子名 Return/Bloom/Ebb/Ease/Edge/Ripen/Break/Friend/Kin/Echo/Seed | `Mansions.swift:114-127` | 单词本身好懂，有"一个词带过一天"的价值。但 Echo/Seed 的正文提到 "the house of what you have already done"，又在暗示一个她看不见的体系 |
| 星盘外圈的梵文标记 | `Mansions.swift:27-28` | 作为装饰算神秘感，前提是永远不要求读懂。目前做到了 |
| 守护尊梵名 Mahāsthāmaprāpta / Ākāśagarbha / Samantabhadra | 卡正面主标题（`ShrineCard.swift:109` 附近）、Keeper 行 | **门槛**：念不出、搜不到、没法在视频里说出口。建议主名用 epithet（"Gatherer of Quiet Force"），梵名降为副标题 |
| 心咒 "oṃ mahāsthāmaprāptāya svāhā" | 卡背 | 没告诉她拿它做什么，属于装饰。另外有三条心咒未核实（`v1-core-framework.md:116`），有出错风险。可以砍 |
| 卡片翻面 | `ShrineCard.swift:118,128` | 首次揭示时有用，日常可有可无 |
| 书的隐喻、翻页、无标签三页 | AGENTS §3：页面上没有页名、页码和 tab | 门槛：她不知道一共几页，也不知道第三页 Keeper 里藏着**提醒开关** |
| 三屏分工（Compass 看、Ward 清、Sanctuary 守） | 付费墙 I/II/III | 对她来说是三个陌生名词。体验上其实只是一条路：读一句、烧一张、按一下 |
| "What has hold of you" | onboarding 第 2 步 | 问题本身好，但答案没有被用上（见第 1 节） |
| 宗教图像（菩萨、种子字、香炉） | Sanctuary 全屏 | 视觉记忆点很强，但在 TikTok 上有"把佛教神祇包装成 $6.99/周个人守护神"被批评文化挪用的风险，需要提前准备一套说法 |

## 3. 每晚循环的价值：第 2、7、30 天为什么还回来

**文案空间**（`Mansions.swift:158-164`，`Readings.swift:38-78`）：
- 每天的类型由本命宿到当日宿的步数决定。步数为 0/9/18 时是 Return/Echo/Seed，其余步数按 `steps % 9` 映射到 8 种日子。
- 所以一个 27 天周期里，8 种日子**各出现 3 次**，3 种特殊日子各出现 1 次。
- 正文第二句（"怎么待"）只有 11 种，符纸提示也只有 11 句（`:64-77`）。"Your sign" 画像一辈子只有 1 段。
- 月宿大约每天推进一宿，所以从**第 10 天起**她会读到和第 1 天一字不差的建议，只换了月宿名。第二周确实开始重复。到第 30 天，每段文字平均读过 2.7 次。
- 同一宿的朋友之间，每天的文字完全相同，一对照就露出模板。

**各天的回访理由**：
- **第 2 天**：新的日子名和新的符纸问题，有一点新鲜感。誓已经立好，按住朱砂印 0.9 秒（`SanctuaryScreen.swift:57`）就结束了。
- **第 7 天**：8 种日子大致轮完一遍。没有任何东西在累积：按设计不记录、不计连续天数、不留历史（AGENTS §3），每晚说的话 v1 也不回应（`v1-core-framework.md:136`）。尘只在离开 3 天以上才落（`AppStore.swift:65,184`），是回流时的入场动作，不是钩子。
- **第 30 天**：没有新内容、没有进展、没有回应，只剩习惯本身。**晚间提醒还默认关闭**（`v1-core-framework.md:51`），开关藏在第三页 Keeper，大多数人根本不会打开。
- 框架里 Day 7 的成功指标（每周至少 3 晚守誓，`v1-core-framework.md:148`）在这个结构下很难达成。

**含义**：B 路线如果坚持纯确定性内容，至少需要做到"每种日子 × 每个宿"甚至"× 守护尊"的人工文案矩阵，也就是 11 × 27 = 297 段起步，才能撑过一个月。A 路线里，LLM 回应她烧掉的那件事和每晚说的话，正好补上"第 7 天以后为什么回来"这个空洞。需要注意：符纸页写着 "Nothing is saved"（`WardScreen.swift:160`），上 LLM 之后要改成"处理但不存储"的说法。

## 4. 可分享性

**能截屏 / 录屏的**：
- **烧符**：写一句（比如 "my manager's 9pm Slack"），按住 4.2 秒从下往上烧（`WardScreen.swift:131`）。这是最强的 TikTok 素材："把烦心事烧掉"的格式本来就有人在拍，录屏一条就能成立。
- **首次拂尘揭示**：手指擦去尘、菩萨显现。ASMR 感强，和 GTM 计划的格式 2 一致（`business-and-gtm-plan.md:53-54`）。
- **星盘页 "Your sign"**：星图加 "The Tether / the head of Aries / …you quietly fix it" 是一张好截图，但只有付费后才看得到。
- **按印立誓起烟**：画面好，但需要开口说话，私密性高，用户自己发的意愿低，更适合达人摆拍。

**不能分享的**：
- **"It is set down."**：全黑屏一行字（`ward-set-down-simulator.jpg`），没东西可拍。
- **Keeper 页**："The book of The Tether / Nothing escapes you" 本来最接近身份卡，却是设置页样式。
- **没有任何分享入口**，也没有生成卡片、合盘或朋友对比。Co-Star / The Pattern 的增长主要靠"发给朋友看"。
- **GTM 计划和产品规则冲突**：GTM 要靠 "Wait why did the Rabbit card read me so hard"、"born in 1998, 1999, or 2001" 这类按生肖、出生年的点名来拉评论（`business-and-gtm-plan.md:52,58`），而 AGENTS 规定生肖永不出现。站外说兔子，站内看不到兔子，用户会困惑。GTM 第 14 行"Compass reads today's sky against your birth year"也已经过时。

**建议**：
- 做一张可分享的身份卡：宿名 + 西方星名 + 一句 essence + 守护尊图，竖版 9:16。
- 烧完之后给一个"保存这一刻"的选项，只导出灰烬动画，不带文字。
- 换掉不适合做身份标签的宿名。

## 5. 仪式里真正值钱的元素

**保留（价值最高）**：
1. **按住烧符**（Ward）：意义一看就懂，能马上缓解情绪，私密（"Nothing is saved"），又能录屏，是全产品最强的差异点和传播素材。建议做成免费钩子，并让它成为 LLM 回应的入口（"你烧掉了 X，今晚…"）。
2. **首次拂尘揭示守护尊**：一次性的身份仪式，美术质量高，是 onboarding 的高潮。保留，但主名用 epithet，并让镜子结合 held 答案或宿，避免同龄人撞车。
3. **按住朱砂印收尾 + 起烟**：作为每晚"关上这一天"的习惯锚点。0.9 秒、低成本，可以保留。不过现在开口说完没有任何回应，价值偏弱，正好是 v2 LLM 的接口。

**可以砍或降级的**：
- 每次启动的开书动画、翻页卷曲、无标签三页导航：换成可见、带名字的简单切换，或者干脆做成单向流程"读一句 → 烧一张 → 按一下"。
- Keeper 作为一整页：提醒开关应该在第一晚立完誓后直接询问，而不是默认关闭、藏在最后一页。
- 卡背心咒、翻面按钮、"nineteen mansions on" 这个数字。
- 日常的拂尘：只在 3 天未访时出现，价值低，作为彩蛋留着无妨，不值得继续投入。
- onboarding 的三选一问题：要么让它驱动镜子、誓言建议、首张符纸，要么删掉，不要留一个假的个性化。

**关键文件**：
- ios/StillburnKit/Sources/StillburnKit/Onboarding/OnboardingFlow.swift
- ios/StillburnKit/Sources/StillburnKit/Onboarding/OfferScreen.swift
- ios/StillburnKit/Sources/StillburnKit/Core/Readings.swift
- ios/StillburnKit/Sources/StillburnKit/Core/Mansions.swift
- ios/StillburnKit/Sources/StillburnKit/Core/Guardian.swift
- ios/StillburnKit/Sources/StillburnKit/Shell/AppShell.swift
- data/guardians.json
- docs/business-and-gtm-plan.md
- docs/product-and-ui-spec.md：仍写着 28 宿 + 12 支和六种关系，已过时，与 v1-core-framework 冲突