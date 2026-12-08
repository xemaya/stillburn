# 老规矩：把"断"做成固定骨架（2026-12-08）

研究的完整笔记（来源、原文、链接）在 [10a-research-notes.md](10a-research-notes.md)。这一篇只写定下来的规则，以及它们在代码里的位置。代码在 `web/js/rules.js`（规则）和 `web/js/copy.js`（文字），浏览器和服务器用的是同一份。

一句话：签、等级、挡名、断语、松动的晚上、破法、守护尊的话，几乎都由规则算出，或者预先写好。模型只填两格。

## 1. 用了哪几套老规矩

| 老规矩 | 出处 | 在 App 里做什么 | 代码 |
| :--- | :--- | :--- | :--- |
| 27 宿 | 《宿曜經》 | 本命宿（生日的农历月日）、今晚的宿 | `mansionOf`、`chartOf` |
| 三九秘宿（日类） | 《宿曜經》 | 今晚对她是哪一类夜：Return、Bloom、Ebb、Ease、Edge、Ripen、Break、Friend、Kin、Echo、Seed | `kindOf` |
| 甘露日、金刚峯日、罗刹日 | 《宿曜經》 | 特殊的夜：a Sweet-Dew night、a Diamond-Peak night、a still night | `specialNight` |
| 年月日加数起卦、体用生克 | 《梅花易數》 | 签号（64 支）、动爻、等级 | `castLot`、`gradeOf` |
| 签的栏目 | 关帝签、六十甲子签、浅草寺 | 签号、签名、等级、两行签诗 | `LOTS`、`GRADE_CLAUSES` |
| "我们说，她认" | 《江湖丛谈》的"簧"、《英耀篇》 | 影子牌，点了立刻回一句 | `SHADOWS`、`SHADOW_LINES` |
| 送穷、解冤结、收惊、点灯 | 《送窮文》、《楞严经》、《药师经》、庙方 | 六种破法 | `REMEDIES` |
| 日类宜忌 | 《宿曜經》 | 松动在哪一晚 | `loosenNight` |

## 2. 签：拨天起签

起法（梅花易数的"年月日加数"，书里本有"以字数起卦""加姓氏笔画"的先例）：

- 基数 = 年支序 + 农历月 + 农历日 + 本命宿序。年支序是封事那晚的农历年，子为 1，亥为 12；本命宿序按经文顺序，昴为 1。
- 事数 = 确认过的那句话的词数 ÷ 12 的余数，余 0 作 12。
- 上卦 = 基数 ÷ 8 的余数；下卦 = (基数 + 事数) ÷ 8 的余数。余 0 作坤。
- 动爻 = (基数 + 事数) ÷ 6 的余数，余 0 作第六爻。
- 日期用封事的那一晚，凌晨 4 点前算前一晚。所以同一件事同一晚问两次，得的是同一支签，合"一事一签"。

等级看体用。动爻在下卦（1–3 爻），下卦为用、上卦为体；动爻在上卦，反过来。五等都不是凶签，每一等都配破法和灯：

| 体用 | 等级 | 签面上那句 |
| :--- | :--- | :--- |
| 用生体 | A Helping Wind | Help is near. Something is moving on your side. |
| 比和 | Even Ground | Neither side has the upper hand yet. |
| 体克用 | Your Hand on It | Slow, but it is in your hands. |
| 体生用 | Light Drawn Off | Something is drawing off your light. |
| 用克体 | A Tight Knot | It presses hardest now. This is as tight as it gets. |

研究里的例子：丙午年农历十月二十，本命宿序 3，事数 5。上卦坤，下卦巽，第三爻动，得"升"。巽木为用，坤土为体，用克体。结果是 Lot 46 · Rising · A Tight Knot。这一条写进了测试（`server/test/rules.test.js`）。

64 支签面是自己写的，一卦一签，每支一个英文名和两行诗。只取卦象的意象（天、地、山、泽、水、火、风、雷、树、鸟），不用人名典故，不写凶话。例如：

> Lot 46 · Rising
> A tree grows up through the earth, one ring a year.
> Slow rising is still rising.

