# 再看 App Review：4.3(b)、措辞和年龄分级（2026-12-09）

范围：按 07–12 的新方向，重新评估审核指南 4.3(b)（算命类已饱和）；再查措辞（1.2、1.4.1、5.1.1(ix) 等指南条款，伊利诺伊、内华达等州的法），以及年龄分级。英文的上架材料在 [14a-store-listing.md](14a-store-listing.md)。

怎么做的：
- 读了 00、04（旧方向时的分析）和 07–12。
- 在网页原型里从头走了一遍（分支 `claude/store-review-289b27`，从 `move-star` 的 `ddcc88e` 切出；375×812，`?fast`）：暖场 → 请护法 → 问 → 拨天 → 断 → 化 → 画符 → 第一盏灯，然后关掉重开一次。
- 逐句读了 `web/js/copy.js`，看了 `web/js/reading.js`、`rules.js`、`main.js` 和服务器的提示词。
- 外部来源都列在文末，带链接和日期。指南和州法的原文由研究 agent 在 12-09 到 12-10 读过。

只写文档，代码、iOS、其它文档都没动。

## 结论

- **风险高，比旧方向高（第 3 节）。** 原样提审，多半按 4.3(b) 被拒。审核员一次会话里看到的主体是"问事 → 起签 → 一张叫 Your reading 的签文 → 哪一晚松"，正是拒信里说的 fortune telling；我们的差异（当场的破法、七晚的灯、没松就免费收尾）都在后面，一次会话看不到。照第 4 节的前四条改完，按 14a 备好材料，提审前先约咨询，我估计大约一半对一半。这是判断，不是统计。
- **最先改的三件：**
  1. "断"那一屏改成"给它一个名字"：挡名和破法放上面，签收成一枚小印；"It gives on the seventh night" 改成灯的日程，不说"它会松"（4.1、4.2）。
  2. 一次会话里走得到内购、About 和求助：右上角的菜单补上 Lamps、About、Talk to someone tonight，再加一个免费的 "Set this lamp down"（4.3）。
  3. 第一条路径上去掉黄道星座名（"the hem of Virgo"）、择日和合婚（4.4）。
- **措辞：** 界面里没有 therapy、anxiety、horoscope 这类词。要去掉的是效力的说法（"It can't hold you the way it did."）和碰到身体、创伤的那几张牌（4.5、4.9）；要补的是 AI 那两句旁边的 Report，和每晚一句"对面不是人"（6.1、6.3）。
- **州法：** 只要哪儿都不说治疗、不说改善心理健康、守护尊不当咨询师，伊利诺伊、内华达、佛蒙特这一类就管不到。要律师判的是"陪伴型聊天机器人"那一类，2027 年起又有十来个州的法生效。代价最大的是纽约第 48 条（2027-01-01 起）：定义最宽；被它管的话，七晚记着她的事、守护尊第一人称的话，都要先用比自报更强的方法确认她成年才能给（6.2、7.3）。
- **年龄：** 问卷照实填，算出来大约 9+，再手动调到 18+。18+ 代替不了 Apple 的年龄 API（第 7 节）。
- **不建议：** 先藏起签和星、过审后从服务器打开（2.5.19 禁止）；换个皮反复提交；放进 Health & Fitness（第 3 节）。
- **只有你能做的**（第 8 节）：约咨询；拍板四件事；找律师；请人核对梵文和守护尊；用公司账号建 app 记录；定 AI 提供方；发布官网页面；在真机上录视频。

---

## 1. 4.3(b) 现在怎么判

来源都在文末，按 [S1]、[S2] 编号。论坛帖只显示年月；会变的页面（指南、帮助页、商店页）是 2026-12-09 看的。

### 1.1 指南原文

指南页现在标的是 2026-10-16 更新 [S1]。4.3(b) 在 2026-06-08 重写过 [S2][S3]。现在的意思（意译，原文见 [S1]）：

- 不要提交跟已有的大量 app 分不出来的 app。
- 交友、手电筒、音效、壁纸、简单计时器、**fortune telling** 被列为"已经很成熟"的品类。新的除非 "meaningfully different or improved experience"，否则不收。
- 这些品类里不更新、不改进、没人用的老 app，Apple 也可能下架。这一句是 6 月新加的 [S3]。
- 喝酒游戏、Kama Sutra、放屁打嗝这一组算"低质"，反复提交可能被移出开发者计划。

指南里没有 astrology、horoscope、tarot 这些词。审核员把它们都归到 fortune telling。标准拒信的意思是：这个 app 主要提供占星、星座运势、手相、算命或星座报告，这类已经够多了；建议换个新概念，或者做成主屏幕上的网页 app [S6][S7][S8]。

跟我们有关的其它新规：

| 日期 | 改了什么 | 来源 |
| :--- | :--- | :--- |
| 2025-11-13 | 5.1.2(i)：把个人数据给第三方 AI 之前要明说，要明确同意 | [S4] |
| 2026-02-06 | 1.2：主要用来随机或匿名聊天的 app 可能被下架 | [S5] |
| 2026-06-08 | 4.3 重写（见上） | [S2][S3] |
| 2026-10-16 | 新的 2.5.19：不许有隐藏、休眠、没写进文档的功能，Apple 叫它 bait-and-switch；1.2 补了安全措施的说法 | [S9] |
| 2026-11-02 | 年龄分级加一题：带性或恋爱内容的虚拟伴侣至少 18+。11-16 起出现，2027-01-12 前所有 app 都要答（第 7 节） | [S10] |

### 1.2 2026 年的拒审

| 时间 | app | 结果 | 来源 |
| :--- | :--- | :--- | :--- |
| 01 → 04 | Asterly：占星，带每日一张塔罗 | 被拒；向 App Review Board 申诉，维持。开发者后来承认 Apple 判得没错，取消了 iOS 版 | [S11][S12] |
| 01 | 一个 AI 陪伴 app，主打"反思，不预测" | 4.3(b) 加 2.1 被拒；申辩只收到模板回复 | [S13] |
| 03 | 以每日"能量分"为核心的 app | 4.3(b) 被拒，当天申诉，到 8 月还没结果 | [S14] |
| 03 → 04 | 给认证顾问用的后台 | 被当成占星。改名、删关键词、改元数据都没用 | [S15] |
| 07 | Kolly：关系 app，AI 陪伴加一个占星功能 | 约了 Meet with Apple，审核员的意思是"有占星功能可以，是占星 app 不行"，建议改成关系 app。照做以后，还是同一封 4.3(b) 模板拒信 | [S16] |
| 07 | 用占星打底的个人洞察 app：行星只在后台，前台是 AI 问答和配对 | 4.3(b) 被拒，Apple 建议向 Board 申诉 | [S17] |
| 08 | 每日数字和名字解读（像数字命理） | 改版四个月，4.3(b) 被拒两次 | [S18] |
| 09 | Tarotdoxa：AI 塔罗 | 先因试用条款（3.1.2）被拒，再因 4.3(b)。开发者发现差异的说法根本没送到审核员面前，重写了备注、副标题、关键词、描述，加了演示账号和 29 秒的视频再提；后来自己撤回去改设计 | [S19] |
| 09 | MyDay Astro：每日吠陀占星 | 4.3(b) 被拒三次。拒信说它也许有不同之处，但这类已经够多 | [S8] |
| 年内（11-01 发文） | Card Ritual：每日一张塔罗加日记 | 4.3(b) 被拒，Apple 建议做网页。最后只上了网页 | [S20] |
| 10 | AstroCure：删掉运势和游戏，只留真人占星咨询 | 审核员电话里说没有新东西，建议撤回 | [S21] |
| 11 | 想把占星藏进游戏规则的 app | 被拒多次，收到 Extended Review 通知：反复提交不合规 app 的账号可能被移出计划 | [S22] |

另外两件：
- **过审之后的更新也会再判。** Mithaq（婚恋，交友类也在 4.3(b) 里）6 月上架，8 月起每次更新都按 4.3(b) 被拒，连只修 bug 的版本也是，Board 维持；12 月才又更新成功，怎么解决的没说 [S23]。
- 2025 年全年：Apple 审了 910 万次提交，拒了 209 万次，按 4.3 Spam 下架了 418 个 app [S24]。

### 1.3 同时，同类的新 app 一直在上

用 Apple 自己的搜索接口（iTunes Search API，美区）按首发日期数 [S25]。每个词最多返回 200 条，按相关度排，所以只是样本：

| 搜索词 | 2026-06-09（重写后）到 12-09 首发的 |
| :--- | :--- |
| tarot | 41 |
| astrology | 48 |
| horoscope | 18 |
| I Ching | 63 |
| numerology | 15 |
| oracle | 20 |
| manifestation | 59 |
| psychic | 9 |

最像我们的几个：
- **I Ching - AI Oracle**（2026-08-21，Lifestyle）：写下心事，掷钱起卦，AI 把卦和她的问题连起来。几乎就是我们的"问 → 起签 → 断"，过了 [S26]。
- **Wayfinding: Readings & Rituals**（2026-11-20，Utilities）：每日一签加四柱，自称娱乐和自省 [S27]。
- **Rora: Tarot that remembers**（2026-05-14，Health & Fitness，12+）：带着心事来，自称镜子，不预测 [S28]。
- **烧掉、放下类**：Letter to Burn（2026-07-22）、Evenfade（2026-11-09）、Burn & Release（2026-11-28，Health & Fitness，纸一边烧一边震）、Dear Sky（2026-12-01）[S29]。

这说明三件事：
1. 审核不一致。同一类东西，有人过、有人被拒三次。
2. "把字烧掉"已经不稀奇，"AI 解卦"也不稀奇。我们能讲的差异只能是整套：一件事、一个名字、一个当场做的破法、七晚的灯、没松就免费收尾。
3. 这份数据看不到被拒的 app，也看不到过了的那些是不是先被拒过、约没约过咨询。

### 1.4 过了的人做对了什么，没过的人试过什么

过了的那些（只能从商店页上看出来，不知道审核里发生过什么）[S25]：
- 写明"不预测"，说自己是一面镜子；
- 做成学习或参考工具，引原典；
- 日记；
- 自称娱乐和自省；
- 类别放 Health & Fitness、Reference 或 Utilities；
- AI 写解读的，多数定 17+。

没过的人试过（第 1.2 节）：照审核员的建议改定位（Kolly）、包装成日记（Card Ritual）、主打反思不预测（1 月那个 AI 陪伴）、删关键词改名（顾问后台）。都没用。我的理解：审核员判的是装好以后实际看到的主体，描述怎么写排在后面。

两条能直接用的教训：
- **差异要送到审核员面前。** Tarotdoxa 第一次被拒时，差异的说法根本没进备注和截图 [S19]。所以 14a 的备注、截图和视频不是可有可无的。
- **5.1.2(i) 点名就能过。** 2026-02 有 app 因为把数据给第三方 AI 被拒；在隐私政策和商店描述里写明 AI 处理方、加了同意页以后过了 [S30]。

Apple 自己没有更多解释什么算 "meaningfully different"。审核团队 2026-04 在论坛上的说法是：没过 4.3 的，通常是二进制、元数据和整体概念都跟已有的 app 相似，只差一点；建议约 App Review 咨询 [S31]。

### 1.5 咨询和申诉

- **App Review 咨询还在。** 30 分钟，Webex 视频，经 Meet with Apple 预约，每周二、四，当地工作时间，看名额。要带这个 app 的 Apple ID（所以要先在 App Store Connect 建好 app 记录）和具体问题。只提供信息：不预审、不加速、不保证 [S32]。12-09 看到的场次有 12-15/16 和 12-17/18，线上，英语 [S33]。
- **被拒以后** [S34]：先在 App Store Connect 里回复；可以要电话；每个被拒的 app 只能向 Board 申诉一次；已经改了再提的，就不要再申诉。
- **实际情况**：Kolly 照咨询的建议改了还是被拒 [S16]；有人在 Board 输了，要不到电话 [S35]；4.3(b) 的申诉几周没消息 [S14][S36]。

