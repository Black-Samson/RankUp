# ⚔️ RankUp — The Hunter System on Gno.land

> **[SYSTEM]** You have awakened as an E-Rank Hunter. Complete your daily quests. Clear the Gate. Rise to S-Rank.

**RankUp is your real-life to-do list, run by an anime-inspired Hunter System on Gno.land.**
Every real task becomes a quest. Finish it to gain XP and stat points, keep a daily streak, clear the
System's Daily Quest, and team up in a Guild to defeat Gate bosses like the *Procrastination Ogre* and
the *Deadline Dragon*. Every boss your Guild defeats leaves you an **Echo** — a permanent trophy that
makes you stronger.

**No website.** The realm's `Render()` pages on gnoweb *are* the app: drawn SVG Status and Gate cards,
gnoweb forms that call the realm directly, columns, alerts, leaderboards and one-click action buttons.

| | |
|---|---|
| 🧪 Testnet (Onyx, `onyx-1`) | `TESTNET_LINK` |
| 🌐 Mainnet (`gnoland-1`) | `MAINNET_LINK` |
| 📦 Realm path | `gno.land/r/g1e3fxkceuc297hdnzvfrn65jcdx6xfcylctjus4/rankup` |
| 🎬 Demo video | `DEMO_LINK` |
| ✅ Tests | 22 / 22 passing on the mainnet toolchain (`chain/mainnet`, v1.8.1) |

---

## Table of contents

