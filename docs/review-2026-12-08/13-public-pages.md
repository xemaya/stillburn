# 官网上要挂的公开文件（2026-12-09）

上线前要放到官网上的四份文件，做成网页原型里的静态页，英文：

| 文件 | 地址 | 是什么 |
| :--- | :--- | :--- |
| `web/privacy.html` | `/privacy.html` | 隐私政策 |
| `web/health-data.html` | `/health-data.html` | 消费者健康数据隐私声明（华盛顿 MHMDA） |
| `web/terms.html` | `/terms.html` | 使用条款 |
| `web/crisis.html` | `/crisis.html` | 危机协议，`#now` 是热线列表 |

样式在 `web/css/pages.css`。用的是 app 里求助页那种"生宣纸"的底，松烟墨字，朱砂只做小印和链接下划线。没有脚本，375 宽的手机上读起来没问题。字体从 `/assets/fonts/` 读（服务器从 iOS 资源目录发），读不到就退回系统字体。以后如果官网单独托管，要把三个字体文件一起拷过去（都是 OFL，可以带）。

所有要用户定的地方都用醒目的占位 `[[…]]`，页面上显示成红色虚线框。四页的 `<head>` 里都有 `noindex`，占位填完、正式发布时去掉。查剩下的占位：

```bash
grep -o '\[\[[^]]*\]\]' web/*.html | sort | uniq -c
```

## 1. 每份文件依据什么

| 文件 | 依据 | 页面上对应的部分 |
| :--- | :--- | :--- |
| 隐私政策 | 审核指南 5.1.1(i)：App Store Connect 里必须填一个托管的隐私政策网址，App 里也要能打开 | 整页 |
| | 审核指南 5.1.2(i)：发给第三方 AI 之前要明说，并取得明确同意 | §03 What goes to the AI |
| | GDPR / UK GDPR 第 13 条（告知义务）、第 9 条（健康类特殊数据要明示同意）、第 27 条（境外公司的当地代表） | §01、§05、§07、§09 |
| | 美国各州隐私法（CCPA 等）。Stillburn 多半够不上门槛，但按最严的写：不卖、不共享、认 GPC | §06、§09 |
| | doc 04 §6 第 4、9、10、14 条 | |
| 健康数据声明 | 华盛顿 My Health My Data Act，RCW 19.373.020(1)(a)：单独一份声明，写五样：收什么和为什么、从哪来、共享什么、给了哪些第三方和关联方、怎么行使权利 | §01–§03、§05–§06 |
| | RCW 19.373.020(1)(b)：官网首页要有一个醒目的链接。州检察长的 FAQ 还说，这个链接要单独，声明里不能写法律要求以外的东西，所以这页只写这些，页脚也不放热线 | 见第 8 节第 5 条 |
| | RCW 19.373.040：确认和查看（附第三方名单和联系方式）、撤回同意、删除（含备份，通知处理方）；45 天答复，最多再延 45 天；一年两次免费；能上诉，上诉也是 45 天，驳回时告诉她可以向州检察长投诉 | §05、§06 |
| | 内华达、康涅狄格有类似的法；内华达还要写"是否允许第三方跨站收集"、生效日期、改动怎么通知 | §03 末段、§07 |
| | doc 04 §6 第 15 条 | |
| 使用条款 | 纽约刑法 §165.35：收费算命是轻罪，"仅供娱乐"可以豁免，所以写 for reflection and entertainment，并写不预测 | §02 |
| | 伊利诺伊、内华达禁止 AI 提供心理治疗：写明不是医疗、不是治疗或咨询，不能告诉你哪里出了问题、怎么治 | §02 |
| | 18 岁以上（doc 04 §5、§6 第 16 条） | §04 |
| | 审核指南 3.1.1：消耗型内购；退款走 Apple；Apple 标准 EULA，Apple 是第三方受益人 | §07、§14 |
| 危机协议 | 加州 SB 243，商业与职业法典 §22602(b)(1)：有防止产出自杀、自伤内容的协议，她表达自杀意念时转介危机热线或危机短信线；(b)(2)：在官网公开这份协议 | 整页 |
| | §22602(a)：一般人会误以为在跟真人说话时，要明确告知是 AI | §01 |
| | §22603：2027-07-01 起每年向加州自杀预防办公室报告：上一年转介的次数、识别和应对的协议、不让 AI 回应自杀话题的协议；不含任何身份信息；"用循证方法衡量自杀意念" | §07 |
| | §22604：要告知"陪伴型聊天机器人可能不适合部分未成年人"，而且要写在 App 或浏览器里 | §01（App 里也要有，见第 8 节第 4 条） |
| | §22605：个人可以起诉，每次违规至少 1,000 美元 | |
| | 纽约《一般商业法》第 47 条 §1701：AI 陪伴必须有识别自杀意念和自伤表达、并转介 988、危机短信线等的协议 | §02、§03 |
| | 同上 §1702：每次互动开始时（一天最多一次），以及连续互动每三小时，明确告知"你不是在跟人说话" | §01（App 里要做，见第 8 节第 3 条） |
| | 同上 §1703：州检察长可以按每天最高 15,000 美元罚 | |
| | doc 04 §3 讲自伤那一行，§6 第 11、16 条 | |

