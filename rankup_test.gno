package rankup

import (
	"strings"
	"testing"

	"gno.land/p/nt/avl/v0"
	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
)

// ---------- helpers ----------

func reset() {
	hunters = avl.Tree{}
	quests = avl.Tree{}
	guilds = avl.Tree{}
	hunterOrder = nil
	guildCount = 0
	questCount = 0
	totalCompleted = 0
	totalGates = 0
	totalEchoes = 0
}

// user returns a deterministic test address for a name.
func user(name string) address { return testutils.TestAddress(name) }

// nextDays moves block time forward n UTC days (5s blocks).
func nextDays(n int) {
	testing.SkipHeights(int64(n) * 17280)
}

// ---------- awakening ----------

func TestAwaken(cur realm, t *testing.T) {
	reset()
	a := user("alice")
	testing.SetRealm(testing.NewUserRealm(a))
	msg := Awaken(cross(cur), "Alice", ClassMage)
	uassert.True(t, strings.Contains(msg, "Awakening complete"), msg)
	h := getHunter(a)
	uassert.NotNil(t, h)
	uassert.Equal(t, "Alice", h.Name)
	uassert.Equal(t, 1, h.Level())
	uassert.Equal(t, "E", h.Rank())
	for i := 0; i < numStats; i++ {
		uassert.Equal(t, 10, h.Stats[i])
	}

	uassert.AbortsContains(t, cur, "already awakened", func(cur realm) {
		Awaken(cur, "Alice2", ClassMage)
	})
	testing.SetRealm(testing.NewUserRealm(user("bob")))
	uassert.AbortsContains(t, cur, "Name must be", func(cur realm) { Awaken(cur, "Bo", 0) })
	uassert.AbortsContains(t, cur, "Name must be", func(cur realm) { Awaken(cur, "Bob`**", 0) })
	uassert.AbortsContains(t, cur, "Name must be", func(cur realm) { Awaken(cur, strings.Repeat("b", 25), 0) })
	uassert.AbortsContains(t, cur, "Class must be", func(cur realm) { Awaken(cur, "Bob", 5) })
	uassert.AbortsContains(t, cur, "Class must be", func(cur realm) { Awaken(cur, "Bob", -1) })
	uassert.Equal(t, 1, hunters.Size())
}

func TestNotAwakened(cur realm, t *testing.T) {
	reset()
	testing.SetRealm(testing.NewUserRealm(user("ghost")))
	uassert.AbortsContains(t, cur, "not awakened", func(cur realm) { AddQuest(cur, "Read", 1, 1) })
	uassert.AbortsContains(t, cur, "not awakened", func(cur realm) { ClaimDailyReward(cur) })
	uassert.AbortsContains(t, cur, "not awakened", func(cur realm) { CreateGuild(cur, "Ghosts") })
}

// ---------- levels, ranks, titles ----------

func TestLevelCurve(t *testing.T) {
	uassert.Equal(t, 0, XPForLevel(1))
	uassert.Equal(t, 100, XPForLevel(2))
	uassert.Equal(t, 300, XPForLevel(3))
	uassert.Equal(t, 1000, XPForLevel(5))
	uassert.Equal(t, 2800, XPForLevel(8))
	uassert.Equal(t, 6600, XPForLevel(12))
	uassert.Equal(t, 15300, XPForLevel(18))

	uassert.Equal(t, 1, LevelFromXP(0))
	uassert.Equal(t, 1, LevelFromXP(99))
	uassert.Equal(t, 2, LevelFromXP(100))
	uassert.Equal(t, 2, LevelFromXP(299))
	uassert.Equal(t, 3, LevelFromXP(300))
	uassert.Equal(t, 18, LevelFromXP(15300))

	uassert.Equal(t, "E", RankForLevel(1))
	uassert.Equal(t, "E", RankForLevel(2))
	uassert.Equal(t, "D", RankForLevel(3))
	uassert.Equal(t, "C", RankForLevel(5))
	uassert.Equal(t, "B", RankForLevel(8))
	uassert.Equal(t, "A", RankForLevel(12))
	uassert.Equal(t, "S", RankForLevel(17+1))
	uassert.Equal(t, "A", RankForLevel(17))
}