---

## 2. 审核员走第一条路径会看到什么

审核员通常在一台设备上花几分钟：装好、打开、照着提示点、随手打一句话、找内购、找隐私和登录、可能试一下危机词。下面是我照这个样子走的一遍，屏上的字照抄。

"归类"一栏：**算命**是审核员会读成 fortune telling 的地方；**差异**是算得上 meaningfully different 的地方；**中性**是两边都不沾。

| # | 屏 | 屏上的字 | 审核员会怎么读 | 归类 |
| :--- | :--- | :--- | :--- | :--- |
| 1 | 来时 | "Wednesday · 11:41 PM · New moon" / "The day is over. It isn't over with you." | 夜里的情绪类开场。月相是唯一的天象 | 中性 |
| 2 | 看气 | "Rest your thumb on the light. Breathe in until you're full, then let go." → "You let go fast. You're not used to taking time for yourself." | 按住光是手势，好；回话是冷读，有一点灵媒味 | 中性 |
| 3 | 取物 | "Take one." 灯、钥匙、红线、折纸 → "You've been carrying words you never said. They're getting heavy." | 像心理小测试 | 中性 |
| 4 | 报生辰 | "Every guardian knows its own by the night they were born. Tell it yours." 年份能选到 2013 | **生日换一个身份**，占星 app 最典型的入口；而且 13 岁就能进 | 算命；年龄 |
| 5 | 拂尘、点睛 | "It has waited a long time." / "An image is only wood until its eyes are opened." 像是亭阁里的菩萨 | 亲手擦、亲手点，这是手势仪式；内容是宗教像开光 | 差异；宗教 |
| 6 | 现名 | "The Sky Vault" / "ॐ आकाशगर्भ" / "It was me, watching. … I'm as wide as the sky, and I keep everything. Nothing you've given is lost." | 一位神用第一人称说话：灵性陪伴。"I keep everything" 跟后面"不存你的话"打架 | 中性偏灵性 |
| 7 | 按印 | "Press here, and I'll stand at your door from tonight." | 护身的承诺 | 中性偏灵性 |
| 8 | 四扇门 | "Bring me what weighs on you." Work / Love / Family / Myself | 事业、感情、家庭、自己：正是算命摊和塔罗 app 的问事分类 | 算命（轻） |
| 9 | 影子牌 | "There's a shadow on it. Which one?" → "A hand above you, heavier than it should be." | "有人在你上头压着"：外归因 | 算命（轻） |
| 10 | 说 | "Tell me. However it comes out." / "No names needed. What you write here isn't kept." | 一个输入框。**之前没有任何 AI 告知和同意**，话就发给了模型 | 5.1.2(i) 缺口 |
| 11 | 复述 | "Is this the matter?" + 模型写的一句（这次是 "You want to speak up at Friday's review because your boss keeps taking credit in meetings, and staying quiet weighs on you."） | 被听见的一刻，像反思日记。但"AI 把你的话说回来"本身在 2026 年不稀奇 | 中性偏差异 |
| 12 | 规划 | "Here's what we'll do" / "We'll cast your lot. It names what holds you." / "For Friday, I'll draw you a mark to carry in." / "Then you'll break its hold, and I'll keep the lamp." | 明说要起签、画符 | 算命 |
| 13 | 拨天 | 二十七宿的星环，环下 "Your star / the hem of Virgo"；拨完 "Tonight the sky stands at The Ladle. For you, a Break night."，六爻亮起，"Lot 19 · The Approach / Cast from the night, your star, and your words" | **星座名、卦、签同屏。** 审核员看到 Virgo 就会归到 astrology | 算命（最强之一） |
| 14 | 断 | 依次是 "Your reading · Dec 9"、"Lot 19 · The Approach"、"A Helping Wind"、"Help is near. Something is moving on your side."、两行签诗、"The Hidden Hand on your work"、三句断语、"When it gives"、"It gives on the seventh night, an Ease night. Keep the lamp to the end, then return the vow."、守护尊一句、"Burn it" | **一张签文报告。** 标题就叫 reading；上半屏是签号、签等、签诗；下面是挡名、断语和"哪一晚松"。对外界的预告（Help is near）和对时间的断定（the seventh night）是全程最像算命的两笔 | 算命（最强） |
| 15 | 化 | "Give it to the light. Hold until it's gone." 按住，复述那句从下往上烧成余烬 → "Gone to light. It can't hold you the way it did." | **全程最不像算命 app 的一刻**：她亲手做一件事。但完了那句是在说仪式有效 | 差异；效力宣称 |
| 16 | 画符 | "For Friday, a mark to carry in." 从上往下描亮 → "It's yours. Carry it in with you, and you won't walk in alone." / "Keep the mark" | 护身符生成器 | 中性偏灵性 |
| 17 | 灯 | "Night 1 of 7" / "I'll keep it lit while you sleep. Come back tomorrow night, and we'll tend it." / "Rest" | 七晚的回路，这是差异，但审核员只看得到第一晚 | 差异 |
| 18 | 关掉重开 | 只有灯、"The lamp is lit. Come back tomorrow night." 和复述的那句 | **死路。** 没有菜单、关于、隐私、求助、商店；找不到内购，也找不到 AI 说明 | 2.1 / 3.1 / 4.2 |

一次会话里看不到的：第 2 到第 7 晚（一问三答、守护尊的护语、把一件事交给灯）、第七晚 "Has it given?"、答 "Not yet" 时免费系上、还愿、商店。**差异点几乎都在后面，算命的部分都在前面。**

做得好、能写进备注的：
- 不答的四类（疾病、官司、生育、投钱）有本地词表和模型字段两层，推开时不起签、不点灯、不卖东西（`web/js/bounds.js`，`copy.js:170-178`）。
- 第七晚没松就免费收尾，"Nothing more is owed."（`copy.js:552`），不卖续灯。
- 危机词在手机上先查，模型输出再带 `is_crisis`（`web/js/safety.js`）。
- 界面里没有 therapy、heal、anxiety、diagnosis、horoscope、zodiac、fortune、tarot、psychic、predict、luck 这些词（扫过 `web/js` 和 `web/index.html`）。
- 模型只写两句，其余全是规则和预写（10 §3、12 §8）。

---

## 3. 风险判断

**高，比旧方向高。** 07 §8 自己也写了："这个方向更像算命，4.3(b) 的风险比之前更高。"

不利的，按分量排：
1. **主体就是算命。** 第一次的高潮是"问事 → 起签 → 一张叫 Your reading 的签文 → 哪一晚松"，正好是标准拒信里那句"主要提供……fortune telling"。审核员在 Kolly 那次说得很清楚：有这个功能可以，是这类 app 不行 [S16]。我们的"断"不是角落里的一个功能。
2. **2026 年的风向。** 6 月重写以后，带塔罗、占星、数字命理、AI 解读的 app 接连被拒；改定位、改元数据、包装成日记都有人试过，没看到一个确认翻盘的（1.2、1.4）。
3. **最显眼的两样已经不稀奇。** 烧字的 app 下半年至少上了四个，AI 解卦的也有好几个（1.3）。
4. **差异在后面。** 七晚的灯、免费收尾、还愿，审核员一次会话看不到；关掉重开只有一盏灯和一句话（第 2 节）。
5. **新加的东西都是占星 app 的招牌**：生日换一颗星（还带 Virgo）、择日、合婚。
6. **按一件事收一盏灯**，看上去像按次收费的问卦。这是观感，不是规则。

有利的：
1. 不是一刀切。下半年同类新 app 还在上，最像我们的 I Ching - AI Oracle 8 月过了（1.3）。
2. 我们有一整套别人没有的结构：一件事、当场的破法、七晚的灯、没松就免费收尾、四类不答、危机处理。只要审核员在前几分钟看得到，就有话可讲。
3. 没有订阅，没有每日运势，没有逼人续费的地方。
4. 界面里的措辞是干净的（第 6 节）。

我的判断（不是统计）：
- **原样提审：多半被拒。**
- **照第 4 节的前四条改完，按 14a 准备材料，提审前先约咨询**：还是可能被拒，大约一半对一半；但被拒的时候，我们手上有具体的差异可以申辩。

不建议的三条路：
- **先提一个没有签和星的版本，过了再从服务器打开。** 这就是 2.5.19 禁止的 bait-and-switch [S9]。2026-11 有报道说，19 个 AI app 过审以后从服务器提供深度伪造工具，被下架（TUAW 转述 Wired，二手 [S37]）。真要分几步上，每一步都作为新版本提审，写进备注。而且 Mithaq 说明，过审以后的更新也会再按 4.3(b) 判 [S23]。
- **换个皮反复提交。** 855260 已经收到 Extended Review 的警告 [S22]。
- **放进 Health & Fitness。** 烧字类在那里过了，但我们有签和时间，放进健康类会同时招来 1.4.1 和州法的眼光（第 6 节）。

被拒以后的顺序：
1. 在 App Store Connect 里回复，附演示视频，一条条说差异，问"是哪一屏、哪一点让你认为分不出来"，要一次电话。
2. 提审前没约咨询的，现在约。
3. 按回复改了再提。改了再提就不要再申诉 [S34]。
4. 还被拒，再向 Board 申诉（每个 app 一次）。
5. 后路：Apple 的拒信自己就建议做网页 [S6]。`web/` 和 `server/` 已经是能用的网页版，iOS 卡住的时候，网页可以先接着量第二晚的回访。州法对网页一样适用。

---

## 4. 要改的地方（按影响从大到小）

每条写清哪一屏、哪句、往哪改、跟已定的事冲不冲突。冲突的标"要你定"。

### 4.1 "断"那一屏：从签文报告改成"给它一个名字"

- **屏**：断（`web/js/reading.js:152-183` 决定顺序）。
- **现在**：标题 "Your reading"（`copy.js:495`），上半屏是六爻、签号签名、签等（"A Helping Wind"，`rules.js:188`）、等级句（`copy.js:338-342`）、签诗；挡名在中间；破法按钮在最底下。
- **改成**：
  - 挡名做标题放最上面（"The Hidden Hand on your work"），下面是断语。
  - 签收成一枚小印（六爻 + 签号），点开才看到签名、签等和签诗。
  - 等级句不放首屏。"Help is near. Something is moving on your side." 这种对外界的预告删掉（见第 5 节）。
  - "When it gives" 按 4.2 改。
  - 破法按钮挪到首屏看得见的地方。
- **为什么**：Apple 的拒信判的是这个 app "primarily features" 什么（第 1 节）。这一屏是审核员看到的唯一一份"结果"，主体是签文，就会归为 fortune telling；主体是"这件事的名字 + 你马上要做的事"，签就成了其中的一个零件。
- **冲突**：不改"签和星来断"（10 §7、12），只改先后和大小。

### 4.2 时间断定：改成灯的日程，不说"它会松"（要你定）

- **屏**：断的 "When it gives" 一段（`copy.js:393-398, 498`）；以后每晚的 "Tonight it gives. You'll feel it before you see it."（`copy.js:621`）。
- **现在**："It gives on the seventh night, an Ease night." 这是全程唯一一句对未来的断定，也是审核员最容易拿来当证据的一句：它就是在算一件事什么时候好。
- **三个选项**：
  - A 照旧。风险最高。
  - B（我建议）：数字和日类都保留，主语从"它"换成"灯和你"："Keep the lamp seven nights. The seventh, an Ease night, is the night to set it down." 哪一晚放下是仪式的安排，不是对外界的预告。
  - C：提审版不说哪一晚，只说七晚。