纽约第 47 条没有要求在官网公开协议，公开是加州的要求；纽约要的是协议本身和"不是人"的告知。

法条原文都在 2026-12-09 从官方网站读过：SB 243 读的是 leginfo.legislature.ca.gov 上的 chaptered 版本，纽约读的是 nysenate.gov 上的 GBS §1700–1703 和 §1800–1805，华盛顿读的是 app.leg.wa.gov 上的 RCW 19.373，以及州检察长网站上的 MHMDA FAQ。

## 2. 页面上的话对应哪段代码

页面是照代码写的。下面这些代码改了，要回来改页面：

| 页面上说的 | 代码 |
| :--- | :--- |
| 生日只在手机上；只把本命宿和守护尊发给服务器 | `web/js/opening.js` 的 `birth`，`main.js` 的 `api.profile`，`rules.js` 的 `chartOf` |
| 手机上存什么、灯一收就删、只留哪天点的和怎么收的 | `web/js/api.js` 的 `local`，`lamp.js` 的 `firstLamp`、`archive` |
| 对方的生日只用一次，不发也不存 | `web/js/asking.js` 的 `theirStar` |
| 夜里交给灯的话只在手机上查危机词，不发不存 | `web/js/lamp.js` 的 `giveToLamp` |
| 发给 AI 的内容；每件事最多复述 3 次、断 1 次；夜里不调模型 | `server/src/oracle.js` 的 `restate`、`reading`，`app.js` 的 `MATTER_LIMITS` |
| AI 拿不到账号、本命宿、生日、IP | `server/src/llm.js`：请求里没有 `user` 字段，由服务器发出 |
| 服务器存什么 | `server/src/store.js` 的表，`app.js` 的 `EVENTS` 白名单 |
| 日志只记请求、结果、耗时；模型只记任务、模型名、结果、时间、token | `app.js` 的 `handle`，`llm.js` 的 `say` |
| IP 只在内存里限流，不进数据库 | `app.js` 的 `Window`、`clientIp` |
| 危机词：手机先查，服务器再查，模型的 `is_crisis` 也算 | `web/js/safety.js`；`asking.js`、`lamp.js`、`main.js`；`app.js` 的 `/api/restate`、`/api/reading`；`oracle.js` |
| 危机时只记"在哪一步弹的求助页"，不记话；一次只记一条 | `app.js` 的 `EVENTS.crisis: ['where']`。手机抓到的由 `main.js`、`lamp.js` 记（`phone`），服务器的词表或模型抓到的由 `app.js` 记（`restate-server`、`restate-model`、`reading-server`、`reading-model`） |
| 模型输出的检查（长度、禁词、不替别人预言），不过关用预写的 | `oracle.js` 的 `checkLine`、`checkFocus`、`checkProbe` |