func TestTitles(t *testing.T) {
	h := &Hunter{}
	uassert.Equal(t, "Fresh Awakener", h.Title())
	h.BestStreak = 3
	uassert.Equal(t, "Daily Grinder", h.Title())
	h.GatesCleared = 1
	uassert.Equal(t, "Gate Crasher", h.Title())
	h.EchoCount = 3
	uassert.Equal(t, "Echo Keeper", h.Title())
	h.BestStreak = 7
	uassert.Equal(t, "Unbroken", h.Title())
	h.XP = 15300
	uassert.Equal(t, "Sovereign of Discipline", h.Title())
	uassert.Equal(t, 6, len(h.Titles()))
}

// ---------- quests ----------

func TestAddQuestBounds(cur realm, t *testing.T) {
	reset()
	a := user("alice")
	testing.SetRealm(testing.NewUserRealm(a))
	Awaken(cross(cur), "alice", ClassFighter)
	uassert.AbortsContains(t, cur, "title must be", func(cur realm) { AddQuest(cur, "ab", 1, 0) })
	uassert.AbortsContains(t, cur, "title must be", func(cur realm) { AddQuest(cur, strings.Repeat("x", 81), 1, 0) })
	uassert.AbortsContains(t, cur, "title must be", func(cur realm) { AddQuest(cur, "bad\nline", 1, 0) })
	uassert.AbortsContains(t, cur, "Difficulty", func(cur realm) { AddQuest(cur, "Run 5k", 0, 0) })
	uassert.AbortsContains(t, cur, "Difficulty", func(cur realm) { AddQuest(cur, "Run 5k", 4, 0) })
	uassert.AbortsContains(t, cur, "Stat must be", func(cur realm) { AddQuest(cur, "Run 5k", 1, 5) })

	for i := 0; i < MaxOpenQuests; i++ {
		AddQuest(cross(cur), "Quest number", 1, 0)
	}
	uassert.Equal(t, MaxOpenQuests, len(getHunter(a).OpenQuests))
	uassert.AbortsContains(t, cur, "Quest log full", func(cur realm) { AddQuest(cur, "One too many", 1, 0) })

	// abandoning frees a slot
	AbandonQuest(cross(cur), 1)
	uassert.Equal(t, MaxOpenQuests-1, len(getHunter(a).OpenQuests))
	uassert.Equal(t, QuestAbandoned, getQuest(1).Status)
	AddQuest(cross(cur), "Back in", 1, 0)
	uassert.Equal(t, MaxOpenQuests, len(getHunter(a).OpenQuests))
}

func TestDamageMath(cur realm, t *testing.T) {
	reset()
	a := user("mage")
	testing.SetRealm(testing.NewUserRealm(a))
	Awaken(cross(cur), "mage", ClassMage)
	q1 := AddQuest(cross(cur), "Study Gno for 2 hours", 3, StatINT)
	q2 := AddQuest(cross(cur), "Push-ups", 1, StatSTR)
	q3 := AddQuest(cross(cur), "Groceries", 2, StatAGI)

	// first quest of day: 50 base + 5 affinity + streak(1)*2 = 57
	msg := CompleteQuest(cross(cur), q1, "Finished chapter 3")
	h := getHunter(a)
	uassert.Equal(t, 57, h.XP)
	uassert.Equal(t, 13, h.Stats[StatINT])
	uassert.True(t, strings.Contains(msg, "+57 XP"), msg)
	uassert.True(t, strings.Contains(msg, "INT +3"), msg)
	uassert.Equal(t, 57, getQuest(q1).Damage)
	uassert.Equal(t, "Finished chapter 3", getQuest(q1).Proof)

	// second quest same day: 10 base, no affinity, no streak bonus
	CompleteQuest(cross(cur), q2, "")
	uassert.Equal(t, 67, h.XP)
	uassert.Equal(t, 11, h.Stats[StatSTR])

	// third: 25 base
	msg = CompleteQuest(cross(cur), q3, "")
	uassert.Equal(t, 92, h.XP)
	uassert.Equal(t, 3, h.QuestsDone)
	uassert.True(t, strings.Contains(msg, "Daily Quest: 3/3"), msg)
	uassert.Equal(t, 0, len(h.OpenQuests))
	uassert.Equal(t, 3, len(h.RecentDone))
}