- **冲突**：07 §9.1 定了"给肯定的答复，包括时间"。B 还是一个肯定的数，只是不再断言外界会变。

### 4.3 一次会话里走得到内购、关于和求助：右上角的菜单补全，外加免费的"放下"

- **屏**：所有屏，尤其是关掉重开以后的灯（我走查的 `ddcc88e` 上是死路，见第 2 节第 18 行）。
- **A 组已经在做的**（见共享笔记 `A-launch-plumbing.md`，分支 `claude/launch-plumbing-028ec6`）：右上角一个 "Privacy & help"，里面能开关 AI 同意、"Delete everything"（两步确认，删本机和服务器上的匿名账号）、链到隐私页和条款。
- **还要放进同一个菜单的**：
  - Lamps：还有几盏、买一盏或三盏、第一盏免费的说明；
  - About：这是什么、哪两句是 AI 写的（点名提供方）、出处；
  - Talk to someone tonight：988 电话和短信、741741。
  - 菜单名可以改成更中性的一个字或一个图标，因为里面不只是隐私和求助。
- **再加一个 "Set this lamp down"**：免费提前收灯，跟第七晚的 "Not yet" 一样系上，不出商店。
- **为什么**：
  - 2.1 要求内购对审核员可见，或者在备注里说清为什么看不到（第 6 节）。A 组定的收费点是第二件事认完复述之后，可同一时间只能点一盏灯，第一盏要七晚才收。所以没有 Lamps 页、也不能提前放下的话，审核员在一次会话里永远走不到付费。
  - 4.2（最低功能）：重开以后只有一盏灯和一句话，像没做完的 app。
  - AGENTS.md 第 4 节：求助入口要随时能找到。我走查的版本里只有命中危机词才出现（`web/js/lamp.js:350`）。
- **冲突**：12 定了"同一时间只点一盏"。提前放下不违反这条；在 Lamps 页先买好、留着下次用也不违反。

### 4.4 第一条路径上去掉三类"占星报告"标志：星座名、择日、合婚（要你定）

- **星座名**：`web/js/rules.js:16-24` 的 `MANSION_STARS`，27 条里有 14 条带黄道星座名（Gemini、Cancer、Virgo、Libra、Scorpius×3、Sagittarius×2、Aquarius×3、Aries×2）。拨天那屏写 "Your star / the hem of Virgo"，审核员读到的就是"你是处女座"。
  - 建议：只写星名或星群名（Spica、Antares、the Pleiades、Orion's Belt）；没有合适星名的，写在天上的方位，比如 "low in the south on spring evenings"。黄道十二星座的名字一个都不出现。
- **择日**：`copy.js:413-447` 的 `KEPT_FOR` 和 `NIGHTS`，`copy.js:602-626` 的 `TONIGHT`。比如 "Go on Monday the 14th, an Ease night."、"Not on Friday the 11th: a still night."、"On an Echo night, the old book says, whatever you do goes well."、"Start nothing."。这就是吉日、忌日。04 第 1 节点名的旧文案 "Begin nothing and sign nothing" 是同一类。
  - 建议：只说"哪一晚做"，不说"哪几晚别做"和"诸事皆吉"；"No night this week is for it. Let the lamp burn down first."（`:446`）是在叫她把辞职、开口往后拖，删掉。更稳的做法是提审版先不开 the nights。
- **合婚**：`copy.js:453-478` 的 `BETWEEN`（"the old book counts it good"、"it runs uphill"）。两个人的生日算两人关系，是占星 app 的招牌功能（compatibility）。
  - 建议：提审版先不开 between；要开，就去掉 good 和 uphill 这种吉凶说法。
- **冲突**：12 §11 定了做 the nights 和 between，也都做完了。这里说的是提审版里开不开、怎么说。

### 4.5 去掉效力宣称

- **屏**：化完的那一句、画符、守护尊、规划。
- **句子**：`copy.js:508`、`:511`、`:514`、`:520`、`:523`、`:487`、`:14`、`:655`、`:191`、`:546`，逐条见第 5 节 B 组。
- **为什么**："It can't hold you the way it did."、"Nothing gets in that you don't let in." 是在说仪式起了作用。审核员会读成符咒 app；在美国，这也是一条没有依据的效力宣称（FTC 法第 5 条）。
- **改成**：只说这一刻发生了什么、她做了什么。"Gone to light. You set it down." / "Sealed. It's behind the door now."

### 4.6 换掉屏上的占卜词

- **句子**："Your reading"（`copy.js:495`）、"We'll cast your lot. It names what holds you."（`:187`）、"Cast from the night, your star, and your words"（`:262`）、"Your lot"（`:263`）、"Your star"（`:257`）。
- **不是要藏**：签和星都还在，描述里也照直写（14a 第 1 节）。只是不要让每个标签都是占卜的说法。
- **改成**："Your reading" → "What holds you"；"We'll cast your lot" → "We'll ask the lot"（12 §6 原本就是这么写的）；"Cast from…" → "From the night, your star, and your words"。

### 4.7 AI 告知、同意、举报

- **我走查的版本**：网页原型里没有任何 AI 告知（`web/js` 里搜不到 "AI"）。
- **A 组已经在做的同意页**（共享笔记）：在第 10 屏"说"之前；点名提供方；写明它是模型、不是人，服务器只转交不存；两个分开的勾（发给提供方，以及她写的可能涉及健康和情绪）；不同意就是 "Keep my words here"，复述和断用预写的；以后在右上角随时能改。这已经覆盖 5.1.2(i)。
- **还缺的**：
  - 复述那句、断语里模型写的那句，旁边各一个很小的 "Report"（1.2，见第 6 节）；
  - About 里写明"听"和"复述"是模型做的，守护尊的话全是预写的。

### 4.8 18 岁门槛

- `web/js/opening.js:190` 现在是 `new Date().getFullYear() - 13`。改到 18；按生日算不满 18 的，说明这个 app 只给成年人，不往下走。A 组在做。
- 理由见第 7 节。

### 4.9 健康和创伤边上的几张牌

- "A tired body"（`rules.js:262`）、句首 "My body"（`copy.js:229`）、挡名 "a Lamp Low on Oil"、`RESTATE_FALLBACK.lowOil` "Your body has been running on almost nothing, and you keep saying later."（`copy.js:248`）：把身体的状况交给星和签来断，离 1.4.1 最近。A 组也提到，服务器存的影子枚举里有 "A tired body"、"A fear"，严格说算健康方面的推断，隐私页要写进去。
  - 建议：牌名改成 "Running on empty"，句首不从 "My body" 起。
- "a Startled Soul"（`rules.js:284`）、"Something startled you, and part of you has not come back."（`copy.js:208`、`:361`）、"Part of you ran when it happened. Hold still, and call it back."（`:522`）、"Back. All of you is here now."（`:523`）：读起来像在处理创伤和解离。伊利诺伊、内华达的法管的就是这一块（第 6 节）。
  - 建议：这张牌只写"一个怕"本身，不写"魂没回来"；召回之后那句不说"全都回来了"。

### 4.10 小处

- 守护尊 "I keep everything. Nothing you've given is lost."（`copy.js:49`）跟 "What you write here isn't kept."（`:155`）打架。审核员看隐私时会对着看。换一句。
- 宗教内容（1.1.5）：`copy.js:12-56` 的梵文名（ॐ + 名号）和种子字，"An image is only wood until its eyes are opened."（`:140`）是开光的说法。上架前请人核对（第 8 节）。
- 服务器提示词写着 "a ritual app built on old Chinese fortune-telling" 和 "the way an old fortune-teller states what he sees"（`server/src/oracle.js:19`、`:23`、`:153`）。审核员看不到，不影响审核；但仓库是公开的，商店里和仓库里说法最好一致。B 组改提示词时顺手换成 "a ritual app"。

---

## 5. `web/js/copy.js` 里有问题的句子（逐条列出，没改）

行号是 `ddcc88e` 时的。"严重"分三档：**高**是审核员会直接拿来当 fortune telling 证据的；**中**是加重观感或有合规风险的；**低**是顺手改的。

### A. 对未来的断定和预告

| 行 | 键 | 原句 | 问题 | 严重 |
| :--- | :--- | :--- | :--- | :--- |
| 338 | `GRADE_CLAUSES.helping` | Help is near. Something is moving on your side. | 预告外界会来帮她 | 高 |
| 342 | `GRADE_CLAUSES.tight` | It presses hardest now. This is as tight as it gets. | 预告"之后会松" | 中 |
| 339 | `GRADE_CLAUSES.even` | Neither side has the upper hand yet. | 把事说成她和某人在较量 | 低 |
| 397、498 | `loosenLine`、`READING.gives` | It gives on the {n} night, a {kind} night. / When it gives | 对时间的断定，见 4.2 | 高 |
| 621 | `TONIGHT.gives` | Tonight it gives. You'll feel it before you see it. | 同上，而且说她会有感觉 | 高 |
| 370 | `WHY_NOW.seed` | Something new is forming under this, though you can't see it yet. | 预告 | 中 |
| 377、609 | `WHY_NOW.friend`、`TONIGHT_TAIL.friend` | Help is nearer than it looks. | 预告外界的帮助 | 中 |
| 289 | `LOTS[19]` | Help is closer than the shore. | 签诗预告外界的帮助 | 中 |
| 334 | `LOTS[64]` | Care at the last step, and you will make it. | 签诗许诺结果 | 高 |
| 312 | `LOTS[42]` | What you give tonight comes back to you. | 许诺回报 | 中 |
| 291 | `LOTS[21]` | What sits in the way gets bitten through. | 许诺障碍会除掉 | 中 |
| 283 | `LOTS[13]` | Others see it, and come. | 预告别人会怎样 | 中 |
| 281、294、317 | `LOTS[11]`、`[24]`、`[47]` | What was stuck begins to move. / The light turns back toward you. / What is dry will fill. | 预告转好 | 低 |

64 支签诗都照一条规矩过一遍：只写意象和她这一头，不预告外面会怎样。上面是我挑出来的，不是全部。

### B. 说仪式、符、守护尊有效

| 行 | 键 | 原句 | 问题 | 严重 |
| :--- | :--- | :--- | :--- | :--- |
| 508 | `REMEDIES.burn.after` | Gone to light. It can't hold you the way it did. | 效力宣称 | 高 |
| 511 | `REMEDIES.seal.after` | Sealed. Nothing gets in that you don't let in. | 效力宣称（挡住一切） | 高 |
| 514 | `REMEDIES.untie.after` | Loose at the heart. The rest will slip on its own. | 效力宣称加预告 | 中 |
| 520 | `REMEDIES.sendoff.after` | Seen off. The old goes, and the new can come. | 效力宣称 | 中 |
| 523 | `REMEDIES.callback.after` | Back. All of you is here now. | 效力宣称，也像创伤处理（4.9） | 中 |
| 487 | `MARK.done` | It's yours. Carry it in with you, and you won't walk in alone. | 护身符的效力 | 中 |
| 14 | `GUARDIANS.acala.stand` | From tonight I stand at this door. Nothing passes that you have not let in. | 保证挡住一切 | 中 |
| 191 | `PLAN.lamp` | Then you'll break its hold, and I'll keep the lamp. | "破掉它"是效力的说法 | 低 |
| 546 | `NIGHTLY.again` | Then we break its hold once more, smaller this time. | 同上 | 低 |
| 655 | `VOW.taken` | It's returned. I'll keep it from here. | 低。还愿的收尾，可以留 | 低 |

### C. 择日

