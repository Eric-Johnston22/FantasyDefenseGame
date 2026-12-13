# Ethical Monetization (Pillar 4: Respectful Monetization)

Pillar 4 from the brief: **no energy, no timers, no loot boxes, no pay-to-win.** Revenue comes from cosmetics, a one-time supporter pack, optional rewarded ads, and realm/hero expansions that are also earnable. This file turns that pillar into rules and a review checklist. It is design guidance, not legal advice; confirm regulatory points before launch.

---

## 1. Allowed revenue streams and how to do them well

### 1.1 Cosmetics
- Banner colors, unit skins per role, hero outfits, gate/rune VFX themes, victory emotes.
- **Readability guardrail:** cosmetics can never break threat/role readability (an archer skin must keep the archer silhouette and role color band). Review every cosmetic at phone size in combat.
- Direct purchase at a clearly shown real-money price, or earnable with gold/achievements. **No randomized cosmetic packs.**
- Preview everything in-game before purchase (try it in a run).

### 1.2 One-time supporter pack
- Single purchase. Suggested contents: exclusive cosmetic set, permanent "ad reward without watching" (supporter gets rewarded-ad bonuses by tapping, no video), name color on leaderboards, codex art gallery.
- No gameplay power beyond what ads already grant non-payers.

### 1.3 Realm and hero expansions
- Purchasable *or* earnable through play at a pace a regular player reaches (e.g. new realm unlocks after the previous realm finale or via a gold price equal to ~10–15 runs).
- New heroes give *options*, not superior power. A purchased hero must not top the leaderboard by stats alone (daily run uses normalized loadouts).

### 1.4 Rewarded ads (optional, opt-in only)
Ad-platform guidance (Unity, AdMob) recommends opt-in rewarded placements at moments of natural motivation, with buttons that clearly state the reward. Our stricter version:
- **Placements:** (a) double gold at the end of a run; (b) one extra boon reroll per run; (c) daily free cosmetic token. Optional: one revive per campaign run.
- **Never:** interstitials, ads before a run, ads that interrupt combat, ads during FTUE, ads in the daily seeded run (leaderboard integrity), revive ads in leaderboard modes.
- **Caps:** e.g. max 10 rewarded views per day; rewarded value ≤ ~20% of a non-watcher's gold income, so declining ads never feels punishing.
- **Honest buttons:** reward amount shown on the button; the skip/decline is equal size and color weight, not a tiny grey "no thanks".
- **Do not design difficulty spikes to sell revives.** Revive rate per level is a metric to watch; if a level's revive usage is high, the level is wrong, not the ad.

## 2. What we avoid (and why)

| Pattern | Why it is out |
|---|---|
| Energy / stamina / run tickets | Pillar 4; caps play and sells relief from friction we created |
| Wait timers, speed-ups | Same |
| Loot boxes / gacha (paid or premium-currency) | Pillar 4; regulatory risk (see §3); exploitative odds |
| Premium currency | Obscures real prices; EU consumer authorities' 2025 key principles discourage multiple currencies and conversion chains |
| Pay-to-win (stat boosts for money) | Undermines competence and leaderboards |
| Limited-time pressure offers / countdown sales | Manufactured urgency; dark pattern |
| Streak loss, decaying rewards, FOMO battle passes | Compulsion over intrinsic motivation (SDT) |
| Confirmshaming ("No, I like losing") | Dark pattern |
| Pre-checked purchase options, hidden subscriptions | Dark pattern; FTC enforcement focus |
| Fake ads (gameplay not in the game) | Pillar 1; ASA has upheld complaints against misleading mobile game ads |
| Gameplay-blocking purchase prompts after failure | Turns frustration into revenue |

**Note on earned random rewards.** In-run randomness (boon offers, chest contents bought with nothing) is gameplay, not a loot box. Keep any *meta* reward chest earned for free fully transparent and never sellable. If anything random is ever tied to purchase, odds disclosure is mandatory on both stores — but our pillar says don't.

## 3. Regulatory and platform landscape (snapshot; verify before launch)