func TestEchoPowerCap(cur realm, t *testing.T) {
	reset()
	a := user("fighter")
	testing.SetRealm(testing.NewUserRealm(a))
	Awaken(cross(cur), "fighter", ClassFighter)
	getHunter(a).EchoCount = 15
	q := AddQuest(cross(cur), "Write notes", 1, StatINT)
	CompleteQuest(cross(cur), q, "")
	// 10 base + 10 echo cap + 2 streak, no affinity
	uassert.Equal(t, 22, getHunter(a).XP)
}

func TestLevelUpMessage(cur realm, t *testing.T) {
	reset()
	a := user("climber")
	testing.SetRealm(testing.NewUserRealm(a))
	Awaken(cross(cur), "climber", ClassFighter)
	getHunter(a).XP = 90
	q := AddQuest(cross(cur), "Gym session", 1, StatSTR)
	msg := CompleteQuest(cross(cur), q, "")
	uassert.True(t, strings.Contains(msg, "LEVEL UP! Level 2"), msg)
}

func TestStreak(cur realm, t *testing.T) {
	reset()
	a := user("streaker")
	testing.SetRealm(testing.NewUserRealm(a))
	Awaken(cross(cur), "streaker", ClassHealer)
	h := getHunter(a)

	q := AddQuest(cross(cur), "Drink water", 1, StatVIT)
	CompleteQuest(cross(cur), q, "")
	uassert.Equal(t, 1, h.Streak)

	nextDays(1)
	testing.SetRealm(testing.NewUserRealm(user("streaker")))
	q = AddQuest(cross(cur), "Drink water", 1, StatVIT)
	CompleteQuest(cross(cur), q, "")
	uassert.Equal(t, 2, h.Streak)
	uassert.Equal(t, 2, h.BestStreak)

	// skip a whole day: streak resets, best stays
	nextDays(2)
	testing.SetRealm(testing.NewUserRealm(user("streaker")))
	q = AddQuest(cross(cur), "Drink water", 1, StatVIT)
	CompleteQuest(cross(cur), q, "")
	uassert.Equal(t, 1, h.Streak)
	uassert.Equal(t, 2, h.BestStreak)

	// streak bonus caps at +10 (streak 5+)
	h.Streak = 9
	h.LastDay = today() - 1
	xpBefore := h.XP
	q = AddQuest(cross(cur), "Drink water", 1, StatSTR)
	CompleteQuest(cross(cur), q, "")
	uassert.Equal(t, 10, h.Streak)
	uassert.Equal(t, xpBefore+10+10, h.XP)
}

func TestCompleteRules(cur realm, t *testing.T) {
	reset()
	testing.SetRealm(testing.NewUserRealm(user("alice")))
	Awaken(cross(cur), "alice", ClassFighter)
	qa := AddQuest(cross(cur), "Alice quest", 1, 0)
	testing.SetRealm(testing.NewUserRealm(user("bob")))
	Awaken(cross(cur), "bob", ClassFighter)
	qb := AddQuest(cross(cur), "Bob quest", 1, 0)

	uassert.AbortsContains(t, cur, "not your quest", func(cur realm) { CompleteQuest(cur, qa, "") })
	uassert.AbortsContains(t, cur, "not your quest", func(cur realm) { AbandonQuest(cur, qa) })
	uassert.AbortsContains(t, cur, "Quest not found", func(cur realm) { CompleteQuest(cur, 999, "") })
	uassert.AbortsContains(t, cur, "Proof note", func(cur realm) { CompleteQuest(cur, qb, strings.Repeat("p", 141)) })

	CompleteQuest(cross(cur), qb, strings.Repeat("p", 140))
	uassert.AbortsContains(t, cur, "not open", func(cur realm) { CompleteQuest(cur, qb, "") })
	uassert.AbortsContains(t, cur, "not open", func(cur realm) { AbandonQuest(cur, qb) })

	qc := AddQuest(cross(cur), "Abandon me", 1, 0)
	AbandonQuest(cross(cur), qc)
	uassert.AbortsContains(t, cur, "not open", func(cur realm) { CompleteQuest(cur, qc, "") })
}