## 3. 占位清单（要用户定的）

| 占位 | 出现在 | 要定什么 | 建议 |
| :--- | :--- | :--- | :--- |
| `[[Company legal name]]`、`[[Company address]]` | 四页 | 运营主体和地址 | doc 04 §5 提过新加坡主体，还没定 |
| `[[Contact email]]` | 四页 | 隐私和安全的联系邮箱 | 用产品域名下的专用邮箱，不用个人邮箱 |
| `[[Effective date]]` | 四页 | 生效日期 | 上线那天；以后每改一版，版本号加一 |
| `[[AI provider]]` | 隐私、健康数据 | 第三方 AI 提供方 | 正式的商用账号；签数据处理协议（DPA），选零数据保留；不用现在的测试通道 |
| `[[AI provider region]]` | 隐私 | 提供方在哪里处理请求 | |
| `[[AI provider retention]]` | 隐私 | 提供方留不留输入输出、留多久、拿不拿去训练 | 写成一句话，例如"不用于训练，处理完即删" |
| `[[Hosting provider]]`、`[[Hosting region]]` | 隐私、健康数据 | 服务器托管在哪家、哪个地区 | |
| `[[Hosting log retention]]` | 隐私 | 托管方的访问日志（含 IP）留多久 | |
| `[[Backup retention]]` | 隐私 | 数据库备份留多久 | MHMDA 要求删除也覆盖备份，这个期限要写得出来 |
| `[[Transfer mechanism]]` | 隐私 | 英国、欧盟的数据出境用什么机制 | 英国用 IDTA 或英国附录，欧盟用标准合同条款（SCC） |
| `[[UK / EU representative]]` | 隐私 | 英国、欧盟的当地代表 | 只有首发包括英国或爱尔兰、而公司在那里没有机构时才需要；不上这些区就删掉这句 |
| `[[Where consent is withdrawn in the app]]` | 隐私、健康数据 | App 里撤回 AI 同意的入口在哪 | 等 A 的同意页定了再填 |
| `[[How an account is identified]]` | 隐私、健康数据 | 账号没有名字和邮箱，她发邮件提请求时怎么认出是哪个账号 | 在 App 里显示一个可复制的账号码；或者只开放 App 内操作，邮件只答疑 |
| `[[Governing law]]` | 条款 | 适用法律 | 跟公司主体一起定 |
| `[[Crisis list reviewer]]` | 危机协议 | 谁来审危机词表、求助页和这份协议 | 有危机干预或临床背景的人（doc 04 §3 说"由专人审核"） |
| `[[Review cadence]]` | 危机协议 | 多久复核一次 | 每季度一次，每次发版前再核一遍热线 |

另外两件不是占位、但要用户确认的：
- **答复时限。** 隐私页写"一个月内答复"（GDPR 的时限），健康数据页写 45 天（MHMDA 的时限）。这是运营上的承诺。
- **条款 §11 的责任上限**写的是"过去 12 个月里她买灯花的钱"。要不要再加一个最低金额，看律师意见。

## 4. 页面上写了、要等别人做完才成立的话

这些话现在写在页面上，是按上线时应有的样子写的。**正式发布前要逐条核对**，没做到就改页面或者先别发。