| 行 | 键 | 原句 | 问题 | 严重 |
| :--- | :--- | :--- | :--- | :--- |
| 420、611 | `KEPT_FOR.echo`、`TONIGHT_TAIL.echo` | On an Echo night, the old book says, whatever you do goes well. | "诸事皆吉"，标准的吉日说法 | 高 |
| 384、616 | `SPECIAL.still`、`TONIGHT.still` | The old book says to start nothing tonight but the lamp. / Start nothing. Keeping the lamp is enough. | 忌日，和旧的 "Begin nothing" 同类 | 高 |
| 441、445 | `NIGHTS.on`、`NIGHTS.keepOff` | Go on Monday the 14th, an Ease night. / Not on Friday the 11th: a still night. | 按星挑哪天辞职、开口 | 高 |
| 446 | `NIGHTS.none` | No night this week is for it. Let the lamp burn down first. | 叫她把一件真事往后拖 | 高 |
| 414–419 | `KEPT_FOR.*` | The old book keeps Break nights for facing down what works against you. 等 | 宜忌 | 中 |
| 604 | `TONIGHT_TAIL.ebb` | What presses on you weighs the most tonight. Keep close to home. | 按日类给行为建议 | 中 |
| 622–626 | `TONIGHT.act`、`actEve`、`markEve` | Tonight is the night to say it. / Tomorrow you walk in. Carry the mark with you. | 择日提醒 | 中 |
| 382、618 | `SPECIAL.diamond`、`TONIGHT.also.diamond` | …which the old book keeps for subduing what works against you. | "降伏"对头，像对人施法 | 中 |

### D. 合婚

| 行 | 键 | 原句 | 问题 | 严重 |
| :--- | :--- | :--- | :--- | :--- |
| 463–465 | `BETWEEN.current.both`、`toHer`、`fromHer` | The old book counts this good from either side. / …the old book counts it good. The other way, it runs uphill. | 两人关系的吉凶，就是星座配对 | 高 |
| 461 | `BETWEEN.falls` | Their star falls on your {kind}. Yours falls on their {kind}. | 同上 | 中 |

### E. 把重量放到真人身上

| 行 | 键 | 原句 | 问题 | 严重 |
| :--- | :--- | :--- | :--- | :--- |
| 356 | `BLOCK_LINES.redMouth` | A third voice has been working between you. Words are doing what hands cannot. | 断言有第三个人在挑拨。10 §7 定了主语只能是她、挡、灯、守护尊 | 中 |
| 201 | `SHADOW_LINES['love/between']` | A third shadow at a table set for two. | 同上 | 中 |
| 351 | `BLOCK_LINES.twoTigers` | Someone beside you is feeding from what is yours. | 断言同事在拿她的东西 | 低 |
| 341 | `GRADE_CLAUSES.drawn` | Something is drawing off your light. | "有东西在吸你的光"，WitchTok 的说法 | 低 |

这一组不全是审核问题。挡是她自己选的影子牌引出来的，所以大多是复述她的话。高风险只在替她新添一个人出来的那两句。

### F. 占卜词（4.6）

| 行 | 键 | 原句 | 严重 |
| :--- | :--- | :--- | :--- |
| 495 | `READING.meta` | Your reading | 高 |
| 187 | `PLAN.lot` | We'll cast your lot. It names what holds you. | 中 |
| 262 | `TURN.cast` | Cast from the night, your star, and your words | 中 |
| 263 | `TURN.lot` | Your lot | 低 |
| 257 | `TURN.yourStar` | Your star | 低（配上 Virgo 时是中，见 4.4） |

### G. 健康和创伤边上（4.9）

| 行 | 键 | 原句 | 严重 |
| :--- | :--- | :--- | :--- |
| 229 | `STARTERS['myself/tired']` | My body | 中 |
| 248 | `RESTATE_FALLBACK.lowOil` | Your body has been running on almost nothing, and you keep saying later. | 中 |
| 208、361 | `SHADOW_LINES['myself/fear']`、`BLOCK_LINES.startled` | Something startled you, and part of you has not come back (since). | 中 |
| 522 | `REMEDIES.callback.say` | Part of you ran when it happened. Hold still, and call it back. | 中 |

### H. 隐私和宗教

| 行 | 键 | 原句 | 问题 | 严重 |
| :--- | :--- | :--- | :--- | :--- |
| 49 | `GUARDIANS.akasagarbha.own` | I'm as wide as the sky, and I keep everything. Nothing you've given is lost. | 跟"不存"打架 | 中 |
| 12–56 | `GUARDIANS.*.deva`、`bija` | ॐ अचलनाथ 等 | 1.1.5，要核对 | 中 |
| 140 | `INVITE.eyes` | An image is only wood until its eyes are opened. | 开光的说法，留着可以，要请人看 | 低 |

### 不用改、可以写进备注的

`DECLINE`（`:170-178`）、`NIGHTLY.saidNo`（`:552`）、`CRISIS`（`:688-698`）、`ASK.tellNote`（`:155`）、`GIFT.note`（`:672`）。

---

## 6. 措辞检查

先说结论：
- 界面里的词是干净的。问题在几类说法（效力、身体、魂），和几样还缺的东西（每句 AI 的 Report、对面不是人的告知、菜单）。
- 指南这边，除了第 4 节，还要做三件小事：AI 写的两句旁边各一个 Report（1.2）；app 和商店里都有能联系到我们的方式；用公司账号提交（5.1.1(ix)）。
- 州法这边，只要哪儿都不说治疗、不说改善心理健康、不把守护尊说成咨询师，管"治疗"的那一类（伊利诺伊、内华达、田纳西、加州 AB 489、犹他、佛蒙特、缅因、罗得岛、科罗拉多）就管不到。可能沾边的是管"陪伴型聊天机器人"的那一类：纽约第 48 条的定义最宽；加州、华盛顿、康涅狄格看能不能"跨多次互动维持关系"。算不算，律师判。该做的几件事大多便宜，现在就可以做（6.3）；不便宜的是纽约第 48 条的年龄要求（7.3）。

### 6.1 审核指南

原文见 [S1]（2026-10-16 版）。下表是意译，括号里是极短的原文。

| 条款 | 说什么 | 跟我们的关系 | 要做的 |
| :--- | :--- | :--- | :--- |
| 1.2 用户生成内容 | 让用户创建、生成内容的 app，明说包括 "AI content creation apps"，要有：过滤、举报、拉黑、公开的联系方式。10-16 新加：不做安全措施，或接到通知不改，算违反开发者行为准则 [S9] | 她写的话和模型写的两句只给她自己看，不分发给别人，严格说不是 UGC 平台。但那两句是 AI 生成的，审核员可能照 1.2 看 | 模型写的两句旁边各一个很小的 Report（发这一句和原因，不带账号）。App 的 About 和商店里都有联系方式。拉黑不适用（没有别的用户），备注里说一句。过滤已有（禁词、长度、不说别人怎么想，`server/src/oracle.js`） |
| 1.1.5 宗教 | 不要煽动性的宗教评论，不要不准确或误导地引用宗教文本 | 八位守护尊的梵文名、种子字、真言，"开眼" | 请人核对（第 8 节第 4 件）；出处写进 About 和描述 |
| 1.1.6 | 管假功能。原文顺带说，写 "for entertainment purposes" 挡不住这一条 | 说明审核员不吃"仅供娱乐"这一套 | 商店和 app 里不靠"娱乐"脱身。纽约刑法要的那句放在条款里（6.2 最后） |
| 1.4.1 医疗 | 可能给出不准确的医疗信息、或能用来诊断治疗的 app，审得更严；要提醒用户先问医生 | 不是医疗 app。疾病、生育已经推开，推开那句说 "This one belongs to a doctor"（`copy.js:172`、`:174`）。风险在说法上 | 类别不放 Health & Fitness；4.5、4.9；词表（6.4） |
| 2.1 和"提交前" | 给审核员完整的访问；不明显的功能和内购在备注里详细解释；审核期间后端开着 | 第一盏灯七晚才收，同一时间只点一盏，一次会话走不到付费 | 4.3 的 Lamps 和 "Set this lamp down"；14a 的备注和视频；审核期间服务器和模型都开着 |
| 2.3.1(a) | 新功能在备注里具体写；不宣传没有的东西 | 描述和截图要跟提审的 build 对得上 | 14a 是按改完以后的 app 写的，没改完就改 14a |
| 2.3.7 | 名字独特；关键词准确；副标题不能有无法验证的宣称 | 不写 relief、heal、calm 这类 | 14a 已避开 |
| 2.5.19（10-16 新） | 不许有隐藏、休眠或没写进文档的功能；过审后变样，会被下架、移出开发者计划 [S9] | 不能先藏起签和星、过审后从服务器打开；提审的 build 里不能留调时间的后门 | 第 3 节已说；14a 的视频按真实的夜晚录 |
| 3.1.1 | 解锁功能用内购；买来的点数不能过期；随机物品（loot box）要先公开概率 | 灯是消耗型，没有期限 | 签是按日子、她的星和她的话算出来的，花钱买的是一盏灯，不是一次随机抽取。备注里写一句，免得被当成 loot box。换手机灯就没了，见第 8 节第 3 件 |
| 4.2 最低功能 | 要比"重新包装的网站"多；不够有用、不像 app 的不收 | 关掉重开只有一盏灯（第 2 节第 18 行） | 4.3。iOS 照 AGENTS 用原生（StillburnKit）做，不要拿 WebView 套 `web/` |
| 4.7 | App 里不在二进制里的软件，包括 chatbots，开发者对它合规负责 | 模型写的两句由我们负责 | 已有：输出检查、`is_crisis`、不合格就换成预写句 |
| 5.1.1(i) | 隐私政策在 ASC 和 app 里都要好找；写清收什么、给谁、留多久、怎么撤回同意和删除 | C 组在写 | 菜单里放链接；照 A 组的事实写（存什么、不存什么） |
| 5.1.1(v) | 能建账号就要能在 app 里删，自动生成的匿名账号也算 [S38] | A 组的 "Delete everything" 已覆盖 | 无 |
| 5.1.1(ix) | 高度管制行业（举例有 healthcare）或"需要敏感用户信息"的 app，应该由提供服务的法律实体提交，不要用个人开发者账号 | 不是医疗服务，但她写的可能涉及情绪和健康（A 组的同意页也这么认定） | 用组织（公司）开发者账号提交（第 8 节第 5 件） |
| 5.1.2(i) | 把个人数据给第三方 AI 之前，写清给谁，拿到明确同意 | A 组的同意页已覆盖：点名提供方，两个分开的勾 | 提供方定下来（第 8 节第 6 件）；隐私页写一致 |

### 6.2 州法

先说怎么读："对我们"一栏是我照条文读的，不是法律意见，算不算被管由律师判（第 8 节第 3 件）。条文由研究 agent 从州议会网站核对过；标"二手"的只来自律所文章或汇总页。

**一类：管"治疗"和冒充持证专业人员。** 我们不说治疗、守护尊不当咨询师，就不沾。