func TestDailyCap(cur realm, t *testing.T) {
	reset()
	a := user("grinder")
	testing.SetRealm(testing.NewUserRealm(a))
	Awaken(cross(cur), "grinder", ClassAssassin)
	ids := []int{}
	for i := 0; i < 12; i++ {
		ids = append(ids, AddQuest(cross(cur), "Tiny task", 1, StatAGI))
	}
	for i := 0; i < MaxDailyCompletes; i++ {
		CompleteQuest(cross(cur), ids[i], "")
	}
	uassert.AbortsContains(t, cur, "Daily limit", func(cur realm) { CompleteQuest(cur, ids[10], "") })

	// new day resets the cap
	nextDays(1)
	testing.SetRealm(testing.NewUserRealm(user("grinder")))
	CompleteQuest(cross(cur), ids[10], "")
	uassert.Equal(t, 1, getHunter(a).TodayCount)
	uassert.Equal(t, 11, getHunter(a).QuestsDone)
}

// ---------- daily quest ----------

func TestDailyQuest(cur realm, t *testing.T) {
	reset()
	a := user("daily")
	testing.SetRealm(testing.NewUserRealm(a))
	Awaken(cross(cur), "daily", ClassRanger)
	h := getHunter(a)
	uassert.AbortsContains(t, cur, "not complete: 0/3", func(cur realm) { ClaimDailyReward(cur) })
	for i := 0; i < 2; i++ {
		q := AddQuest(cross(cur), "Daily task", 1, StatSEN)
		CompleteQuest(cross(cur), q, "")
	}
	uassert.AbortsContains(t, cur, "not complete: 2/3", func(cur realm) { ClaimDailyReward(cur) })

	q := AddQuest(cross(cur), "Daily task", 1, StatSEN)
	CompleteQuest(cross(cur), q, "")
	xp := h.XP
	vit := h.Stats[StatVIT]
	msg := ClaimDailyReward(cross(cur))
	uassert.True(t, strings.Contains(msg, "Daily Quest complete"), msg)
	uassert.Equal(t, xp+DailyRewardXP, h.XP)
	uassert.Equal(t, vit+1, h.Stats[StatVIT])
	uassert.AbortsContains(t, cur, "already claimed", func(cur realm) { ClaimDailyReward(cur) })

	// next day: counter resets, must do 3 again
	nextDays(1)
	testing.SetRealm(testing.NewUserRealm(user("daily")))
	uassert.AbortsContains(t, cur, "not complete: 0/3", func(cur realm) { ClaimDailyReward(cur) })
}

// ---------- guilds ----------