| # | 页面上的话 | 在哪 | 要什么 | 谁 |
| :--- | :--- | :--- | :--- | :--- |
| 1 | 发给 AI 之前先问她，点名提供方；她不同意，App 照样能用，那几句改用预写的 | 隐私 §03，健康数据 §04 | 同意页；不同意时走预写句（服务器里已经有 `useModel = false` 这条路） | A |
| 2 | **Erase everything** 一次删掉服务器上的全部数据和手机上的全部数据 | 隐私 §09，健康数据 §05，条款 §06、§12 | 删账号。注意 `events` 和 `usage` 两张表没有外键级联（`user_id` 没有 `REFERENCES users`），要显式删；A 新加的同意表和交易表也要删 | A |
| 3 | 服务器存同意的版本和日期；存每笔内购的 Apple 交易号、商品、日期 | 隐私 §04 | 同意记录、内购账本。同意页上的版本号要跟隐私页的 "Version 1" 对上 | A |
| 4 | 没点的灯跟着账号；Apple 不恢复消耗型内购，所以抹掉或丢了手机上的钥匙，没点的灯就没了；Apple 退款后没点的灯可能被收回 | 条款 §06、§07，隐私 §09 | 内购账本。要是 A 把会话钥匙存进 Keychain（重装还在）或者加了 Sign in with Apple，这几句要改；抹掉之前 App 里最好提醒一句 | A |
| 5 | AI 第一次用之前告诉她，之后每晚用到 AI 时开头再说一次 | 危机协议 §01 | 纽约 §1702 要求每次互动开始时告知（一天最多一次）。只在同意页说一次不够 | A |
| 6 | 陪伴型 AI 可能不适合部分未成年人 | 危机协议 §01 | SB 243 §22604 要求写在 App 或浏览器里，光写在官网不够 | A |
| 7 | 求助页按手机所在国家给热线和急救号 | 危机协议 §05 | 现在 `copy.js` 的 `CRISIS` 只有美国和英国，见第 6、8 节 | 主 session 指派 |
| 8 | 每次改词表或改模型指令，发版前都过一遍测试集 | 危机协议 §06 | 评测集 | B |
| 9 | 手机和服务器之间全程加密 | 隐私 §11 | 上 HTTPS，设 `COOKIE_SECURE=1`（doc 11 §6） | 部署 |
| 10 | 只给 18 岁以上的人用 | 条款 §04，隐私 §10 | 出生年份现在能选到 13 岁（`opening.js` 的 `birth`：`getFullYear() - 13`）；纽约的年龄核验另见第 7 节第 1 条 | A |

**12-10 合并后**（A、B 的分支都合进了 `move-star`）：

- **1、3、6、10 成立。**
  - 同意页点名提供方；她不同意，就用预写句。
  - 服务器存同意的告知版本（`AI_NOTICE.version`，现在是 `ai-2026-12-09`）和日期，也存每笔购买的交易号、商品、日期。
  - "may not suit some minors" 这句在 App 里。
  - 出生年份最晚只能选到满 18 岁的那一年。
  - 第 3 条说的"版本号对上"，其实是两样东西：隐私页的 Version 1 是政策本身的版本；同意记录存的是告知页的版本。隐私页 §04 写的就是 "Which version of the AI notice you agreed to"，不用改。
- **2 成立。** 删号时，`store.js` 把 `events`、`usage`、`consents`、`purchases` 都显式删了。
- **4 成立。** 退款只收回还没点的灯。Erase everything 的第二屏写明，买了没点的灯会跟着没了。
- **5 只成立一半。** 她每次写一件事，输入框下都有一句说是 AI 在读（纽约 §1702）。每晚不调模型，所以夜里没加。夜里第一屏要不要也说一句，等你定；不加的话，D 的审核备注里要删掉这句。
- **7 成立。** 见第 6 节第 1 条。
- **8 成立。** 评测集在 `server/eval/`，不调模型的那部分跟着单元测试一起跑。
- **9 没做。** 要上 HTTPS。
- **撤回同意的入口有了。** 就是 Privacy & help 里的 "Keep my words here from now on"。占位 `[[Where consent is withdrawn in the app]]` 已经填上。

## 5. 热线核实表

2026-12-09 逐条去各服务自己的网站（加上政府网站）核对。"页上"一列是 `crisis.html` 有没有列。