不用庙里现成的百签。那里 18%–30% 是下签，照搬过来就成了"先给凶签，再卖化解"。

## 3. "断"的骨架

| 格 | 谁定 | 网页原型里 |
| :--- | :--- | :--- |
| 签号、签名、签诗 | 规则加预写 | `castLot`、`LOTS` |
| 等级那一句 | 预写 | 5 句 |
| 挡的名字 | 规则按门、影子、等级选主名；模型在后面补几个词 | 如 "the Hidden Hand on your project"。补的词必须出自她的原话，以介词开头，2–5 个词 |
| 断语一：这是什么 | 预写，每种挡一句 | 15 句。研究建议按签和门写 64 × 4 句，先用 15 句试 |
| 断语二：为什么偏偏是今晚 | 规则，按她来的那晚的日类 | 11 句。研究建议再按影子分 3 类，共 33 句 |
| 断语三：她的这件事 | 模型，一句，不超过 25 个词 | 从她的原话里取一样具体的东西当意象，直说这件事让她付出了什么、又不说明她什么。是断，不是安慰。主语只能是她、挡、灯、守护尊；不写别人怎么想、会怎样 |
| 特殊的夜 | 规则 | 金刚峯夜、甘露夜各加一句；静夜只点灯 |
| 松动在哪一晚 | 规则 | 见第 6 节 |
| 破法 | 规则给两个候选，模型按情绪挑一个 | 怒 → 烧，惊或恐 → 召，思或忧 → 解，悲 → 点灯 |
| 守护尊的话 | 预写 | 每位一句，空出来的是挡的名字。研究建议 8 位 × 6 种破法 = 48 句，先用 8 句 |
| 危机 | 本地检查加模型的 `is_crisis` | 任一处命中就转求助页 |

模型不过关（有汉字、有禁词、替别人预言、补的词格式不对），或者超时、超额，就只用预写的部分。这时"断"少一句，其余照常。

## 4. 挡的名字

| 门 | 影子 | 挡 | 来源 |
| :--- | :--- | :--- | :--- |
| Work | One above you | the Hidden Hand | 小人 |
| Work | One beside you | Two Tigers, One Bowl | 二虎争食（《江湖丛谈》） |
| Work | The one within | a Knot Within | 心结 |
| Work | No one. The season | a Crossed Year | 冲太岁 |
| Love | One who won't choose | the Lingering | 留连（小六壬） |
| Love | One who left | the Hollow | 空亡（小六壬） |
| Love | One between you | the Red Mouth | 赤口（小六壬） |
| Love | The one within | a Lone Star | 孤辰 |
| Family | One who holds too tight | a Heavy Hope | 我写的 |
| Family | One who won't hear | the Hollow | 空亡 |
| Family | The one within | an Old Knot | 冤结 |
| Family | The season | a Crossed Year | 冲太岁 |
| Myself | An old habit | the Overstayed Guest | 送穷。研究的原名是 a Poverty Ghost，改成不吓人的说法 |
| Myself | A fear | a Startled Soul | 失魂（收惊） |
| Myself | A tired body | a Lamp Low on Oil | 我写的 |
| Myself | The season | a Low Tide | 我写的 |

小人一类的影子遇上 Light Drawn Off（体生用），挡改叫 One Who Drinks Your Light。

## 5. 六种破法

| 破法 | 英文 | 传统依据 | 网页原型里的手势 |
| :--- | :--- | :--- | :--- |
| 烧 | Burn | 送穷烧车船；补运焚替身 | 按住她那句话，字从下往上烧成余烬；松手就停，不会复原 |
| 封 | Seal | 祭白虎封口；安太岁 | 按住守护尊的印，盖到那句话上 |
| 解 | Untie | 《楞严经》"若欲除結，當於結心"；解冤结 | 一团光结，按住结心，它松成一条线 |
| 点灯 | Lamp | 光明灯；七星灯七夜 | 碰一下灯芯 |
| 送 | Send-off | 《送窮文》：备车船干粮，以礼送走，"去故就新" | 把那句话往上一推，它飘走 |
| 召 | Call back | 收惊、招魂："魂兮歸來" | 四散的光点，按住中心，它们回来 |