func TestGuilds(cur realm, t *testing.T) {
	reset()
	testing.SetRealm(testing.NewUserRealm(user("leader")))
	Awaken(cross(cur), "leader", ClassFighter)
	gid := CreateGuild(cross(cur), "Night Owls")
	uassert.Equal(t, 1, gid)
	uassert.AbortsContains(t, cur, "already in a Guild", func(cur realm) { CreateGuild(cur, "Another") })
	uassert.AbortsContains(t, cur, "already in a Guild", func(cur realm) { JoinGuild(cur, gid) })

	testing.SetRealm(testing.NewUserRealm(user("badname")))
	Awaken(cross(cur), "badname", ClassFighter)
	uassert.AbortsContains(t, cur, "Guild name", func(cur realm) { CreateGuild(cur, "No") })
	uassert.AbortsContains(t, cur, "Guild name", func(cur realm) { CreateGuild(cur, "<script>") })
	uassert.AbortsContains(t, cur, "Guild not found", func(cur realm) { JoinGuild(cur, 42) })

	names := []string{"mem1", "mem2", "mem3", "mem4", "mem5", "mem6", "mem7"}
	for _, n := range names {
		testing.SetRealm(testing.NewUserRealm(user(n)))
		Awaken(cross(cur), n, ClassMage)
		JoinGuild(cross(cur), gid)
	}
	uassert.Equal(t, MaxGuildMembers, len(getGuild(gid).Members))
	testing.SetRealm(testing.NewUserRealm(user("late")))
	Awaken(cross(cur), "late", ClassMage)
	uassert.AbortsContains(t, cur, "Guild is full", func(cur realm) { JoinGuild(cur, gid) })

	// leaving frees a slot, and you can found your own
	testing.SetRealm(testing.NewUserRealm(user("mem7")))
	LeaveGuild(cross(cur))
	uassert.Equal(t, 0, getHunter(testutils.TestAddress("mem7")).GuildID)
	uassert.AbortsContains(t, cur, "not in a Guild", func(cur realm) { LeaveGuild(cur) })
	gid2 := CreateGuild(cross(cur), "Solo Squad")
	uassert.Equal(t, 2, gid2)
	testing.SetRealm(testing.NewUserRealm(user("late")))
	JoinGuild(cross(cur), gid)
	uassert.Equal(t, MaxGuildMembers, len(getGuild(gid).Members))
}

func TestBossHPScales(t *testing.T) {
	g := &Guild{BossLevel: 1, Members: []address{"a"}}
	uassert.Equal(t, 300, g.BossHP())
	g.Members = append(g.Members, "b")
	uassert.Equal(t, 300, g.BossHP())
	g.Members = append(g.Members, "c")
	uassert.Equal(t, 450, g.BossHP())
	g.BossLevel = 2
	uassert.Equal(t, 900, g.BossHP())
}

func TestGateClear(cur realm, t *testing.T) {
	reset()
	a := user("alice")
	testing.SetRealm(testing.NewUserRealm(a))
	Awaken(cross(cur), "alice", ClassMage)
	gid := CreateGuild(cross(cur), "Gate Breakers")
	b := user("bob")
	testing.SetRealm(testing.NewUserRealm(b))
	Awaken(cross(cur), "bob", ClassFighter)
	JoinGuild(cross(cur), gid)
	g := getGuild(gid)
	uassert.Equal(t, 300, g.BossHP())
	uassert.Equal(t, "E", g.GateRank())
	uassert.Equal(t, "Procrastination Ogre", g.BossName())

	// alice: 57 (first of day) + 55 + 55 + 55 = 222 damage
	testing.SetRealm(testing.NewUserRealm(user("alice")))
	q := AddQuest(cross(cur), "Hard study", 3, StatINT)
	msg := CompleteQuest(cross(cur), q, "")
	uassert.True(t, strings.Contains(msg, "Gate boss HP: 243/300"), msg)
	for i := 0; i < 3; i++ {
		q = AddQuest(cross(cur), "Hard study", 3, StatINT)
		CompleteQuest(cross(cur), q, "")
	}
	uassert.Equal(t, 222, g.Damage)

	// bob: 50 + 5 + 2 = 57 -> 279, then 55 -> clears
	bobXPBefore := getHunter(b).XP
	testing.SetRealm(testing.NewUserRealm(user("bob")))
	q = AddQuest(cross(cur), "Heavy lift", 3, StatSTR)
	CompleteQuest(cross(cur), q, "")
	q = AddQuest(cross(cur), "Heavy lift", 3, StatSTR)
	msg = CompleteQuest(cross(cur), q, "")
	uassert.True(t, strings.Contains(msg, "GATE CLEARED"), msg)
	uassert.True(t, strings.Contains(msg, "Echo of the Procrastination Ogre"), msg)

	ha := getHunter(a)
	hb := getHunter(b)
	uassert.Equal(t, 1, ha.GatesCleared)
	uassert.Equal(t, 1, hb.GatesCleared)
	uassert.Equal(t, 1, ha.EchoCount)
	uassert.Equal(t, "Echo of the Procrastination Ogre", ha.Echoes[0])
	uassert.Equal(t, bobXPBefore+57+55+GateClearXP, hb.XP)

	// next Gate is stronger
	uassert.Equal(t, 2, g.BossLevel)
	uassert.Equal(t, 0, g.Damage)
	uassert.Equal(t, 600, g.BossHP())
	uassert.Equal(t, "D", g.GateRank())
	uassert.Equal(t, "Inbox Hydra", g.BossName())
	uassert.Equal(t, 1, totalGates)
	uassert.Equal(t, 2, totalEchoes)

	// echo power now adds +1 damage
	q = AddQuest(cross(cur), "Light", 1, StatINT)
	CompleteQuest(cross(cur), q, "")
	uassert.Equal(t, 11, g.Damage)
}