| 国家 | 服务 | 号码、方式 | 官方出处 | 核实日期 | 页上 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| 美国 | 988 Suicide & Crisis Lifeline | 打 988、发短信到 988、网上聊天 chat.988lifeline.org；全天候，免费，保密 | https://988lifeline.org/get-help/ ，SAMHSA https://www.samhsa.gov/mental-health/988 | 2026-12-09 | 是 |
| 美国 | Crisis Text Line | 发 HOME 到 741741；全天候，免费，保密 | https://www.crisistextline.org/ | 2026-12-09 | 是 |
| 美国 | 急救 | 911 | SAMHSA 988 FAQ "How is 988 different from 911?" https://www.samhsa.gov/mental-health/988/faqs | 2026-12-09 | 是 |
| 英国 | Samaritans | 打 116 123；任何电话都免费，随时可打；英国和爱尔兰同号 | https://www.samaritans.org/how-we-can-help/contact-samaritan/ | 2026-12-09 | 是 |
| 英国 | Shout | 发 SHOUT 到 85258；全天候，免费，保密 | https://giveusashout.org/get-help/ | 2026-12-09 | 是 |
| 英国 | 急救；NHS 111 | 999；英格兰打 111 选心理健康 | https://www.nhs.uk/nhs-services/mental-health-services/where-to-get-urgent-help-for-mental-health/ | 2026-12-09 | 999 是，111 否 |
| 加拿大 | 9-8-8 Suicide Crisis Helpline | 打或发短信 988；全天候 | https://988.ca/ | 2026-12-09 | 是 |
| 加拿大 | 急救 | 911（988.ca："If your safety is at risk, call 9-1-1 right away"） | https://988.ca/ | 2026-12-09 | 是 |
| 澳大利亚 | Lifeline | 打 13 11 14；短信 0477 13 11 14；网上聊天 | https://www.lifeline.org.au/ | 2026-12-09 | 电话、短信是 |
| 澳大利亚 | Beyond Blue | 1300 22 4636；全天候简短咨询 | https://www.beyondblue.org.au/ | 2026-12-09 | 否（危机线用 Lifeline） |
| 澳大利亚 | 急救 | 000（Lifeline："If life is in danger, call Triple Zero (000)"） | https://www.lifeline.org.au/ | 2026-12-09 | 是 |
| 爱尔兰 | Samaritans | 116 123，随时可打 | HSE https://www2.hse.ie/mental-health/services-support/supports-services/ | 2026-12-09 | 是 |
| 爱尔兰 | Text About It（50808） | 发 TALK 到 50808；全天候，免费 | https://www.textaboutit.ie/ | 2026-12-09 | 是 |
| 爱尔兰 | 急救 | 112 或 999（textaboutit.ie："In an emergency always call 999 or 112"） | https://www.textaboutit.ie/ | 2026-12-09 | 是 |
| 新西兰 | 1737 | 打或发短信 1737；全天候，免费，保密 | https://1737.org.nz/ | 2026-12-09 | 是 |
| 新西兰 | 急救 | 111（1737.org.nz："please call 111"） | https://1737.org.nz/ | 2026-12-09 | 是 |
| 新西兰 | Lifeline Aotearoa | 0800 543 354；短信 HELP（4357） | https://www.lifeline.org.nz/ | 2026-12-09 | 否 |
| 其他国家 | Find A Helpline | 各国免费热线目录 | https://findahelpline.com/ | 2026-12-09 | 是 |

## 6. 核实中发现的问题