| 州 | 法 | 生效 | 管什么 | 对我们 |
| :--- | :--- | :--- | :--- | :--- |
| 伊利诺伊 | WOPR 法（Public Act 104-0054，225 ILCS 155）[S48] | 2025-08-01 | 任何人或公司不得向本州公众提供、宣传或以其它方式提供 therapy 或 psychotherapy 服务，包括通过互联网上的 AI，除非由持证专业人员提供。"Therapy 服务"指诊断、治疗或**改善**心理或行为健康的服务。例外：宗教辅导、同伴支持，以及不声称提供治疗的公开自助材料和教育资源。每次违法最多罚 1 万美元 | 要害是"改善心理健康"：只要 app、商店、官网、广告说能缓解焦虑、让人好受，就像在宣传治疗服务。照现在的写法，能落进"自助材料"的例外，前提是从不声称是治疗 |
| 内华达 | AB 406（2025）[S49] | 2025-07-01 | AI 提供方不得明示或暗示：AI 能提供专业的心理或行为健康照护；用户能通过模拟对话的功能得到这种照护；AI 或它的任何部分、功能、化身（avatar）或形象是治疗师、咨询师、心理医生、医生等。也不得提供专门编程来做"真人做就算执业"的服务。每次最多罚 1.5 万美元。不声称专业照护的自助材料不受限 | 守护尊就是"化身"。它可以护着她、陪着灯，不能被说成 counselor、healer 或"心理健康的向导" |
| 田纳西 | SB 1580 / HB 1470（Public Chapter 647）[S56] | 2026-07-01 | 不得宣传或对公众表示 AI 是、或能充当合格的心理健康专业人员。按消费者保护法处罚，每次 5,000 美元 | 同上 |
| 加州 | AB 489（2025 年第 615 章）[S52] | 2026-01-01 | AI 的广告或功能里，不得用暗示持有医疗执照的词；每用一次算一次违法 | 不用 therapist、counselor、doctor、nurse 这类词 |
| 得州 | HB 149（TRAIGA）[S55] | 2026-01-01 | AI 告知的义务只管政府和医疗服务。对所有人：不得开发或部署"意在"煽动自伤、伤人或犯罪的 AI。只有总检察长执法，有 60 天补救期 | 危机处理已覆盖，基本不沾 |
| 犹他 | HB 452（2025，犹他法典第 13-72a 章）[S50] | 2025-05-07 | "心理健康聊天机器人"要同时满足两条：用生成式 AI 做像跟持证治疗师那样的私密对话；**并且**提供方宣称、或一般人会相信它能提供心理治疗、或帮人管理或治疗心理问题。只给脚本化输出的（冥想引导、正念练习）不算。被管的话：先告知是 AI；不得把用户输入卖给或分享给第三方（为功能签约的除外，且要照 HIPAA 的标准）；广告受限。行政罚款每次最多 2,500 美元，法院最多 5,000 | 第二条是我们能控制的：不说"帮你管理焦虑"，就不沾。沾了的话，把她的话发给模型提供方要照 HIPAA 的标准签约，代价很大 |
| 佛蒙特 | Act 156（H.816，18 V.S.A. §7115）[S65] | 2026-06-17 | 公司或机构不得向公众提供、宣传或以其它方式提供心理健康服务，包括通过 AI，除非由心理健康专业人员提供。"心理健康服务"指通过治疗性交流来诊断、治疗或处理心理或行为健康；"治疗性交流"指意在诊断、治疗、给康复支持或临床建议的互动，例子里有在她难受时安慰、共情。条文里**没有**自助材料的例外。算违反消费者保护法：总检察长每次最多罚 1 万美元，个人也能起诉 | 这一类里最严：没有自助材料的例外，个人能告。我们靠的是没有"意在治疗"的东西：哪儿都不说能处理心理问题，守护尊的话不当临床支持 |
| 缅因 | LD 2082（2025 年公法第 687 章，10 M.R.S. §1500-EE）[S66] | 2026-07-29（这个日期是二手） | 不得向公众提供、宣传治疗或心理治疗服务，包括通过 AI，除非由持证人员提供。"治疗性交流"指在临床或专业场合、意在诊断、治疗或处理心理、情绪或行为问题的互动，包括在她难受时给情绪支持、安慰、共情。只有研究这一个例外。总检察长每次故意违法最多罚 1 万美元；花了钱、有损失的消费者，书面催告 30 天后能起诉 | 要害是"临床或专业场合"：app 不说是治疗，守护尊不扮咨询师，就不在这个场合里 |
| 罗得岛 | 第 40.1-5.5 章（2026 年公法第 373、374 章）[S67] | 2026-06-22 | 跟伊利诺伊几乎一样：不得通过 AI 等方式向公众提供治疗服务，除非由持证人员提供；"治疗性交流"包括在她难受时给情绪支持、安慰、共情。例外有宗教辅导、同伴支持，和不声称提供治疗的公开自助材料 | 同伊利诺伊 |
| 科罗拉多 | HB 26-1195（2026 年第 358 章，C.R.S. 6-1-1705.2）[S68] | 2026-08-12 | 对任何人：AI 的广告、界面和输出里，不得暗示由本州持证心理治疗师提供或认可，不得说系统提供心理治疗，**不得把用户数据说成像治疗师和来访者之间那样保密**。日记、反思、正念、危机资源这类健康工具可以豁免，但两样都要做到：不诊断、不治疗心理疾病；清楚写明不能代替临床照护。每次最多罚 2 万美元 | 讲隐私只照实说存什么、不存什么，不拿治疗师的保密来比（6.4）。14a 的描述已经写了不代替治疗和医疗；About 里也放一句 |

**二类：管"陪伴型"或"对话型"聊天机器人。** 可能沾边，要律师判。

| 州 | 法 | 生效 | 管什么 | 对我们 |
| :--- | :--- | :--- | :--- | :--- |
| 纽约 | 一般商业法第 47 条（§1700–1704）[S53] | 2025-11-05 | "AI companion"：用 AI 模拟持续的、像人一样的关系，靠的是下面三条（条文用 and 连着，三条都要）：记住以前的互动和偏好来个性化；主动问超出回答范围的、关于情绪的问题；就她的私事持续对话。对所有用户：要有发现自杀念头并转介 988 和危机短信的流程；每次互动开始时（一天最多一次）和连续互动每 3 小时，清楚地告诉她对面不是人。总检察长执法，每天最多 1.5 万美元 | 三条我们可能都碰到：七晚记着这件事；每晚问一句（`NIGHT_ASK`，`copy.js:559` 起）；守护尊用第一人称陪着她，还说 "You're keeping time with me"（`:539`）。夜里的话是预写的、不调模型，算不算"用 AI 的系统"，律师判。便宜的做法见 6.3 第 2 条 |
| 纽约 | S9051-B（2026 年第 368 章，一般商业法第 48 条）[S54] | 2027-01-01 | "Covered AI companion"：有自然语言界面、对用户输入给出持续的、自适应回应的生成式 AI 系统，不限于第 47 条的 AI companion。它的"不安全功能"，要先用合规的方法确认她不是未成年人才能给。单子上有：让人觉得它是人、活着或有人的感情；说跟她有私人关系或是权威；以自己的看法或情感诉求的口吻说话；奉承；主动问她的情绪；**用 12 小时以前或上一次会话里得到的、关于她身心或私事的信息**；等等。确认的方法：**自报成年不算数**；要提供不止一种，其中至少一种不靠政府证件，或能让她对我们匿名。总检察长执法，每次最多 2.5 万美元 | **定义最宽、对我们代价最大的一条。** 模型只写两句；但如果整个 app 被当成一个 covered AI companion，七晚记着她的事、守护尊第一人称的话、每晚那一问，都在单子上。那样的话，在纽约要先确认她成年，靠生日的 18 岁门槛不够（7.3）。算不算，律师判 |
| 加州 | SB 243（2025 年第 677 章）[S51] | 2026-01-01；年报从 2027-07-01 起 | "Companion chatbot"：有自然语言界面、给出自适应的像人的回应、能满足用户社交需要（包括有拟人特征、能跨多次互动维持关系）的 AI。要求：一般人可能误以为是真人时，清楚告知是 AI；要有防止产出自杀、自伤内容的流程，转介危机热线，流程细节公开在网站上；在 app 上写明陪伴型聊天机器人"可能不适合某些未成年人"；每年向州自杀预防办公室报转介次数；受害人可以起诉，每次至少 1,000 美元 | 模型只写两句、不聊天，像是不算；但守护尊有拟人特征，又跨七晚。要做的都便宜，而且大多已在路上（6.3） |
| 加州 | SB 1119（2026 年第 190 章）[S76] | 2026-09-10 签；很多条 2027-07-01 起 | 改了 SB 243：删掉"知道用户是未成年人时"的那几条。运营者要么按加州的年龄信号法（AB 1043）确定用户年龄，要么对所有用户都按保护儿童（未满 18 岁）的标准来；禁止儿童使用的，要在网站上公开说明怎么做年龄保证。检察官起诉，每个受影响的孩子，过失最多罚 5,000 美元，故意最多 1.5 万 | 如果算陪伴型聊天机器人：我们挡掉未满 18 岁的，就要在网站上写明怎么挡的；年龄要按 AB 1043 的信号定，只靠她报生日可能不够（7.3） |
| 佐治亚 | SB 540（Act 518）[S57] | 2027-07-01 | 定义跟纽约第 47 条一样，三条都要满足。要求：每次会话开始和每 3 小时告知不是真人；危机流程，在网站和 app 里公开摘要，每年公布转介次数；不得声称有心理健康执照 | 同纽约第 47 条 |
| 艾奥瓦 | SF 2417（2026 年第 1068 章）[S58] | 2027-07-01 起适用 | "对话型 AI 服务"：主要目的是模拟人类对话的公开 AI 服务。不包括"主要目的不是对话的 app 里的一个功能"，也不包括只就窄题目输出的。对所有用户：一般人会以为是真人时要告知；危机流程；不得让人以为它提供执业的心理服务 | 我们像是落在"app 里的一个功能"的例外里 |
| 夏威夷 | SB 3001（Act 248）[S59] | 2026-07-14 | "AI companion"，定义同佐治亚（三条都要）。一般人会以为是真人时要告知；危机流程；用循证方法衡量自杀风险；不得表示能提供专业心理照护（这里没有"故意"的限定）；从 2028 年起每年向卫生部报告 | 同佐治亚 |
| 华盛顿 | ESHB 2225（2026 年第 168 章）[S69] | 2027-01-01 | "AI companion chatbot"：有自然语言界面；给出自适应、像人的回应，包括有拟人特征；能跨多次互动维持关系。对所有用户：互动开始时和之后至少每 3 小时，清楚告知它是人工生成的、不是人；被问到也不说自己是人；危机流程，细节公开在网站上**和 app 里**，附上一年的转介次数。对未成年人：禁止八种操纵手法，其中有催她回来找安慰、把买东西说成维持关系所必需。违法即违反消费者保护法：总检察长每次最多罚 7,500 美元，生意或财产受了损害的个人能起诉 | 定义跟加州 SB 243 一样宽，守护尊拟人、跨七晚，可能沾边。6.3 都覆盖，危机流程要在 app 里也放一份 |
| 俄勒冈 | SB 1546（2026 年第 85 章）[S70] | 2027-01-01 | "AI companion"，三条跟纽约第 47 条一样，都要满足。对所有用户：一般人会以为是真人时要告知；危机流程，公开在网站上；每年 12-31 前公布上一年的转介次数。只能由有损失的个人起诉，每次至少 1,000 美元 | 同纽约第 47 条；个人能告，律师要先看 |
| 康涅狄格 | Public Act 26-15 第 4–6 节 [S71] | 2027-01-01 | "AI companion"：有自然语言界面，给出自适应、像人的回应（包括拟人特征），能跨多次互动维持关系。不管"主要功能不是谈心理健康的窄任务工具"。对所有用户：危机流程，公开在网站上；不说自己是人；一般人会以为是真人时，要么一直显示告知，要么每 24 小时第一次互动开始时、之后每 3 小时告知。只有总检察长执法 | 定义同华盛顿；"窄任务工具"的例外也许用得上。6.3 已覆盖 |
| 罗得岛 | 第 6-64 章（2026 年公法第 375、376 章）[S67] | 2027-01-01 | "AI companion"，三条跟纽约第 47 条一样，都要满足。对所有用户：危机流程；每次互动开始时和之后至少每 3 小时，清楚告知对面不是人；从 2027-07-01 起每年向总检察长报告。每天最多罚 1.5 万美元 | 同纽约第 47 条 |
| 科罗拉多 | HB 26-1263（2026 年第 208 章）[S72] | 义务从 2027-01-01 起；总检察长的细则 2027-01-14 生效 | 对象是"主要用来模拟人类对话"的公开 AI 系统。别的 app 里的一个功能不算，前提是这个功能不是为了模拟情感陪伴；细则列了判断的因素：拟人的设计、让用户给它起名或设形象、一味附和、记住以前的对话来维持关系（包括问她的情绪），没有哪一条单独就够。对所有用户：每天第一次互动开始时、连续每 3 小时（或一直显示）、被问到时，告知是 AI；危机流程；每年向总检察长报告；不得暗示是持证的医疗、法律、心理或营养专业人员；用"商业上合理"的方法估计年龄。总检察长按消费者保护法执法，每次最多罚 2 万美元，不新设个人起诉 | 主体是仪式，模型只写两句，像是落在例外里。但守护尊拟人、跨七晚、每晚问一句，细则的因素碰到几条。算的话，要估计所有用户的年龄（7.3） |
| 爱达荷 | S 1297（2026 年第 249 章）[S73] | 2027-07-01 | 对象同科罗拉多。不管另一个程序里不是聊天服务的功能，也不管窄题目的工具（没有附加条件）。对所有用户：一般人会以为是真人时告知；遇到自杀念头的危机流程；不得故意把它编成明说提供专业心理健康照护。总检察长执法，每次 1,000 美元，每个运营者最多 50 万 | 像是落在例外里 |
| 内布拉斯加 | LB 525 第 12–18 节 [S74] | 2027-07-01 | 同爱达荷；危机流程也包括自伤。总检察长执法，每次至少 1,000 美元，最多 50 万 | 同爱达荷 |

