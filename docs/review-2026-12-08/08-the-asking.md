# "问"这一步的交互（讨论稿，2026-12-08）

要解决的问题：不能做成问卷，也不能让用户随口说两句就开工。

状态：2026-12-08 认同，尤其是"我们说，她认"。同一天做完了两件后续：
- 传统问答套路的研究，结论整理在 [10-the-old-rules.md](10-the-old-rules.md)。"断"有了固定骨架，模型只填两格。
- 网页原型，见 [11-the-web-prototype.md](11-the-web-prototype.md)。不用签筒："摇签"换成"拨天"（第 5 步）。

## 三条原则

1. **我们说，她认。** 算命先生不发问卷，他说"你身边是不是有个人……"，客人点头。所以选项写成"看见了什么"的陈述，她只用认出来，不用回答问题。
2. **每点一下，立刻回一句。** 问卷让人烦，是因为答案落进黑洞。这里每一次点选都马上得到一句回应，比如 "A hand above you, heavier than it should be."。这些回应是预写好的，不花钱。
3. **开工要有一个动作。** 说完之后，先把这件事复述成一句话让她确认，再拨天起签。复述是这件事被"封"住的时刻，拨天是她亲手起的签。这样就不会随口两句就开断。现在立誓的规矩也是这样："Never seal a transcript the user has not seen."

## 流程（约 60–90 秒，5 次操作）

| 步 | 屏 | 动作 | 拿到什么 |
| :--- | :--- | :--- | :--- |
| 1 | Choose a door | 点一下：Work / Love / Family / Myself | 领域 |
| 2 | Name the shadow | 点一张影子牌，立刻回一句 | 挡从哪来：小人、自己、时运 |
| 3 | Tell it | 按住朱砂印说，或者打字（网页原型只有打字）；影子牌留在屏上当锚点，句首替她起好（"The one above you…"） | 她的原话 |
| 4 | Is this the matter? | 守护尊把事复述成一句话，她点 "This is it" 或 "Not quite" | 一件被命名的事，也是这盏灯的名字 |
| 5 | Turn the sky | 拨一下星环。它转几圈，停在今晚的宿上；中间六道光自下而上亮起，就是这件事的签（64 支之一） | 开工 |
| 6 | The reading | "断"出现，免费 | 可截图分享的那一刻 |

## 每扇门后的影子牌（初稿）

| 门 | 影子 |
| :--- | :--- |
| Work | One above you / One beside you / The one within / No one. The season |
| Love | One who won't choose / One who left / One between you / The one within |
| Family | One who holds too tight / One who won't hear / The one within / The season |
| Myself | An old habit / A fear / A tired body / The season |

影子决定"断"走哪一类：
- above / beside / between → 小人；
- within / habit / fear → 心魔；
- season → 时运、冲。

研究之后，代码里分成四类：hand（小人）、self（心魔）、season（时运）、tie（牵绊：Love 的纠缠、Family 的旧结）。见 10。

## 边界情况

- **说得太少**（"work sucks"）：只追问一次，给三个能点的答案，比如 "Is it the man, or the place itself?"。追问不超过一次。
- **一次说了好几件**：复述时只封一件，其余的留给下一盏灯（"The rest can wait for another lamp."）。
- **点了两次 "Not quite"**：把复述句交给她自己改，就像现在改誓言一样。
- **危机内容**：原话发给模型之前，先在本地过 SafetyCheck；模型输出也带 `is_crisis`。命中任何一处，都切到求助页。
- **不想说话**：每一步都可以打字。
- **人名**：不存，服务器也不留原文日志。在"Tell it"那一屏写明这一点。

## 模型调用（每件事两次）

1. **复述**：输入领域、影子、原话；输出一句复述，以及"要不要追问"（要的话附带那一问和三个选项）。
2. **断**：
   - 输入：领域、影子、确认过的那句话、本命宿、守护尊、今日宿、签号（由日期、命盘和这件事算出来，保证同一件事求两次是同一支签）。
   - 输出：挡的名字、断语（2–3 句，口吻笃定）、松动的时间（绑在七晚点灯上）、破法、守护尊的一句话、`is_crisis`。
   - 研究之后改了（见 10）：这些大多由规则算出或预先写好。模型只填两格：挡名后面那几个词（取自她的原话），和一句关于她这件事的断语。另外，规则给出两个破法，模型按她话里的情绪挑一个。
   - 破法从四种改成六种：烧、封、解（替代"切"）、点灯、送、召。

## 它同时就是新的 onboarding

暖场 → 请护法（生日在这一步报，见 [09-the-opening.md](09-the-opening.md)） → "Bring me what weighs on you" → 问 → 断 → 化 → 第一盏灯（免费） → 第二晚到第七晚续灯。

代价：第一次付钱从"装好后第 3 分钟"挪到了"第二件事"。第七晚没松是免费收尾；松了就还愿，商店在还愿那一刻出现。没回来的人永远不会付钱，所以留到第 7 晚就是整门生意。网页验证要先看的，就是第二晚有多少人回来点灯。