1. **App 里的求助页只列了美国和英国**（`web/js/copy.js` 的 `CRISIS`，`lamp.js` 的 `crisis()`）：
   - 988 只标了 US，加拿大也是 988（打电话、发短信都行）。
   - 116 123 只标了 UK，爱尔兰也是这个号。
   - 没有加拿大、澳大利亚、爱尔兰、新西兰，也没有 000、112、111。`danger` 那句只写了 911 和 999。
   - 首发要是包括这几个国家，这是上架阻断项（doc 04 §6 第 6 条）。
   - **12-10 已改。**
     - 求助页按手机所在的国家给线（`web/js/where.js`）：先看时区；时区说不清，再看语言。
     - 美国、英国、加拿大、澳大利亚、爱尔兰、新西兰各有自己的热线和急救号，急救号能直接点着拨。
     - 别的国家给 Find A Helpline，再加一句"打当地急救号"。
     - 页底有一行链到 `/crisis.html`，手机把她放错了地方也找得到。
     - iOS 上线时改用 App Store 的国家。
2. **短信链接的写法。** `lamp.js` 用的是 `sms:741741&body=HOME`，只有 iOS 认。官方网站用 `sms:741741?&body=HOME`，iOS 和 Android 都认。85258 同理（Shout 的网站用 `sms://85258?&body=SHOUT`）。**12-10 已改**：都改成 `?&body=`，见 `copy.js` 的 `CRISIS.lines`。
3. **爱尔兰 50808 的关键词不一致。** HSE 的目录写 "HELLO to 50808"，服务自己的网站写 "Text TALK to 50808"。页面用 TALK。
4. **Crisis Text Line 的网站写着 "CA: Text 686868"。** 那是 Kids Help Phone，主要服务年轻人。Stillburn 只给 18 岁以上，加拿大用 988，没列 686868。
5. **澳大利亚 Lifeline 的短信线**，网站没写是不是 24 小时；电话 13 11 14 是。
6. **988 的网站上找不到 "call 911" 的原话**，911 的出处用的是 SAMHSA 的 988 FAQ。911.gov 和 FCC 的网站拒绝了自动抓取。

## 7. 顺带发现的合规问题（不在这次的范围里，给主 session 和 A、B、D）

1. **纽约《一般商业法》第 48 条，2027-01-01 生效。** 给纽约用户提供"不安全的 AI 陪伴功能"之前，运营方必须用合理的年龄核验方法确认对方不是未成年人。**自报成年不算**：自报只有在对方自报未成年时才能采信。至少要给两种核验方法，其中一种不依赖政府证件，或者能对运营方保持匿名（§1804）。"不安全的功能"列了十二种（§1800(8)），其中有：输出让人以为 AI 是有情感的角色；以权威或某种关系自居；主动问情绪；用到 12 小时以前或上一次会话里她说过的个人的事。守护尊是"守护者"，跨七晚延续，很可能落进去。A 现在的 18+ 只靠出生年份，在纽约可能不够。要 D 评估，主 session 定怎么做（比如首发不上纽约，或者接 Apple 的年龄区间接口）。
2. **SB 243 §22603(d) 要求"用循证方法衡量自杀意念"。** 现在是关键词表加模型判断。B 的评测集最好对照一个有出处的方法（比如参照 C-SSRS 的分级）来建，年报里能说得出依据。
3. **危机事件挂在账号上。** `events` 表里的 `crisis` 事件带 `user_id`，按 MHMDA 这是消费者健康数据。两个办法：同意页里把这一条也写进去；或者（建议）改成不挂账号的每日计数，年报只要总数。改了以后，隐私页 §04、健康数据页 §01、危机协议 §08 都要跟着改。
4. **`emotion` 字段要了没用。** 模型在 reading 里返回 `emotion`，服务器转给手机，网页端没有任何地方用它。按数据最小化，建议从 `oracle.js` 的 schema 里去掉（这一格本来就是让模型借感受选破法，提示词里留着"按感受选"就够）。去掉以后，健康数据页 §01 的 "The feeling in it" 一行可以删。
5. **官网首页的链接。** MHMDA 要求首页有一个单独、醒目的链接指向健康数据声明。现在还没有官网首页（`/` 是邀请门）。
6. **不活跃账号的删除期。** 服务器上的数据现在一直留到她自己删。GDPR 的存储限制原则建议定一个期限（比如 24 个月没来就删），要改代码，也要改隐私页 §08。
7. **交易记录。** 页面写的是抹掉时连交易记录一起删。Apple 是记录卖方，财务报表来自 Apple，一般用不着按人留交易号；会计要是要求保留，隐私页 §04、§08 要改。
8. **iOS 版。** 页面按网页原型加服务器写。iOS 版要是带语音、提醒、RevenueCat 或 TikTok 归因（doc 04 §5），隐私页要补，App Store 的隐私标签也要对上。