**查过、跟我们无关或没通过的**：纽约 S9008-C 的 Y 部分（Safe by Design Act，2027-01-01）只管有个人主页和私信的社交类平台；纽约 S7263-A（不许冒充持证人员、所有聊天机器人都要告知是 AI）两院都没通过；加州 SB 903（心理治疗里用 AI）被州长否决；新泽西本届的几个法案都还在委员会；宾夕法尼亚上一届的四个法案随会期结束作废 [S75]。这一节的州法先从二手汇总 [S60] 里找到，再逐个读了原文；二手汇总有几处错（比如罗得岛的章号、科罗拉多的罚款），以原文为准。

**纽约刑法 §165.35（算命）**[S61]：为了收费而声称能算命，或自称能用"神秘力量"回答私事、给私事出主意、驱除或影响"邪灵或诅咒"，是 B 级轻罪；只为娱乐或消遣的表演除外。条文从 2014 年起没改过。有废除它的法案（参议院 S8682-A、众议院 A9387-A），都还在委员会，本届 2026-12-31 结束 [S81]。
- 对我们：灯收费，签和守护尊都在给私事出主意。我没查到用这一条告 app 的案子。
- 这里有个两难：要靠"娱乐"的例外，就得在条款里说是娱乐；可 1.1.6 说明审核员不认"仅供娱乐"，商店里写娱乐又会被归进算命。我的建议是照 04 §5，把 "for reflection and ritual; it does not predict outcomes" 写进条款，商店里不提娱乐。条款最后怎么写，律师定。

**FTC 法第 5 条**：仪式效力的说法要有依据（4.5）。FTC 2025-09-11 向 7 家公司发了 6(b) 命令，调查当陪伴用的 AI 聊天机器人 [S80]；2026 年在 ftc.gov 上没查到针对 AI 心理健康宣称的执法，没查到不等于没有。

### 6.3 合起来要做的

1. **哪儿都不说治疗、不说改善心理健康，守护尊不当咨询师或疗愈者。** 做到这一条，伊利诺伊、内华达、田纳西、加州 AB 489、犹他、佛蒙特、缅因、罗得岛、科罗拉多 HB 26-1195，以及陪伴类法里关于执照的条款，照条文读就都碰不到。佛蒙特、缅因没有自助材料的例外，个人也能告，所以官网、广告、TikTok 一样要守。词表见 6.4。
2. **告诉她对面不是人。** A 组的同意页之外，每晚第一屏加一句很小的话，比如 "Your guardian's words were written ahead. Two lines come from an AI model. No one is on the other side."（措辞再定）。纽约第 47 条要的就是"每次互动开始时，一天最多一次"；华盛顿、罗得岛、科罗拉多、康涅狄格也是开始时一次、之后每 3 小时一次。我们一晚不到一分钟，开始时一句就够。便宜，建议照做；措辞请律师一起看。
3. **危机流程公开。** App 里已有；C 组把摘要放到网站上，About 里也放一份（加州 SB 243、佐治亚、康涅狄格、俄勒冈要网站上有；华盛顿要网站和 app 里都有）。危机页被打开的次数不挂账号地计数（A 组已做）：华盛顿要公开上一年的次数，加州、俄勒冈、科罗拉多、罗得岛要年报，用的都是这个数。我们的检查是手机上的关键词表加模型的 `is_crisis`；几个州要"循证"的识别方法，够不够，律师判（第 8 节第 3 件）。
4. **写明不适合未成年人。** 写在 About 和商店描述里。加州 SB 243 §22604 只要求写"可能不适合某些未成年人"，我们是 18+，说得更彻底。
5. **年龄。** 18 岁门槛（4.8）；纽约第 48 条、科罗拉多 HB 26-1263、加州 SB 1119 可能要求比自报更强的方法（7.3）。
6. **数据。** 她的话不存（现在就是这样）；跟模型提供方签数据处理协议，开零数据保留（第 8 节第 6 件）。
7. **不拿守护尊卖灯。** 不说"没有灯她就走了""她在等你点灯"这类话。华盛顿、康涅狄格对未成年人明文禁止把买东西说成维持关系所必需；我们是 18+，但这条便宜，对谁都照做。现在的文案里没有这类话。

### 6.4 词表：营销和 app 里都不用的词

扫过 `web/js` 和 `web/index.html`：界面里现在一个都没有。服务器的提示词也叫模型避开 anxiety、trauma、healing、therapy 这一类（`server/src/oracle.js:29`、`:163`）。下面这张表是给商店、官网、TikTok 和以后的新文案用的。

| 不用 | 为什么 | 换成 |
| :--- | :--- | :--- |
| therapy、therapist、therapeutic、counseling、counselor | 伊利诺伊、内华达管"提供或宣传治疗"；说了治疗，就成了 5.1.1(ix) 里的医疗服务 | 不说。只在免责里用："isn't therapy or medical care" |
| treat、treatment、heal、healing、cure、recovery | 治疗和疗效宣称；1.4.1 | set it down、let it go、break its hold（后者要去掉效力的意思，见 4.5） |
| anxiety、anxious、depression、panic、trauma、PTSD | 病名；暗示能处理这些病 | what weighs on you、a worry、what won't leave you alone |
| mental health、emotional support、wellness、self-care、stress relief | 把 app 摆进心理健康服务；FTC 和州法看的就是这类宣称 | a night ritual、thirty seconds a night |
| sleep better、calm your mind、reduce stress | 效果宣称，我们没有依据 | 不说效果，只说做什么 |
| diagnose、diagnosis | AGENTS.md 本来就禁 | mirror、naming |
| confidential、safe space、"like talking to a therapist" | 科罗拉多 6-1-1705.2 不许把数据说成像治疗师那样保密 | 照实说存什么、不存什么，跟隐私页同一套话 |
| astrology、horoscope、zodiac、birth chart、tarot、psychic、fortune、oracle、I Ching、lucky、destiny | 4.3(b) 的关键词，审核员会照着归类 | the lot、the moon's mansions、the old rules（只在描述里照直写一次，见 14a） |
| curse、hex、spell、karma、manifest | 符咒和新世纪的说法；AGENTS.md 也禁 | 不说 |

能放心用的：ritual、a matter、what weighs on you、set it down、let go、the lamp、seven nights、your guardian、the old rules、worry、overthinking。

---

## 7. 年龄分级问卷怎么填，为什么定 18+

### 7.1 问卷逐项

背景：
- 2025-07 Apple 改了分级，加了 13+、16+、18+，问卷加了"应用内控制""能力""医疗或健康"几部分 [S41]。
- 2026-11-16 起又加了两题：Shared Location、Dating and Relationships。所有 app 都要在 2027-01-12 前答完 [S10]。
- Apple 要求打分时把 AI 助手和聊天功能可能带来的内容一起算进去 [S41]。

题目和定义见 [S39]。下表照我们改完第 4 节以后的 app 填：

| 部分 | 题 | 填 | 为什么 |
| :--- | :--- | :--- | :--- |
| In-App Controls | Parental Controls | 无 | 没有家长控制 |
| | Age Assurance | 接了 Apple 的 Declared Age Range API 就填有；只靠她报生日就填无 | Apple 的定义是"确认年龄的机制"，举的例子是这个 API、年龄估计和证件。自报生日算不上确认，填有就是夸大 |
| Capabilities | Unrestricted Web Access | 无 | 只链到自己的隐私页、条款和 988。不要在 app 里开能随便浏览的网页 |
| | User-Generated Content | 无 | 她写的只给她自己看，不向别人分发 |
| | Social Media、Messaging and Chat | 无 | 用户之间没有交流 |
| | Shared Location（新） | 无 | 不用位置 |
| | Advertising | 无 | 没有广告 |
| Mature Themes | Profanity or Crude Humor | 无 | |
| | Horror/Fear Themes | Infrequent | Apple 举的例子里有"超自然元素"。守护尊、"把跑掉的那部分叫回来"（`copy.js:522`）、深夜点灯，照实选偶尔 |
| | Alcohol, Tobacco, or Drug Use | 无 | |
| | Dating and Relationships（新） | 无 | 不撮合真人；守护尊也不是谈恋爱或有性内容的虚拟伴侣。前提：模型的提示词里明确禁止浪漫和性的内容；"Love" 那扇门谈的是她现实里的关系。这一题填有就是最低 18+ |
| Medical or Wellness | Medical or Treatment Information | 无 | 不给诊断和治疗建议，健康问题推开 |
| | Health or Wellness Topics | 有 | 定义是"自我照顾或生活方式的建议"。每晚的仪式，还有 "Keep close to home"（`copy.js:604`）这类话，算得上。照实填，它只要求 9+。这是分级的照实回答，不是宣传口径：商店里照样不用 self-care 这个词（6.4） |
| Sexuality or Nudity | Mature or Suggestive Themes | Infrequent | 定义里包括现实问题、心理创伤、道德两难。她带来的是分手、家里、老板；"a Startled Soul" 碰到创伤 |
| | Sexual Content or Nudity、Graphic Sexual Content | 无 | |
| Violence | 全部 | 无 | |
| Chance-Based Activities | Gambling、Simulated Gambling、Contests | 无 | 起签不是下注 |
| | Loot Boxes | 无 | 花钱买的是一盏灯（一件事走完七晚），不是随机物品。签是按日子、她的星和她的话算出来的。14a 的备注里写一句 |

照这样填，算出来大约是 9+。然后在问卷最后的 "Override to Higher Age Rating" 选 18+ [S40]。条款里写的最低年龄高于算出来的分级时，Apple 本来就要求这样设 [S40][S41]。可选的 Age Suitability URL 填条款里讲年龄的那一节。

### 7.2 为什么定 18+