func TestSoloNoGateDamage(cur realm, t *testing.T) {
	reset()
	a := user("lonewolf")
	testing.SetRealm(testing.NewUserRealm(a))
	Awaken(cross(cur), "lonewolf", ClassRanger)
	q := AddQuest(cross(cur), "Solo task", 2, StatSEN)
	msg := CompleteQuest(cross(cur), q, "")
	uassert.False(t, strings.Contains(msg, "Gate boss"), msg)
	uassert.Equal(t, 25+5+2, getHunter(a).XP)
}

// ---------- witness ----------

func TestWitness(cur realm, t *testing.T) {
	reset()
	a := user("alice")
	testing.SetRealm(testing.NewUserRealm(a))
	Awaken(cross(cur), "alice", ClassMage)
	gid := CreateGuild(cross(cur), "Witnesses")
	qOpen := AddQuest(cross(cur), "Still open", 1, StatINT)
	qDone := AddQuest(cross(cur), "Done task", 1, StatINT)
	CompleteQuest(cross(cur), qDone, "pic in group chat")
	uassert.AbortsContains(t, cur, "own quest", func(cur realm) { WitnessQuest(cur, qDone) })

	testing.SetRealm(testing.NewUserRealm(user("outsider")))
	Awaken(cross(cur), "outsider", ClassMage)
	uassert.AbortsContains(t, cur, "same Guild", func(cur realm) { WitnessQuest(cur, qDone) })

	testing.SetRealm(testing.NewUserRealm(user("bob")))
	Awaken(cross(cur), "bob", ClassFighter)
	JoinGuild(cross(cur), gid)
	uassert.AbortsContains(t, cur, "Only completed", func(cur realm) { WitnessQuest(cur, qOpen) })
	xp := getHunter(a).XP
	msg := WitnessQuest(cross(cur), qDone)
	uassert.True(t, strings.Contains(msg, "Witness recorded"), msg)
	uassert.Equal(t, xp+WitnessXP, getHunter(a).XP)
	uassert.Equal(t, 1, getHunter(a).WitnessesGot)
	uassert.AbortsContains(t, cur, "already witnessed", func(cur realm) { WitnessQuest(cur, qDone) })

	// a second member can also witness once
	testing.SetRealm(testing.NewUserRealm(user("carol")))
	Awaken(cross(cur), "carol", ClassHealer)
	JoinGuild(cross(cur), gid)
	WitnessQuest(cross(cur), qDone)
	uassert.Equal(t, 2, len(getQuest(qDone).Witnesses))
}

// ---------- render ----------

