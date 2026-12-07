# Stillburn — Commercial Strategy, Audience & TikTok GTM Plan

> Product scope is defined in [`v1-core-framework.md`](./v1-core-framework.md). v1 is fully on-device with no LLM; where this plan and that file disagree, that file wins.

## 1. Strategic Positioning & Market Wedge
Stillburn is built not merely as a design artifact, but as a **high-gross-margin iOS consumer subscription business** operated via a **Singapore Apple Developer entity** targeting **Tier-1 English markets (US primary, followed by UK/CA/AU)**.

### The Category Gap
Current US spiritual & self-guided mental wellness apps split into two saturated extremes:
1. **Cold Diagnostic Astrology Apps** (*Co-Star*, *The Pattern*, *Nebula*): High initial curiosity and viral identity hooks, but passive and fatalistic—leaving users with *"your transit is difficult"* and zero physical outlet to process emotion.
2. **Passive Manifestation & Affirmation Apps** (*I Am*, *Moonly*): Reliant on pastel "toxic positivity" (*"everything comes to me effortlessly"*), which increasingly alienates burned-out 20–35-year-olds facing real career, relationship, and identity friction.

### Stillburn's Core Thesis: *"Clear Before You Call"*
Stillburn bridges a **deterministic Eastern birth-year tradition** (birth date -> zodiac year -> 8 Lifelong Guardian Archetypes) with **one tactile evening path across three screens**: a Compass that reads today's sky against your birth year, a paper Ward you write on and burn, and a Sanctuary where you wipe settled dust off your Guardian's woodblock shrine, then hold a cinnabar seal and speak your one vow, stamped with a Sanskrit Bīja as incense smoke rises. The Compass and the Ward are what people pay for; the Sanctuary is what brings them back.
- **De-jargonized Translation for Western Users**:
  - Traditional clash/friction -> *Energetic Friction & Shadow Defense*
  - Natal Bodhisattva -> *Lifelong Natal Guardian Archetype*
  - Daily devotion -> *60-Second Evening Stillness & One Kept Vow*

## 2. Target Audience Segmentation (US Ages 20–35, iOS-First)

| Segment | Age & Profile | Aesthetic & Cultural Touchstones | Core Pain Point & Willingness to Pay |
| :--- | :--- | :--- | :--- |
| **A. Aesthetic Burned-Out Achievers** | 24–35, urban professionals & creatives (NYC, LA, SF, London), 68%+ female | *Aesop*, *Le Labo*, *A24*, dark architectural interiors, analog craft | High cognitive load, perfectionist paralysis, allergic to cheesy "fortune-teller" apps; pays readily for a quiet, museum-grade nightly ritual |
| **B. Shadow-Work & Archetype Seekers** | 20–28, TikTok/Pinterest native | Tarot decks, Jungian shadow work, *The Pattern*, sound baths | Craves deep identity recognition (*"Why do I repeat this emotional pattern?"*) and shareable personal archetypes |

## 3. Monetization, Paywall & Unit Economics

### Onboarding-Driven "First 10-Minute Conversion"
In the spiritual & emotional-grounding vertical, user emotional intent peaks during the **first 10 minutes after install**. Monetization is engineered around an immersive onboarding reveal rather than relying solely on D30/D90 paywalls:
1. **Steps 1–2 (Micro-Commitment)**: Birth date, then one question — the current life bottleneck (career hesitation, boundary exhaustion, restless burnout).
2. **Step 3 (Tactile Identity Reveal)**: A dust-covered `#0B0C0E` obsidian card appears. The user physically **swipes their finger to wipe away the dust**, unveiling their lifelong Natal Guardian woodblock engraving (e.g., *Mañjuśrī* or *Ākāśagarbha*) and flipping `180°` to read their archetype's two-sentence mirror. The reveal and the mirror stay free.
3. **Step 4 (Hard / Soft-Trial RevenueCat Paywall)**: Presented at peak emotional resonance right after the mirror, with the three screens (Compass, Ward, Sanctuary) listed as the offer.

### Pricing Architecture (Managed via RevenueCat Remote Config)
- **Weekly Impulse Tier (`$6.99/week`, testing `$4.99–$9.99/week`)**: Captures high-intent impulse subscribers for immediate Day-0 / Day-7 CAC payback.
- **Annual Value Anchor (`$49.99/year` with 3-day free trial, testing `$39.99–$69.99/year`)**: Anchors ~86% savings against weekly pricing and locks upfront LTV before natural category churn.

### Cost Structure & Margin Protection (`80%+` Gross Margin)
- **Zero-Cost Core Engine**: Birth-to-Guardian deduction, the Compass's daily calendar math, dust-wiping and burn shaders, censer smoke physics, and on-device speech recognition run locally. v1 has **no server and $0 inference cost**.
- **Bounded LLM Token Budget (v2)**: When personalized mirrors arrive, cloud LLM APIs (with prompt caching and strict `<150 token` JSON output) will be called *only* when distilling custom mirrors, keeping AI COGS below **$0.02 per active subscriber/month**.
- **Offline Content Pipeline**: Heavy image/video AI generation is reserved strictly for producing TikTok/Reels marketing creatives offline—zero idle GPU server burn.

## 4. Go-To-Market & TikTok Acquisition Engine

### Phase 1: Zero-CAC Organic TikTok & IG Reels Matrix (Cold Start)
Operate 3–5 themed short-video accounts posting 1–2 clips/day across **4 proven viral formats**:

1. **The 8-Card Photo Carousel ("Find Your Birth Year Guardian")**:
   - *TikTok Photo Mode (8–10 slides)*: Slide 1 dark hook: *"Eastern metaphysics says one of 8 Guardians has walked behind you since birth—and names the exact defense habit ruining your peace."*
   - Slides 2–7 reveal 6 woodblock cards + their 2-sentence English psychological mirrors.
   - *Engagement Loop*: Intentionally leave 2 birth-year signs for the comments/pinned bio link -> drives massive saves, friend-shares, and *"Wait why did the Rabbit card read me so hard"* comment velocity.
2. **Dark-Room Tactile ASMR POV (`10–15s` Video)**:
   - Handheld close-up of an iPhone in a dimly lit room: a thumb slowly wipes pale ash-dust off *Sahasrabhuja*'s thousand-armed woodblock relief, then presses and holds the red `ॐ` seal and whispers the vow as the spoken words surface one by one, a singing bowl chimes, and sandalwood smoke rises. Visual craft alone stops the scroll.
3. **Contrarian "Clearing Before Calling" Hook**:
   - *"Manifestation isn't working because you're speaking intentions into a cluttered channel. Clear the dust first."* Positions Stillburn directly against generic affirmation apps.
4. **Hyper-Specific Birth-Year Callouts**:
   - *"If you were born in 1998, 1999, or 2001 and feel paralyzed right before starting something important—read the back of your Natal Guardian card."*

### Phase 2: Creator Seeding & TikTok Spark Ads Scaling
- **Micro-Creator Seeding (`$100–$250` per video)**: Partner with US creators in *Tarot / Jungian Psychology / Moody Desk Setup / Evening Reset Routine* niches to film authentic 15-second bedtime shrine rituals.
- **Spark Ads Amplification**: Only put paid ad spend behind organic or creator posts that already prove **`> 50,000` organic views** and **`> 1.5%` profile-to-store click-through**, whitelisting the winning post IDs into TikTok Spark Ads optimized for RevenueCat Trial-Start / Day-0 Purchase events.