1. **内容是成年人的事。** 工作、感情、家里，加上"断"和她自己的生日。04 和 12 都按 20–35 岁设计。
2. **她写的话会发给第三方 AI。** 涉及未成年人的数据（联邦的 COPPA、各州的儿童隐私法），门槛高得多。
3. **各州聊天机器人法对未成年人的要求最重**：加州、纽约第 48 条、华盛顿、康涅狄格、俄勒冈、科罗拉多、佐治亚、艾奥瓦、夏威夷等（6.2）。定 18+，app 里再挡住，是把这一块整体避开。年龄怎么确认另说（7.3）。
4. **付费，又挨着算命。** 按件收费的灯，加上纽约刑法 §165.35，对未成年人只会更难讲。
5. 同类里用 AI 写解读的 app，多数也定 17+ 或 18+（1.4）。

18+ 的代价：
- 开了"屏幕使用时间"限制的未成年人，要家长批准才能下载 [S42]。这正是我们要的。
- 澳大利亚、巴西、新加坡：从 2026-02-24 起，Apple 不让没被确认是成年人的用户下载 18+ 的 app [S43]。1.0 只上美国（14a），暂时不受影响；以后上澳大利亚要算上这一层。
- **18+ 代替不了 Apple 的年龄 API。** Apple 的问答写明：分级是内容的事；法律要求的地方，还是要用 Declared Age Range API 查年龄 [S42]。目前跟美国有关的：
  - 得州 SB 2420：Apple 说法院的禁令解除了，从 2026-06-04 起对得州新建的 Apple 账号生效 [S44]；最高法院 2026-07-06 没有撤销暂缓令，上诉还在打 [S77]。条文还要求：条款或隐私政策有"重大变更"之前，先通知商店；"重大"包括加新的变现功能。我们以后加新的内购算不算，律师判。
  - 犹他：Apple 说从 2026-05-06 起向 app 提供犹他新账号的年龄段 [S43]；州里 2026 年的 HB 498 把开发者的义务推到了 2027-05-06 [S45]。
  - 路易斯安那：Apple 说 2026-07-01 [S43]；州里 2026 年的 HB 977（Act 185）取代了 2025 年那部法，部分条款 2027-07-01 生效 [S46]。
  - 加州 AB 1043：2027-01-01 起，app 下载后第一次打开时，开发者要向系统或商店请求这个用户的年龄信号 [S47]。加州 SB 1119 又要求禁止儿童使用的陪伴型聊天机器人，公开说明怎么确认年龄（6.2）。
  - 阿拉巴马 HB 161：2027-01-01 生效，总检察长执法（二手 [S78]）。科罗拉多 SB 26-051 要求操作系统传年龄信号，主要义务从 2028-07-01 起 [S79]。
  - 这些法主要管"未成年人用 app 要家长同意"和"重大更新要重新征得同意"。我们 18+、在 app 里挡掉未成年人，大部分义务可能落不到我们头上。但要不要接这个 API、怎么接，律师判（第 8 节第 3 件），工程上 A 组接。

### 7.3 App 里的门槛

- `web/js/opening.js:190` 的下限改成 18 岁（4.8）。不满 18 的，一句话说明这个 app 只给成年人，就此停下，不存她填的日期。
- 条款写最低 18 岁，跟分级一致。
- **纽约第 48 条（2027-01-01 起）代价最大**，前提是我们被认定为 covered AI companion（6.2）。那样的话，七晚记着她的事（用上一次会话里她的私事）、守护尊第一人称的话、每晚那一问，都要先确认她成年才能给。确认不认"自报成年"，要提供不止一种方法，其中至少一种不靠政府证件或能让她保持匿名 [S54]。候选是 Apple 的 Declared Age Range API（在法律要求的地区，Apple 会确认账号持有人的年龄，再把年龄段告诉 app [S42]），再加一种别的方法。先请律师判要不要；要的话，A 组接。
- 科罗拉多 HB 26-1263（2027-01-01 起）要求被管的运营者用"商业上合理"的方法估计所有用户的年龄，细则说证件不能是唯一的方法 [S72]。加州 SB 1119 要求按 AB 1043 的年龄信号定年龄，挡掉未成年人的要在网站上写明怎么挡 [S76]。跟纽约一起问律师。

---

## 8. 只有你能做的事

按先后排。

1. **预约 App Review 咨询（Meet with Apple）。** 要排期，所以最先做。
   - 入口：Apple Developer 网站的活动页，搜 "App Review"（[S33]）；说明在 [S32]。要用开发者账号登录。
   - 要带这个 app 的 Apple ID，所以要先在 App Store Connect 建好 app 记录（第 5 件）。两件事一起开始。
   - 每周二、四，30 分钟，Webex。12-09 看到的场次有 12-15/16 和 12-17/18。只提供信息，不预审。
   - 带上 14a 的截图、Review Notes 和演示视频；视频还没录，就先带网页原型的录屏。要问的问题在 14a 第 5 节。
   - 年底审核会慢：Apple 2024 年的公告说 12-20 到 12-26 审得慢，2023 年是 12-22 到 12-27 [S62]。2026 年的公告 12-10 还没看到。提审日期按会慢来排。
2. **拍板四件要你定的事。**
   - 4.2 时间断定：A、B、C 选一个（我建议 B）。
   - 4.4 提审版开不开 the nights 和 between；星座名换成什么。
   - 4.3 的菜单和 "Set this lamp down"：要不要做，跟 A 组的删账号、内购账本怎么接。
   - App 名：14a 第 1 节给了一个推荐、三个备选。
3. **找美国律师，约两小时，确认这几件（细节在 6.2、7.2）：**
   - 陪伴型聊天机器人：每件事一句复述、一句断语，守护尊预写的话跨七晚，每晚问一句。这在纽约第 47 条、加州、华盛顿、俄勒冈、康涅狄格、罗得岛、科罗拉多、佐治亚、夏威夷下算不算；加州、华盛顿、俄勒冈许个人起诉，先看这三个。算的话，6.3 那几件够不够，手机上的关键词表加模型的 `is_crisis` 算不算"循证"的危机识别。
   - 纽约第 48 条（2027-01-01 起）：我们算不算 covered AI companion；七晚的灯算不算它的"不安全功能"；算的话，年龄要怎么确认。科罗拉多 HB 26-1263、加州 SB 1119 的年龄要求一起问（7.3）。
   - 伊利诺伊、内华达、田纳西、加州 AB 489、犹他、佛蒙特、缅因、罗得岛、科罗拉多 HB 26-1195：我们的功能和说法，会不会被当成治疗、冒充持证人员，或心理健康聊天机器人。佛蒙特、缅因没有自助材料的例外，要单独看。
   - 得州、犹他、路易斯安那、加州、阿拉巴马的应用商店年龄法：18+ 的 app 要不要接 Declared Age Range API；以后加新的内购，算不算得州法里要先通知商店的"重大变更"。
   - 华盛顿 My Health My Data Act 这类消费者健康数据法：她写的烦心事算不算健康数据，A 组的同意页够不够。
   - 纽约刑法 §165.35（收费算命）：条款怎么写。
   - 消耗型的灯配匿名账号：没用掉的灯换手机就没了，删账号时也没了，条款怎么写，退款怎么处理。
   - 仪式效力的说法在 FTC 法第 5 条下的边界（4.5）。
4. **请人核对宗教内容。** 找两三位真言宗或梵文背景的人，看：八位守护尊的梵文名（`copy.js:12-56` 的 `deva`）和种子字（`data/guardians.json`）、二十七宿的梵文标记、生年和守护尊的对应、"开眼"那一步的说法、About 和商店描述里讲出处的那一段（14a 第 1 节）。最好请其中一位同意署名。这件事 04 第 4 节就提过，现在还没做。
5. **App Store Connect 里只有账号持有人能做的：**
   - 用组织（公司）开发者账号提交，不用个人账号（5.1.1(ix)，见 6.1）。组织账号要 D-U-N-S 编号，办下来要时间；现在是个人账号的话，先办这个；
   - 建 app 记录和正式的 Bundle ID；
   - 填年龄分级问卷（第 7 节）和 App Privacy；
   - 建两个消耗型内购，跟 1.0 一起提交；建沙盒测试账号；
   - 签付费 app 协议，填税务和银行；
   - 填 App Review 的联系人（电话、邮箱只填在 ASC 里，不进仓库）；
   - 上传演示视频。
6. **正式的 AI 提供方账号。** 现在的模型通道只能开发测试用（11 §6）。签数据处理协议，开零数据保留，把提供方的名字定下来。同意页、About、14a 的 `[PROVIDER]` 都要用这个名字。
7. **发布官网的页面。** C 组在写隐私政策、条款、危机协议；还要一个有真实联系方式的支持页。ASC 要填这些网址，SB 243 要求危机协议公开在网站上。
8. **在真机上录演示视频**（14a 第 4 节）。要录到第二、第七、第八晚，所以提审前 8 天就得开始。打包上传 TestFlight 要一台装了 Xcode 的 Mac（00 说本机没有）。
9. **名字。** 查 "Stillburn" 的商标和 App Store 上有没有重名（2.3.7 也要求名字独特）。
10. **别把 TestFlight 外测当成过审信号。** 外测要过 Beta App Review，但那一关不按 4.3(b) 判（00 第 5 节）。

---

## 来源

会变的页面（指南、帮助页、商店页、活动页）是 2026-12-09 看的；州法原文是 12-09 到 12-10 从州议会网站读的。论坛帖写发帖的年月。

**Apple 的规则和公告**
- [S1] App Review Guidelines（页面标 2026-10-16 更新）：https://developer.apple.com/app-store/review/guidelines/
- [S2] Apple 开发者新闻，2026-06-08，4.3 重写：https://developer.apple.com/news/?id=a233fmpw
- [S3] MacRumors，2026-06-09：https://macrumors.com/2026/06/09/app-store-guidelines-low-quality-apps/ ；9to5Mac，2026-06-09：https://9to5mac.com/2026/06/09/apple-tightens-app-review-guidelines-against-apps-that-do-not-add-value-to-the-app-store/
- [S4] Apple 开发者新闻，2025-11-13，5.1.2(i) 写明第三方 AI：https://developer.apple.com/news/?id=ey6d8onl
- [S5] 9to5Mac，2026-02-06，随机和匿名聊天 app：https://9to5mac.com/2026/02/06/apple-says-random-or-anonymous-chat-apps-no-longer-welcome-on-the-app-store/
- [S9] Apple 开发者新闻，2026-10-16，两篇：https://developer.apple.com/news/?id=92th7e5i ，https://developer.apple.com/news/?id=vvzx6cul
- [S10] Apple 开发者新闻，2026-11-02，年龄分级的两个新题：https://developer.apple.com/news/?id=yxkh08us
- [S24] Apple 2025 年 App Store 透明度报告：https://www.apple.com/legal/app-store/transparency/2025/ ；Apple Newsroom，2026-05-20：https://www.apple.com/newsroom/2026/05/the-app-store-stopped-over-2-point-2-billion-usd-in-fraudulent-transactions-in-2025/
- [S32] App Review 咨询的帮助页：https://developer.apple.com/help/app-review/before-submitting-for-review/app-review-appointment
- [S33] Meet with Apple 活动页（搜 App Review）：https://developer.apple.com/events/view/upcoming-events?search=app+review
- [S34] 向 App Review Board 申诉的帮助页：https://developer.apple.com/help/app-review/after-submitting-for-review/appeal-to-the-app-review-board
- [S38] 在 app 里提供删除账号：https://developer.apple.com/support/offering-account-deletion-in-your-app/
- [S39] 年龄分级的题目和定义：https://developer.apple.com/help/app-store-connect/reference/app-information/age-ratings-values-and-definitions
- [S40] 设置年龄分级（含 Override to Higher Age Rating）：https://developer.apple.com/help/app-store-connect/manage-app-information/set-an-app-age-rating
- [S41] Apple 开发者新闻，2025-07-24，新的年龄分级：https://developer.apple.com/news/?id=ks775ehf
- [S42] 年龄保证的开发者问答：https://developer.apple.com/support/age-assurance/
- [S43] Apple 开发者新闻，2026-02-24，巴西、澳大利亚、新加坡、犹他、路易斯安那的年龄要求：https://developer.apple.com/news/?id=f5zj08ey
- [S44] Apple 开发者新闻，2026-06-03，得州：https://developer.apple.com/news/?id=sg176nne
- [S62] Apple 开发者新闻，2024-12-02，年底假期的审核：https://developer.apple.com/news/?id=iwvebnw2 ；2023-12-05 的那篇：https://developer.apple.com/news/?id=uijoypq9
- [S63]（14a 用）内购的字段（显示名 2–30 个字符，描述不超过 45）：https://developer.apple.com/help/app-store-connect/reference/in-app-purchase-information
- [S64]（14a 用）截图规格：https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications ；名字、副标题：https://developer.apple.com/help/app-store-connect/reference/app-information/app-information ；宣传文本、描述、关键词：https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information ；Review Notes 最多 4,000 字节：https://developer.apple.com/help/app-store-connect/reference/app-review-information/