func TestRender(cur realm, t *testing.T) {
	reset()
	home := Render("")
	uassert.True(t, strings.Contains(home, "[ SYSTEM ] NOTICE"), "home window")
	uassert.True(t, strings.Contains(home, "No Hunters yet"), "empty leaderboard")

	a := user("Ayorinde")
	testing.SetRealm(testing.NewUserRealm(a))
	Awaken(cross(cur), "Ayorinde", ClassMage)
	gid := CreateGuild(cross(cur), "Lagos Hunters")
	q := AddQuest(cross(cur), "Ship *bold* | pipe [link](x)", 2, StatINT)
	AddQuest(cross(cur), "Open quest", 1, StatSTR)
	CompleteQuest(cross(cur), q, "proof with | pipe and _under_")

	home = Render("")
	uassert.True(t, strings.Contains(home, "Ayorinde"), "leaderboard hunter")
	uassert.True(t, strings.Contains(home, "Lagos Hunters"), "leaderboard guild")
	uassert.True(t, strings.Contains(home, "Awaken"), "awaken link")

	hp := Render("hunter/" + a.String())
	uassert.True(t, strings.Contains(hp, "[ SYSTEM ] STATUS"), "status window")
	uassert.True(t, strings.Contains(hp, "XP ["), "xp bar")
	uassert.True(t, strings.Contains(hp, "░"), "bar chars")
	uassert.True(t, strings.Contains(hp, "DAILY QUEST"), "daily window")
	uassert.True(t, strings.Contains(hp, "CompleteQuest"), "complete action link")
	uassert.True(t, strings.Contains(hp, `\|`), "pipes escaped")
	uassert.True(t, strings.Contains(hp, `\*bold\*`), "markdown escaped")
	uassert.False(t, strings.Contains(hp, "| pipe [link](x)"), "raw title must not appear")

	gp := Render("guild/1")
	uassert.True(t, strings.Contains(gp, "E-RANK GATE"), "gate window")
	uassert.True(t, strings.Contains(gp, "HP ["), "hp bar")
	uassert.True(t, strings.Contains(gp, "Procrastination Ogre"), "boss name")
	uassert.True(t, strings.Contains(gp, "WitnessQuest"), "witness link")
	_ = gid

	help := Render("help")
	uassert.True(t, strings.Contains(help, "System Rules"), "help")
	uassert.True(t, strings.Contains(help, "15,300"), "rank table")

	bad := Render("guild/<script>alert(1)</script>")
	uassert.True(t, strings.Contains(bad, "Gate not found"), "error page")
	uassert.False(t, strings.Contains(bad, "<script>"), "path not echoed")
	uassert.True(t, strings.Contains(Render("nope"), "Gate not found"), "unknown path")
	uassert.True(t, strings.Contains(Render("hunter/g1nobody"), "Hunter not found"), "unknown hunter")
	uassert.True(t, strings.Contains(Render("guild/99"), "Gate not found"), "unknown guild")
}

func TestBoxAligned(t *testing.T) {
	h := &Hunter{Name: "Abcdefghijklmnopqrstuvwx", XP: 15300, BestStreak: 9, EchoCount: 12}
	for i := 0; i < numStats; i++ {
		h.Stats[i] = 1234
	}
	out := box("[ SYSTEM ] STATUS", statusLines(h))
	for _, line := range strings.Split(out, "\n") {
		if line == "" || line == "```" {
			continue
		}
		uassert.Equal(t, boxWidth+4, runeLen(line), "line: "+line)
	}
}

func TestGetters(cur realm, t *testing.T) {
	reset()
	uassert.Equal(t, "", GetHunter(testutils.TestAddress("nobody")))
	uassert.Equal(t, "", GetGuild(1))
	a := user("getter")
	testing.SetRealm(testing.NewUserRealm(a))
	Awaken(cross(cur), "getter", ClassMage)
	CreateGuild(cross(cur), "Getters")
	uassert.True(t, strings.Contains(GetHunter(a), "getter | Mage | Lv 1 | E-Rank"), GetHunter(a))
	uassert.True(t, strings.Contains(GetGuild(1), "Getters | members 1"), GetGuild(1))
	uassert.True(t, strings.Contains(Stats(), "hunters 1 | guilds 1"), Stats())
}

func TestRelativeLinks(t *testing.T) {
	uassert.Equal(t, "./rankup", baseFor(""))
	uassert.Equal(t, "./rankup", baseFor("help"))
	uassert.Equal(t, "../rankup", baseFor("hunter/g1abc"))
	uassert.Equal(t, "../rankup", baseFor("guild/1"))
	uassert.True(t, strings.Contains(Render("guild/99"), "](../rankup)"), "error page link")
	uassert.True(t, strings.Contains(Render("help"), "](./rankup)"), "help page link")
}