1. [Why RankUp](#why-rankup)
2. [How to play](#how-to-play)
3. [Game rules](#game-rules)
4. [Pages](#pages)
5. [Function reference](#function-reference)
6. [How it's built](#how-its-built)
7. [Run the tests](#run-the-tests)
8. [Deploy](#deploy)
9. [Honest limits](#honest-limits)
10. [Roadmap](#roadmap)
11. [Credits](#credits)

---

## Why RankUp

Most to-do apps die the week you install them: the checkbox stops feeling rewarding, a streak breaks,
and you quit. RankUp borrows the loop that keeps anime "System" heroes grinding:

- **A visible character that grows** — level, rank (E → S), five stats and titles that reflect *your* real habits.
- **A Daily Quest** — a small, fixed daily target (3 quests) with a reward.
- **Friends to fight alongside** — Guilds share a Gate boss, so your workout also helps your friend's team.
- **Trophies that last** — every boss defeated becomes an Echo that powers up future quests.

How it differs from what's already on Gno.land:

- **Not a bounty board** — no escrow, no payments, no one posts work for others. Quests are your own tasks.
- **Not just a streak counter** — streaks feed into damage, which feeds into Guild boss fights.
- **No staking or money** — there are no coins in RankUp at all, so there's nothing to lose and nothing to exploit.

> RankUp is an *anime-inspired hunter system*. It has no affiliation with any anime, manga or game.
> All names, bosses, titles and text are original.

---

## How to play

Open the realm on gnoweb and connect your **Adena** wallet. Every action below is a form or button on the page.

| Step | What to do | Function |
|---|---|---|
| 1 | **Awaken** — choose a name and a class | `Awaken("Ayorinde", "Mage")` |
| 2 | **Add a quest** — any real task | `AddQuest("Study Gno for 2 hours", "Hard", "INT")` |
| 3 | **Complete it** — add an optional proof note | `CompleteQuest("1", "finished chapter 3")` |
| 4 | **Do 3 quests today**, then claim the Daily Quest | `ClaimDailyReward()` |
| 5 | **Create or join a Guild** — your quests now hit the Gate boss | `CreateGuild("Lagos Night Owls")` / `JoinGuild(1)` |
| 6 | **Witness** a Guild mate's completed quest | `WitnessQuest(4)` |

Using `gnokey` instead of the web UI:

```bash
gnokey maketx call -pkgpath "gno.land/r/<address>/rankup" -func "Awaken" \
  -args "Ayorinde" -args "Mage" \
  -gas-fee 20000ugnot -gas-wanted 10000000 \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 mykey
```

---

## Game rules

### Classes

| `class` | Class | Affinity stat (+5 damage) | Good for quests about… |
|:-:|---|:-:|---|
| 0 | Fighter | STR | body / workout |
| 1 | Mage | INT | study / code |
| 2 | Assassin | AGI | errands / speed |
| 3 | Healer | VIT | health / habits |
| 4 | Ranger | SEN | create / social |

### Quest damage (= XP gained)

| Part | Value |
|---|---|
| Difficulty `1` / `2` / `3` | 10 / 25 / 50 |
| Quest stat matches your class | +5 |
| Echo power | +1 per Echo owned, max +10 |
| Streak bonus (first quest of the UTC day only) | +2 × streak days, max +10 |

Completing a quest also raises that quest's stat by its difficulty (e.g. a difficulty-3 INT quest gives INT +3).

### Levels and ranks

Total XP to reach level **L** = **50 × L × (L − 1)**. The curve gets steeper, so S-Rank takes weeks of
real effort, not one weekend of grinding.

| Rank | E | D | C | B | A | S |
|---|:-:|:-:|:-:|:-:|:-:|:-:|
| Level | 1 | 3 | 5 | 8 | 12 | 18 |
| Total XP | 0 | 300 | 1,000 | 2,800 | 6,600 | 15,300 |

### Titles

| Title | How to earn it |
|---|---|
| Fresh Awakener | Awaken |
| Daily Grinder | 3-day best streak |
| Gate Crasher | Clear 1 Gate |
| Echo Keeper | Own 3 Echoes |
| Unbroken | 7-day best streak |
| Sovereign of Discipline | Reach S-Rank |

### Daily Quest

Complete **3 quests in one UTC day**, then call `ClaimDailyReward()` for **+30 XP and +1 to all five stats**.
Missing a day only resets your streak. There are no penalties.

### Guilds, Gates and Echoes

- A Guild holds up to **8 Hunters**. Each Guild always has one open Gate.
- Every quest a member completes deals its damage to the Gate boss.
- **Boss HP = 150 × boss level × max(2, members)**, so bigger Guilds face bigger bosses and a solo Guild can't clear a Gate in one afternoon.
- Gate ranks cycle **E → D → C → B → A → S**, and boss level rises forever.
- When the boss falls, **every current member gets +25 XP and an Echo** named after it, e.g. *Echo of the Deadline Dragon*.
- Bosses: Procrastination Ogre, Inbox Hydra, Deadline Dragon, Couch Potato Golem, Notification Imp King, Laundry Leviathan, Bugbear of Unfinished Code, Snooze Button Spectre.
- Guild mates can **witness** each other's completed quests: **+5 XP** to the owner, once per member per quest.

### Fair-play limits

| Limit | Value |
|---|---|
| Open quests per Hunter | 20 |
| Completions per UTC day | 10 |
| Daily Quest reward | once per UTC day |
| Hunters per address | 1 |
| Guild size | 8 |
| Quest title | 3–80 characters |
| Proof note | up to 140 characters |
| Hunter / Guild names | 3–24 / 3–32 chars: letters, digits, space, `-` `_` `.` |

---

## Pages

| Path | What you see |
|---|---|
| `:` (home) | Welcome System window, world stats, how-to-play links, top 10 Hunters, top 10 Guilds |
| `:hunter/<address>` | Status window (rank, level, XP bar, stats, streak), Daily Quest window with a claim button, open quests with ✅ Complete / ✖ Abandon buttons, recently cleared quests with proofs, Echo collection, titles |
| `:guild/<id>` | Gate window with boss HP bar, join/leave buttons, members, latest hits with 👁 Witness buttons |
| `:help` | Full rules and every command |

Example Status window:

```
╔══════════════════════════════════════════╗
║            [ SYSTEM ] STATUS             ║
╠══════════════════════════════════════════╣
║ Hunter : Ayorinde                        ║
║ Class  : Mage      Rank : E              ║
║ Level  : 1                               ║
║ Title  : Fresh Awakener                  ║
║ XP [███████████░] 97/100                 ║
║                                          ║
║ STR 12    INT 14    AGI 10               ║
║ VIT 10    SEN 10    Echoes 0             ║
║                                          ║
║ Streak 1    Best 1   Quests 3            ║
╚══════════════════════════════════════════╝
```

---

## Function reference

**Transactions** (crossing functions, `func X(cur realm, ...)`):

| Function | Returns | Notes |
|---|---|---|
| `Awaken(name, class string)` | `string` | Class: Fighter, Mage, Assassin, Healer, Ranger (or 0-4). One Hunter per address |
| `AddQuest(title, difficulty, stat string)` | `int` quest ID | Difficulty: Easy, Medium, Hard (or 1-3). Stat: STR, INT, AGI, VIT, SEN (or 0-4). Max 20 open |
| `CompleteQuest(quest, proof string)` | `string` | Quest ID like "3" or "#3 Call mum". Owner only, open only, max 10 per day |
| `AbandonQuest(questID int)` | `string` | No reward |
| `ClaimDailyReward()` | `string` | Needs 3 completions today |
| `CreateGuild(name string)` | `int` guild ID | Creator joins |
| `JoinGuild(guildID int)` | `string` | Not already in a Guild, Guild not full |
| `LeaveGuild()` | `string` | XP, stats and Echoes are kept |
| `WitnessQuest(questID int)` | `string` | Same Guild, completed quest, not your own, once |

**Read-only**: `GetHunter(addr address) string`, `GetGuild(id int) string`, `Stats() string`,
`XPForLevel(level int) int`, `LevelFromXP(xp int) int`, `RankForLevel(level int) string`, `Render(path string) string`.

---

## How it's built

```
rankup/
├── gnomod.toml        # module path (set to your deployer address before deploy)
├── rankup.gno         # game state and every action
├── render.gno         # gnoweb pages: System windows, bars, tables, action links
├── rankup_test.gno    # 22 tests
├── README.md
└── DEPLOY.md          # step-by-step testnet + mainnet deployment (Windows-friendly)
```

Design choices:

- **Deterministic and coin-free.** Only block time (`time.Now()`, UTC day = unix / 86400) is used. No coins are sent, held or escrowed. There is no admin and no owner function.
- **Derived values aren't stored.** Level, rank and titles are computed from XP, streak and Echoes, so they can never drift out of sync.
- **Safe callers.** Every action gets the caller through `cur.Previous().Address()` behind a `cur.IsCurrent()` guard, as the Gno security guide recommends. No `chain/runtime/unsafe` import.
- **Safe rendering.** Names are restricted to simple characters so they're safe inside System windows. Quest titles and proofs are free text, escaped with `gno.land/p/nt/markdown/sanitize/v0`. Render never echoes the raw URL path and never writes state. All lists are capped at 10 (Echo history at 20).
- **Clickable actions.** Buttons are built with `gno.land/p/moul/txlink/v0`, so gnoweb opens a pre-filled transaction form for Adena.
- **Portable links.** Page links are relative, so the same code works at any deploy path.
- **Storage.** Hunters, quests and Guilds live in `gno.land/p/nt/avl/v0` trees keyed by address or zero-padded ID.

---

## Run the tests

The tests were run against Gno's `chain/mainnet` branch (v1.8.1), the same code that mainnet and the Onyx testnet run.

```bash
git clone --branch chain/mainnet https://github.com/gnolang/gno.git
cd gno && make install.gno
# put this repo at examples/gno.land/r/rankup/rankup (or use a gnowork.toml)
cd examples
gno lint ./gno.land/r/rankup/rankup
gno test -v ./gno.land/r/rankup/rankup
```

Result: **22 passed, 0 failed.** Coverage includes:

- awaken + duplicate and invalid inputs
- quest bounds and the 20-open cap
- damage math per difficulty, class affinity, Echo cap and streak bonus/reset/cap
- completing someone else's or a closed quest
- the 10-per-day cap and its daily reset
- Daily Quest claim before 3, a valid claim, a double claim and the next-day reset
- Guild create/join/full/already-in/leave
- boss HP scaling
- a Gate clear paying every member, extracting Echoes and making the next boss stronger
- witness rules
- level/rank/title thresholds
- Render: System windows, bars, escaped user text, unknown paths, relative links and box alignment

---

## Deploy

See **[DEPLOY.md](./DEPLOY.md)**.

---

## Honest limits

- **Quests are self-reported.** RankUp can't know whether you really went for that run. It's a motivation tool for honest Hunters.
- **Witnessing is social proof, not verification.** Guild mates vouch for each other. They don't verify anything.
- **UTC days.** Streaks and Daily Quests reset at 00:00 UTC (01:00 in Lagos).
- **No coins.** There are no rewards with money value, by design.
- **Leaderboards scan all Hunters** on render. That's fine at hackathon scale and will move to indexed rankings as usage grows.

---

## Roadmap

- **Debt Dungeon** — miss your Daily Quest and your Guild's boss regains HP. Opt-in hard mode.
- **Emergency Quests** — surprise time-limited System quests with bonus rewards.
- **Job Change at Level 10** — advanced classes with new affinities.
- **Echo levelling** — name and train your Echoes.
- **Guild vs Guild Gate weeks** — a weekly race to clear the most Gates.
- **`p/.../systemcalc`** — the XP/rank/damage math as a pure package other Gno projects can import.

---

## Credits

Built for the **Gnome Tavern** hackathon on Gno.land.
Uses `avl`, `txlink` and `markdown/sanitize` from the Gno.land standard examples.