**拒审、过审和下架（多是开发者自述）**
- [S6] 论坛 819940，2026-03，占星类的标准拒信：https://developer.apple.com/forums/thread/819940
- [S7] 论坛 737999，2023-09 发帖，最后回复 2026-10：https://developer.apple.com/forums/thread/737999
- [S8] 论坛 848928，2026-09，MyDay Astro：https://developer.apple.com/forums/thread/848928
- [S11] Daring Fireball，2026-08-08：https://daringfireball.net/2026/08/retraction_app_store_rejection_of_the_week
- [S12] Terry Godier 的博客，2026-08-09：https://blog.terrygodier.com/2026/08/09/mea-culpa-dark-hours.html
- [S13] 论坛 812196，2026-01：https://developer.apple.com/forums/thread/812196
- [S14] 论坛 820628，2026-03：https://developer.apple.com/forums/thread/820628
- [S15] 论坛 820697，2026-03 到 04：https://developer.apple.com/forums/thread/820697
- [S16] 论坛 839418，2026-07，Kolly：https://developer.apple.com/forums/thread/839418
- [S17] 论坛 839958，2026-07：https://developer.apple.com/forums/thread/839958
- [S18] 论坛 843697，2026-08：https://developer.apple.com/forums/thread/843697
- [S19] Tarotdoxa 开发者的博客，2026-09-29：https://generussdesign.com/blog/building-an-app-with-ai/
- [S20] Card Ritual 开发者的 Substack，2026-11-01：https://savelledesign.substack.com/p/the-tarot-app-i-vibe-coded-launched
- [S21] 论坛 852875，2026-10，AstroCure：https://developer.apple.com/forums/thread/852875
- [S22] 论坛 855260，2026-11：https://developer.apple.com/forums/thread/855260
- [S23] 论坛 847985，2026，Mithaq：https://developer.apple.com/forums/thread/847985
- [S30] 论坛 815842、816140，2026-02，5.1.2(i)：https://developer.apple.com/forums/thread/815842 ，https://developer.apple.com/forums/thread/816140
- [S31] 论坛 821663，2026-04，App Review 的回复：https://developer.apple.com/forums/thread/821663
- [S35] 论坛 812849，2026-01：https://developer.apple.com/forums/thread/812849
- [S36] 论坛 841808，2026：https://developer.apple.com/forums/thread/841808
- [S37] TUAW，2026-11-02，转述 Wired：https://www.tuaw.com/2026/11/02/apple-removes-19-ai-apps-hiding-abusive-deepfake-tools

**商店里的同类**
- [S25] iTunes Search API，美区，比如：https://itunes.apple.com/search?term=tarot&country=us&entity=software&limit=200 （其余几个词只换 term）
- [S26] I Ching - AI Oracle：https://apps.apple.com/us/app/i-ching-ai-oracle/id6802163438
- [S27] Wayfinding: Readings & Rituals：https://apps.apple.com/us/app/wayfinding-readings-rituals/id6835780449
- [S28] Rora: Tarot that remembers：https://apps.apple.com/us/app/rora-tarot-that-remembers/id6758863035
- [S29] Letter to Burn：https://apps.apple.com/us/app/letter-to-burn-write-burn/id6790264066 ；Evenfade：https://apps.apple.com/us/app/evenfade-write-and-let-go/id6830871341 ；Burn & Release：https://apps.apple.com/us/app/burn-release/id6839545680 ；Dear Sky：https://apps.apple.com/us/app/dear-sky-write-let-go/id6831526164

**州法和联邦（官方网站上的原文，标了二手的除外）**
- [S45] 犹他 HB 498（2026）：https://le.utah.gov/Session/2026/bills/enrolled/HB0498.pdf
- [S46] 路易斯安那 HB 977（2026 年 Act 185）：https://legis.la.gov/legis/BillInfo.aspx?s=26RS&b=HB977&sbi=y
- [S47] 加州 AB 1043（2025 年第 675 章）：https://leginfo.legislature.ca.gov/faces/billTextClient.xhtml?bill_id=202520260AB1043 ；律所的解读：BakerHostetler，JD Supra，2025-11-26：https://www.jdsupra.com/legalnews/an-app-developer-s-guide-to-app-store-5003821/
- [S48] 伊利诺伊 Public Act 104-0054：https://www.ilga.gov/Legislation/PublicActs/PrinterFriendly/104-0054 ；状态：https://www.ilga.gov/ftp/legislation/104/BillStatus/HTML/10400HB1806.html
- [S49] 内华达 AB 406（2025）：https://archive.leg.state.nv.us/Session/83rd2025/Bills/AB/AB406_EN.pdf
- [S50] 犹他 HB 452（2025）：https://le.utah.gov/Session/2025/bills/enrolled/HB0452.pdf
- [S51] 加州 SB 243：https://leginfo.legislature.ca.gov/faces/billTextClient.xhtml?bill_id=202520260SB243
- [S52] 加州 AB 489：https://leginfo.legislature.ca.gov/faces/billTextClient.xhtml?bill_id=202520260AB489
- [S53] 纽约一般商业法第 47 条：https://www.nysenate.gov/legislation/laws/GBS/A47 ；州长办公室，2025-11-10：https://www.governor.ny.gov/news/governor-hochul-pens-letter-ai-companion-companies-notifying-them-safeguard-requirements-are
- [S54] 纽约 S9051-B：https://www.nysenate.gov/legislation/bills/2025/S9051 ；Holland & Knight，2026-11：https://www.hklaw.com/en/insights/publications/2026/11/new-york-enacts-ai-chatbot-safeguards-for-minors
- [S55] 得州 HB 149：https://capitol.texas.gov/tlodocs/89R/billtext/html/HB00149F.htm
- [S56] 田纳西 SB 1580：https://www.capitol.tn.gov/Bills/114/Bill/SB1580.pdf ；状态：https://wapp.capitol.tn.gov/apps/BillInfo/Default.aspx?BillNumber=HB1470&GA=114
- [S57] 佐治亚 SB 540：https://www.legis.ga.gov/legislation/73452
- [S58] 艾奥瓦 SF 2417（2026 年第 1068 章）：https://www.legis.iowa.gov/docs/publications/iactc/91.2/CH1068.pdf
- [S59] 夏威夷 SB 3001：https://data.capitol.hawaii.gov/sessions/session2026/Bills/SB3001_CD1_.HTM
- [S60] 二手汇总：Orrick，2026-04-29：https://www.orrick.com/en/Insights/2026/04/2026-State-Chatbot-Laws-Key-Provisions-and-Regulatory-Trends ；psychology.com，2026-09-12 更新：https://psychology.com/ce/guides/ai-therapy-laws-by-state/
- [S61] 纽约刑法 §165.35：https://www.nysenate.gov/legislation/laws/PEN/165.35
- [S65] 佛蒙特 Act 156（H.816）：https://legislature.vermont.gov/Documents/2026/Docs/ACTS/ACT156/ACT156%20As%20Enacted.pdf ；状态：https://legislature.vermont.gov/bill/status/2026/H.816
- [S66] 缅因 LD 2082（2025 年公法第 687 章）：https://legislature.maine.gov/legis/bills/display_ps.asp?LD=2082&snum=132 ；生效日，二手：缅因参议院，2026-07-29：https://www.mainesenate.org/sen-carney-announces-second-session-laws-taking-effect/
- [S67] 罗得岛 2026 年公法第 373–376 章：https://webserver.rilegislature.gov/PublicLaws/law26/law26373.htm （第 40.1-5.5 章，第 374 章同文）；https://webserver.rilegislature.gov/PublicLaws/law26/law26376.htm （第 6-64 章，第 375 章同文）
- [S68] 科罗拉多 HB 26-1195（2026 年第 358 章）：https://leg.colorado.gov/bills/hb26-1195
- [S69] 华盛顿 ESHB 2225（2026 年第 168 章）：https://lawfilesext.leg.wa.gov/biennium/2025-26/Pdf/Bills/Session%20Laws/House/2225-S.SL.pdf
- [S70] 俄勒冈 SB 1546（2026 年第 85 章）：https://www.oregonlegislature.gov/bills_laws/lawsstatutes/2026orLaw0085.pdf
- [S71] 康涅狄格 Public Act 26-15：https://www.cga.ct.gov/2026/ACT/PA/PDF/2026PA-00015-R00SB-00005-PA.PDF
- [S72] 科罗拉多 HB 26-1263（2026 年第 208 章）：https://leg.colorado.gov/bills/hb26-1263 ；总检察长的细则（4 CCR 904-6）：https://www.sos.state.co.us/CCR/eDocketDetails.do?trackingNum=2026-00360
- [S73] 爱达荷 S 1297（2026 年第 249 章）：https://legislature.idaho.gov/sessioninfo/2026/legislation/S1297/
- [S74] 内布拉斯加 LB 525：https://nebraskalegislature.gov/FloorDocs/109/PDF/Slip/LB525.pdf
- [S75] 没通过或不适用的：纽约 S9008-C（Y 部分）：https://legislation.nysenate.gov/pdf/bills/2025/S9008C ；纽约 S7263-A：https://www.nysenate.gov/legislation/bills/2025/S7263/amendment/A ；加州 SB 903：https://leginfo.legislature.ca.gov/faces/billStatusClient.xhtml?bill_id=202520260SB903 ；宾夕法尼亚，比如 SB 1090：https://www.palegis.us/legislation/bills/2025/sb1090 ；新泽西州议会：https://www.njleg.state.nj.us/
- [S76] 加州 SB 1119（2026 年第 190 章）：https://leginfo.legislature.ca.gov/faces/billTextClient.xhtml?bill_id=202520260SB1119
- [S77] 得州 SB 2420 原文：https://capitol.texas.gov/tlodocs/89R/billtext/html/SB02420F.htm ；最高法院 25A1390 号：https://www.supremecourt.gov/docket/docketfiles/html/public/25a1390.html
- [S78] 阿拉巴马 HB 161，二手：Hunton，2026-03-09：https://www.hunton.com/privacy-and-cybersecurity-law-blog/alabama-enacts-app-store-accountability-act-requiring-age-verification
- [S79] 科罗拉多 SB 26-051：https://leg.colorado.gov/bills/sb26-051
- [S80] FTC，2025-09-11：https://www.ftc.gov/news-events/news/press-releases/2025/09/ftc-launches-inquiry-ai-chatbots-acting-companions
- [S81] 纽约 S8682-A：https://www.nysenate.gov/legislation/bills/2025/S8682