原来的"切"改成了"解"。查到的经典只写"解结"，"斩、剪"只见于斩桃花这类现代做法，而且多冲着别人。

每个影子有两个候选破法（`SHADOWS`）。最后用哪个，按这个顺序定：

1. 静夜（命、胎之夜，或罗刹夜）只点灯。
2. 暖场时她取的东西（灯 → 点灯，钥匙 → 封，红线 → 解，纸 → 烧）如果在候选里，就用它。这时守护尊说 "You took the thread before you knew why."，伏笔兑现。
3. 否则用模型按情绪挑的那个。
4. 模型没给，就用第一个候选。

## 6. 松动在哪一晚

封事那晚是第一晚。在第二到第七晚里，找第一个"主日类"的晚上；没有，就找"备日类"。

| 影子的类 | 主 | 备 | 依据 |
| :--- | :--- | :--- | :--- |
| hand（小人） | Break（坏） | Ease（安） | "壞日，又宜壓鎮降伏怨讎" |
| self（心魔） | Ripen（成） | Bloom（荣） | "成日，修學問道" |
| season（时运、冲） | Bloom（荣） | Friend（友） | 研究按字义选的 |
| tie（牵绊） | Ease（安） | Kin（亲） | 我加的一类：Love 的纠缠、Family 的旧结 |

连续六晚只会漏掉九类中连续的三类，而每对主、备在九类里至少隔三位，所以总能找到。代码里还留了两层后备（Echo 夜，再不行就第七晚），实际用不到。

"断"里这样说："It gives on the fifth night, a Break night. Keep the lamp to the seventh, then return the vow."

## 7. 不学的

- **两头堵（连环朵）。** 一句话怎么解都圆，靠含糊。我们的暖场是先看见她做了什么，再说对应的那一句。
- **扣瓜、头道杵到绝后杵。** 先吓人，再一回回加钱。"断"里没有"不做会怎样"，"断"和付费页之间不放任何吓人的话。
- **说她被咒了。** 不说诅咒、血光之灾、前世债、冤亲债主。挡是一股力量，不是咒。
- **替别人下结论。** 不说"他会回来""你们会成"，也不用"克"。断语的主语只能是她、挡、灯、守护尊。
- **借佛口预言。** 佛教自己戒占卜（《遗教经》）。所以守护尊只护不断："断"出自旧书和规则，守护尊那一句只给陪伴和保护。
- **卖"有力量"的东西，冒用寺庙名号。** 不说"黄大仙签""浅草寺签"，只说照老规矩。
- **疾病、官司、生育。** 不答。

## 8. 第七晚：免费收尾（2026-12-08 定）

研究最担心的一处：第七晚"没松，就再买一盏灯"。它和"头道杵、二道杵"是同一个结构：先免费见一次效果，不灵就卖下一回。

**定了：第七晚没松，就免费收尾，不卖续灯。** 第七晚问 "Seventh night. Has it given?"：

- 答 "It has"：明晚来还愿（还没做）。商店在还愿那一刻出现，还愿本身不收钱。
- 答 "Not yet"：给一个不花钱的收尾："Then tie it here, and leave it with me. Nothing more is owed." 这学的是浅草寺把凶签结在寺里。这一刻不出现商店，也不提再点一盏。

这句原来以 "tonight" 结尾，已经去掉，免得读成"今晚不欠，以后还欠"。

研究里"续灯怎么卖"的三条建议（她自己提出、同一件事不加价、最多续一次）因此用不上了。以后她自己再带一件事来，照常是一盏新灯。

## 9. 研究里有、这次没做的

- 两人的关系：宿曜的六对关系。只讲星之间水往哪边流，不说该走该留；对方的生日用完即删。
- 小六壬作签背的一层性情（Lingering、Swift Joy、Red Mouth、the Hollow），不决定等级。
- 签背面的小故事：典故讲成一两句，点开才看得到。
- 天乙贵人、驿马、华盖这类神煞。古人自己也看轻它们，只能作点缀。