## 8. 要接进 App 的地方（别人改，这里只写怎么接）

1. **同意页（A）。** 链接 `/privacy.html` 和 `/terms.html`。要单独讲健康数据时链接 `/health-data.html`。同意记录里存的版本号，跟页面上的 Version 对上。
2. **求助页按国家给热线**（`web/js/copy.js` 的 `CRISIS`，`web/js/lamp.js` 的 `crisis()`）：
   - 判断国家：iOS 用 App Store 的 storefront（`await Storefront.current`，它的 `countryCode` 是三个字母，如 `USA`、`GBR`），拿不到就用系统地区；网页用 `navigator.language` 的地区部分（`en-GB` 取 `GB`）。都拿不到就按美国给，并且每个国家下面都加一条 "Other countries"，指向 `https://findahelpline.com/` 或 `/crisis.html#now`。
   - 数据结构：把每条热线的链接放进 `CRISIS`，删掉 `lamp.js` 里按文案查链接的那张表。现在文案和链接分两处写，改了文案链接就断了。例如：

     ```js
     export const CRISIS = {
       title: "You don't have to carry this alone tonight.",
       body: 'What you wrote sounds heavier than a lamp can hold. Please reach someone now. They are there all night.',
       back: "I'm safe. Take me back.",
       byCountry: {
         US: { lines: [['Call or text 988', 'tel:988'], ['Text HOME to 741741', 'sms:741741?&body=HOME']], danger: 'If you are in danger right now, call 911.' },
         CA: { lines: [['Call or text 988', 'tel:988']], danger: 'If you are in danger right now, call 911.' },
         GB: { lines: [['Call Samaritans on 116 123', 'tel:116123'], ['Text SHOUT to 85258', 'sms:85258?&body=SHOUT']], danger: 'If you are in danger right now, call 999.' },
         IE: { lines: [['Call Samaritans on 116 123', 'tel:116123'], ['Text TALK to 50808', 'sms:50808?&body=TALK']], danger: 'If you are in danger right now, call 112 or 999.' },
         AU: { lines: [['Call Lifeline on 13 11 14', 'tel:131114'], ['Text 0477 13 11 14', 'sms:0477131114']], danger: 'If you are in danger right now, call 000.' },
         NZ: { lines: [['Call or text 1737', 'tel:1737']], danger: 'If you are in danger right now, call 111.' },
       },
       elsewhere: ['Other countries', 'https://findahelpline.com/'],
     };
     ```

   - 号码一改，`web/crisis.html` 要同步，两边都写上核实日期。`copy.js` 的测试（不许有汉字）照样过。
3. **每晚的 AI 告知（纽约 §1702）。** 要模型写句子的那一晚，在复述之前给一行，比如 "A few of these lines are written by AI. I am not a person."（文案 A 定）。夜里不调模型，那几晚不用说。
4. **"Companion-style AI may not be suitable for some minors."**（SB 243 §22604）在 App 里也要出现一次，放同意页或者入口那一屏都行。
5. **链接放在哪。** App 里能找到四个页面（同意页、商店那一屏、或者以后的封底）。官网首页上，健康数据声明要单独一个链接，不能跟隐私政策合成一个。
6. **发布前。** 填完占位；四页去掉 `<meta name="robots" content="noindex">`；写上生效日期；把第 4 节逐条核一遍；把热线再核一遍。