- **Apple App Store:** apps offering loot boxes or other randomized purchasable items must disclose odds before purchase.
- **Google Play:** since 2019, randomized purchasable items require clear odds disclosure before and close to the purchase.
- **Belgium:** the gaming regulator treats paid loot boxes as gambling; effectively banned. Litigation involving app-store responsibility is ongoing.
- **Netherlands:** regulator acted against loot boxes; the highest administrative court later ruled differently in a key case, so the position is unsettled.
- **UK:** government chose not to legislate (2022) and pushed industry self-regulation; Ukie published 11 principles in July 2023 (parental-consent controls for under-18 loot-box purchases, PEGI "includes random items" disclosure, transparency). Government says the approach remains under review.
- **EU:** the CPC network published non-binding key principles on in-game virtual currencies (March 2025): clear real-money pricing, avoid multiple currencies and forced exchanges, no exploiting vulnerabilities, child protections.
- **US (FTC):** January 2025 settlement with the Genshin Impact publisher ($20M) over deceptive loot-box odds/cost presentation and children's privacy; includes a ban on selling loot boxes to under-16s without parental consent and on loot boxes purchasable only with virtual currency. FTC frames this as a dark-patterns case.
- **Children/families:** a cartoonish fantasy game may attract under-13s. Decide target age rating early; if children are a possible audience, comply with COPPA (US) / GDPR-K, Google Play Families policy, and keep ad networks in child-safe mode. Simplest path: no personal data collection, no ads targeting, age-neutral content.

Our pillar choices (no loot boxes, no premium currency, real-money prices only) remove most of this exposure by design.

## 4. Monetization review checklist (run on every proposal)

- [ ] Does it sell power? (If yes: reject or make it purely cosmetic/convenience equal to ads.)
- [ ] Is anything randomized and purchasable? (Reject.)
- [ ] Is the real-money price shown directly, no intermediate currency?
- [ ] Does it create or exploit friction (waiting, scarcity, difficulty spike)? (Reject.)
- [ ] Does it use urgency, scarcity, or guilt language? (Rewrite.)
- [ ] Is declining as easy and visible as accepting?
- [ ] Can a player who never pays and never watches ads reach all gameplay content at a reasonable pace?
- [ ] Are leaderboard modes untouched by money and ads?
- [ ] Would we be comfortable showing this exact flow in a trailer and to a parent?
- [ ] Is it absent from the first session?

## 5. Metrics that respect players

Track: conversion to supporter pack, cosmetic attach rate, rewarded opt-in rate, *voluntary* session count and length, D1/D7/D30 retention, reviews mentioning "ads"/"pay to win". Do **not** optimize for maximum ad impressions per user; optimize revenue per satisfied player.

---

## Sources
- PocketGamer.biz, App Store requires loot box odds: https://www.pocketgamer.biz/app-store-now-requires-developers-to-list-loot-box-odds
- Fenwick, Google Play requires disclosure of loot box odds: https://fenwick.com/insights/publications/google-play-now-requires-disclosure-of-loot-box-odds
- Taylor Wessing, Belgian loot box case and app stores (2025): https://www.taylorwessing.com/en/insights-and-events/insights/2025/03/an-iphone-a-gambling-problem-and-the-loot-box-debate
- CMS, Loot boxes regulatory issues (EU overview): https://cms.law/en/int/publication/loot-boxes-a-treasure-trove-of-gambling-regulatory-issues
- Simmons & Simmons, status of loot box regulations in Europe (2023): https://www.simmons-simmons.com/en/publications/clgm1i0ko0020upv4ipezwfz4/status-of-loot-box-regulations-in-europe-q1-2023
- Xiao, Stanford TTLF working paper on loot box regulation: https://law.stanford.edu/wp-content/uploads/2023/12/TTLF-WP-110-Xiao.pdf
- UK gov, loot boxes: industry-led protections update: https://www.gov.uk/guidance/loot-boxes-in-video-games-update-on-improvements-to-industry-led-protections
- CMS, UK loot boxes: 11 new principles: https://cms.law/en/gbr/legal-updates/loot-boxes-11-new-principles-for-an-industry-led-approach
- European Commission, CPC coordinated action on online games: https://commission.europa.eu/live-work-travel-eu/consumer-rights-and-complaints/enforcement-consumer-protection/coordinated-actions/social-media-online-games-and-search-engines_en
- Reed Smith, Q&A on EU CPC joint guidance (virtual currencies): https://www.reedsmith.com/articles/qas-on-the-eu-consumer-protection-authorities-joint-guidance-paper/
- FTC business guidance on the HoYoverse settlement: https://ftc.gov/business-guidance/blog/2025/01/level-tips-businesses-ftcs-settlement-genshin-impact-developer-hoyoverse
- PocketGamer.biz, HoYoverse FTC settlement: https://www.pocketgamer.biz/hoyoverse-agrees-to-20-million-settlement-with-ftc-over-loot-boxes
- UK ASA ruling on misleading mobile game ads: https://www.asa.org.uk/rulings/omnilojo-pte-ltd.html
- Unity, fundamentals of rewarded video ad placements: https://unity.com/blog/the-fundamentals-of-rewarded-video-ad-placements
- Unity, rewarded ad systems: https://unity.com/en/blog/rewarded-ad-systems
- AdMob rewarded ads playbook: https://admob.google.co.in/home/resources/rewarded-ads-playbook/
- Google Play payments policy: https://play.google.com/about/monetization-ads/payments
