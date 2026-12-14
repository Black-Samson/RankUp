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
	msg := Awaken(cross(cur), "Alice", classNames[ClassMage])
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
		Awaken(cur, "Alice2", classNames[ClassMage])
	})
	testing.SetRealm(testing.NewUserRealm(user("bob")))
	uassert.AbortsContains(t, cur, "Name must be", func(cur realm) { Awaken(cur, "Bo", itoa(0)) })
	uassert.AbortsContains(t, cur, "Name must be", func(cur realm) { Awaken(cur, "Bob`**", itoa(0)) })
	uassert.AbortsContains(t, cur, "Name must be", func(cur realm) { Awaken(cur, strings.Repeat("b", 25), "0") })
	uassert.AbortsContains(t, cur, "Class must be", func(cur realm) { Awaken(cur, "Bob", itoa(5)) })
	uassert.AbortsContains(t, cur, "Class must be", func(cur realm) { Awaken(cur, "Bob", itoa(-1)) })
	uassert.Equal(t, 1, hunters.Size())
}

func TestNotAwakened(cur realm, t *testing.T) {
	reset()
	testing.SetRealm(testing.NewUserRealm(user("ghost")))
	uassert.AbortsContains(t, cur, "not awakened", func(cur realm) { AddQuest(cur, "Read", itoa(1), itoa(1)) })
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
	Awaken(cross(cur), "alice", classNames[ClassFighter])
	uassert.AbortsContains(t, cur, "title must be", func(cur realm) { AddQuest(cur, "ab", itoa(1), itoa(0)) })
	uassert.AbortsContains(t, cur, "title must be", func(cur realm) { AddQuest(cur, strings.Repeat("x", 81), itoa(1), itoa(0)) })
	uassert.AbortsContains(t, cur, "title must be", func(cur realm) { AddQuest(cur, "bad\nline", itoa(1), itoa(0)) })
	uassert.AbortsContains(t, cur, "Difficulty", func(cur realm) { AddQuest(cur, "Run 5k", itoa(0), itoa(0)) })
	uassert.AbortsContains(t, cur, "Difficulty", func(cur realm) { AddQuest(cur, "Run 5k", itoa(4), itoa(0)) })
	uassert.AbortsContains(t, cur, "Stat must be", func(cur realm) { AddQuest(cur, "Run 5k", itoa(1), itoa(5)) })

	for i := 0; i < MaxOpenQuests; i++ {
		AddQuest(cross(cur), "Quest number", itoa(1), itoa(0))
	}
	uassert.Equal(t, MaxOpenQuests, len(getHunter(a).OpenQuests))
	uassert.AbortsContains(t, cur, "Quest log full", func(cur realm) { AddQuest(cur, "One too many", itoa(1), itoa(0)) })

	// abandoning frees a slot
	AbandonQuest(cross(cur), 1)
	uassert.Equal(t, MaxOpenQuests-1, len(getHunter(a).OpenQuests))
	uassert.Equal(t, QuestAbandoned, getQuest(1).Status)
	AddQuest(cross(cur), "Back in", itoa(1), itoa(0))
	uassert.Equal(t, MaxOpenQuests, len(getHunter(a).OpenQuests))
}

func TestDamageMath(cur realm, t *testing.T) {
	reset()
	a := user("mage")
	testing.SetRealm(testing.NewUserRealm(a))
	Awaken(cross(cur), "mage", classNames[ClassMage])
	q1 := AddQuest(cross(cur), "Study Gno for 2 hours", itoa(3), itoa(StatINT))
	q2 := AddQuest(cross(cur), "Push-ups", itoa(1), itoa(StatSTR))
	q3 := AddQuest(cross(cur), "Groceries", itoa(2), itoa(StatAGI))

	// first quest of day: 50 base + 5 affinity + streak(1)*2 = 57
	msg := CompleteQuest(cross(cur), itoa(q1), "Finished chapter 3")
	h := getHunter(a)
	uassert.Equal(t, 57, h.XP)
	uassert.Equal(t, 13, h.Stats[StatINT])
	uassert.True(t, strings.Contains(msg, "+57 XP"), msg)
	uassert.True(t, strings.Contains(msg, "INT +3"), msg)
	uassert.Equal(t, 57, getQuest(q1).Damage)
	uassert.Equal(t, "Finished chapter 3", getQuest(q1).Proof)

	// second quest same day: 10 base, no affinity, no streak bonus
	CompleteQuest(cross(cur), itoa(q2), "")
	uassert.Equal(t, 67, h.XP)
	uassert.Equal(t, 11, h.Stats[StatSTR])

	// third: 25 base
	msg = CompleteQuest(cross(cur), itoa(q3), "")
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
	Awaken(cross(cur), "fighter", classNames[ClassFighter])
	getHunter(a).EchoCount = 15
	q := AddQuest(cross(cur), "Write notes", itoa(1), itoa(StatINT))
	CompleteQuest(cross(cur), itoa(q), "")
	// 10 base + 10 echo cap + 2 streak, no affinity
	uassert.Equal(t, 22, getHunter(a).XP)
}

func TestLevelUpMessage(cur realm, t *testing.T) {
	reset()
	a := user("climber")
	testing.SetRealm(testing.NewUserRealm(a))
	Awaken(cross(cur), "climber", classNames[ClassFighter])
	getHunter(a).XP = 90
	q := AddQuest(cross(cur), "Gym session", itoa(1), itoa(StatSTR))
	msg := CompleteQuest(cross(cur), itoa(q), "")
	uassert.True(t, strings.Contains(msg, "LEVEL UP! Level 2"), msg)
}

func TestStreak(cur realm, t *testing.T) {
	reset()
	a := user("streaker")
	testing.SetRealm(testing.NewUserRealm(a))
	Awaken(cross(cur), "streaker", classNames[ClassHealer])
	h := getHunter(a)

	q := AddQuest(cross(cur), "Drink water", itoa(1), itoa(StatVIT))
	CompleteQuest(cross(cur), itoa(q), "")
	uassert.Equal(t, 1, h.Streak)

	nextDays(1)
	testing.SetRealm(testing.NewUserRealm(user("streaker")))
	q = AddQuest(cross(cur), "Drink water", itoa(1), itoa(StatVIT))
	CompleteQuest(cross(cur), itoa(q), "")
	uassert.Equal(t, 2, h.Streak)
	uassert.Equal(t, 2, h.BestStreak)

	// skip a whole day: streak resets, best stays
	nextDays(2)
	testing.SetRealm(testing.NewUserRealm(user("streaker")))
	q = AddQuest(cross(cur), "Drink water", itoa(1), itoa(StatVIT))
	CompleteQuest(cross(cur), itoa(q), "")
	uassert.Equal(t, 1, h.Streak)
	uassert.Equal(t, 2, h.BestStreak)

	// streak bonus caps at +10 (streak 5+)
	h.Streak = 9
	h.LastDay = today() - 1
	xpBefore := h.XP
	q = AddQuest(cross(cur), "Drink water", itoa(1), itoa(StatSTR))
	CompleteQuest(cross(cur), itoa(q), "")
	uassert.Equal(t, 10, h.Streak)
	uassert.Equal(t, xpBefore+10+10, h.XP)
}

func TestCompleteRules(cur realm, t *testing.T) {
	reset()
	testing.SetRealm(testing.NewUserRealm(user("alice")))
	Awaken(cross(cur), "alice", classNames[ClassFighter])
	qa := AddQuest(cross(cur), "Alice quest", itoa(1), itoa(0))
	testing.SetRealm(testing.NewUserRealm(user("bob")))
	Awaken(cross(cur), "bob", classNames[ClassFighter])
	qb := AddQuest(cross(cur), "Bob quest", itoa(1), itoa(0))

	uassert.AbortsContains(t, cur, "not your quest", func(cur realm) { CompleteQuest(cur, itoa(qa), "") })
	uassert.AbortsContains(t, cur, "not your quest", func(cur realm) { AbandonQuest(cur, qa) })
	uassert.AbortsContains(t, cur, "Quest not found", func(cur realm) { CompleteQuest(cur, itoa(999), "") })
	uassert.AbortsContains(t, cur, "Proof note", func(cur realm) { CompleteQuest(cur, itoa(qb), strings.Repeat("p", 141)) })

	CompleteQuest(cross(cur), itoa(qb), strings.Repeat("p", 140))
	uassert.AbortsContains(t, cur, "not open", func(cur realm) { CompleteQuest(cur, itoa(qb), "") })
	uassert.AbortsContains(t, cur, "not open", func(cur realm) { AbandonQuest(cur, qb) })

	qc := AddQuest(cross(cur), "Abandon me", itoa(1), itoa(0))
	AbandonQuest(cross(cur), qc)
	uassert.AbortsContains(t, cur, "not open", func(cur realm) { CompleteQuest(cur, itoa(qc), "") })
}

func TestDailyCap(cur realm, t *testing.T) {
	reset()
	a := user("grinder")
	testing.SetRealm(testing.NewUserRealm(a))
	Awaken(cross(cur), "grinder", classNames[ClassAssassin])
	ids := []int{}
	for i := 0; i < 12; i++ {
		ids = append(ids, AddQuest(cross(cur), "Tiny task", itoa(1), itoa(StatAGI)))
	}
	for i := 0; i < MaxDailyCompletes; i++ {
		CompleteQuest(cross(cur), itoa(ids[i]), "")
	}
	uassert.AbortsContains(t, cur, "Daily limit", func(cur realm) { CompleteQuest(cur, itoa(ids[10]), "") })

	// new day resets the cap
	nextDays(1)
	testing.SetRealm(testing.NewUserRealm(user("grinder")))
	CompleteQuest(cross(cur), itoa(ids[10]), "")
	uassert.Equal(t, 1, getHunter(a).TodayCount)
	uassert.Equal(t, 11, getHunter(a).QuestsDone)
}

// ---------- daily quest ----------

func TestDailyQuest(cur realm, t *testing.T) {
	reset()
	a := user("daily")
	testing.SetRealm(testing.NewUserRealm(a))
	Awaken(cross(cur), "daily", classNames[ClassRanger])
	h := getHunter(a)
	uassert.AbortsContains(t, cur, "not complete: 0/3", func(cur realm) { ClaimDailyReward(cur) })
	for i := 0; i < 2; i++ {
		q := AddQuest(cross(cur), "Daily task", itoa(1), itoa(StatSEN))
		CompleteQuest(cross(cur), itoa(q), "")
	}
	uassert.AbortsContains(t, cur, "not complete: 2/3", func(cur realm) { ClaimDailyReward(cur) })

	q := AddQuest(cross(cur), "Daily task", itoa(1), itoa(StatSEN))
	CompleteQuest(cross(cur), itoa(q), "")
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
	Awaken(cross(cur), "leader", classNames[ClassFighter])
	gid := CreateGuild(cross(cur), "Night Owls")
	uassert.Equal(t, 1, gid)
	uassert.AbortsContains(t, cur, "already in a Guild", func(cur realm) { CreateGuild(cur, "Another") })
	uassert.AbortsContains(t, cur, "already in a Guild", func(cur realm) { JoinGuild(cur, gid) })

	testing.SetRealm(testing.NewUserRealm(user("badname")))
	Awaken(cross(cur), "badname", classNames[ClassFighter])
	uassert.AbortsContains(t, cur, "Guild name", func(cur realm) { CreateGuild(cur, "No") })
	uassert.AbortsContains(t, cur, "Guild name", func(cur realm) { CreateGuild(cur, "<script>") })
	uassert.AbortsContains(t, cur, "Guild not found", func(cur realm) { JoinGuild(cur, 42) })

	names := []string{"mem1", "mem2", "mem3", "mem4", "mem5", "mem6", "mem7"}
	for _, n := range names {
		testing.SetRealm(testing.NewUserRealm(user(n)))
		Awaken(cross(cur), n, classNames[ClassMage])
		JoinGuild(cross(cur), gid)
	}
	uassert.Equal(t, MaxGuildMembers, len(getGuild(gid).Members))
	testing.SetRealm(testing.NewUserRealm(user("late")))
	Awaken(cross(cur), "late", classNames[ClassMage])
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
	Awaken(cross(cur), "alice", classNames[ClassMage])
	gid := CreateGuild(cross(cur), "Gate Breakers")
	b := user("bob")
	testing.SetRealm(testing.NewUserRealm(b))
	Awaken(cross(cur), "bob", classNames[ClassFighter])
	JoinGuild(cross(cur), gid)
	g := getGuild(gid)
	uassert.Equal(t, 300, g.BossHP())
	uassert.Equal(t, "E", g.GateRank())
	uassert.Equal(t, "Procrastination Ogre", g.BossName())

	// alice: 57 (first of day) + 55 + 55 + 55 = 222 damage
	testing.SetRealm(testing.NewUserRealm(user("alice")))
	q := AddQuest(cross(cur), "Hard study", itoa(3), itoa(StatINT))
	msg := CompleteQuest(cross(cur), itoa(q), "")
	uassert.True(t, strings.Contains(msg, "Gate boss HP: 243/300"), msg)
	for i := 0; i < 3; i++ {
		q = AddQuest(cross(cur), "Hard study", itoa(3), itoa(StatINT))
		CompleteQuest(cross(cur), itoa(q), "")
	}
	uassert.Equal(t, 222, g.Damage)

	// bob: 50 + 5 + 2 = 57 -> 279, then 55 -> clears
	bobXPBefore := getHunter(b).XP
	testing.SetRealm(testing.NewUserRealm(user("bob")))
	q = AddQuest(cross(cur), "Heavy lift", itoa(3), itoa(StatSTR))
	CompleteQuest(cross(cur), itoa(q), "")
	q = AddQuest(cross(cur), "Heavy lift", itoa(3), itoa(StatSTR))
	msg = CompleteQuest(cross(cur), itoa(q), "")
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
	q = AddQuest(cross(cur), "Light", itoa(1), itoa(StatINT))
	CompleteQuest(cross(cur), itoa(q), "")
	uassert.Equal(t, 11, g.Damage)
}

func TestSoloNoGateDamage(cur realm, t *testing.T) {
	reset()
	a := user("lonewolf")
	testing.SetRealm(testing.NewUserRealm(a))
	Awaken(cross(cur), "lonewolf", classNames[ClassRanger])
	q := AddQuest(cross(cur), "Solo task", itoa(2), itoa(StatSEN))
	msg := CompleteQuest(cross(cur), itoa(q), "")
	uassert.False(t, strings.Contains(msg, "Gate boss"), msg)
	uassert.Equal(t, 25+5+2, getHunter(a).XP)
}

// ---------- witness ----------

func TestWitness(cur realm, t *testing.T) {
	reset()
	a := user("alice")
	testing.SetRealm(testing.NewUserRealm(a))
	Awaken(cross(cur), "alice", classNames[ClassMage])
	gid := CreateGuild(cross(cur), "Witnesses")
	qOpen := AddQuest(cross(cur), "Still open", itoa(1), itoa(StatINT))
	qDone := AddQuest(cross(cur), "Done task", itoa(1), itoa(StatINT))
	CompleteQuest(cross(cur), itoa(qDone), "pic in group chat")
	uassert.AbortsContains(t, cur, "own quest", func(cur realm) { WitnessQuest(cur, qDone) })

	testing.SetRealm(testing.NewUserRealm(user("outsider")))
	Awaken(cross(cur), "outsider", classNames[ClassMage])
	uassert.AbortsContains(t, cur, "same Guild", func(cur realm) { WitnessQuest(cur, qDone) })

	testing.SetRealm(testing.NewUserRealm(user("bob")))
	Awaken(cross(cur), "bob", classNames[ClassFighter])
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
	Awaken(cross(cur), "carol", classNames[ClassHealer])
	JoinGuild(cross(cur), gid)
	WitnessQuest(cross(cur), qDone)
	uassert.Equal(t, 2, len(getQuest(qDone).Witnesses))
}

// ---------- render ----------

func TestRender(cur realm, t *testing.T) {
	reset()
	home := Render("")
	uassert.True(t, strings.Contains(home, "data:image/svg+xml;base64,"), "hero svg")
	uassert.True(t, strings.Contains(home, `<gno-form exec="Awaken">`), "awaken form")
	uassert.True(t, strings.Contains(home, `<gno-form path="hunter">`), "find form")
	uassert.True(t, strings.Contains(home, "No Hunters yet"), "empty leaderboard")

	a := user("Ayorinde")
	testing.SetRealm(testing.NewUserRealm(a))
	Awaken(cross(cur), "Ayorinde", "Mage - INT, study / code")
	CreateGuild(cross(cur), "Lagos Hunters")
	q := AddQuest(cross(cur), `Ship *bold* | pipe [link](x) "quoted"`, "Medium (25 XP)", "INT - study / code")
	AddQuest(cross(cur), "Open quest", "Easy (10 XP)", "STR - body / workout")
	CompleteQuest(cross(cur), itoa(q), "proof with | pipe and _under_")

	home = Render("")
	uassert.True(t, strings.Contains(home, "Ayorinde"), "leaderboard hunter")
	uassert.True(t, strings.Contains(home, "Lagos Hunters"), "leaderboard guild")

	hp := Render("hunter/" + a.String())
	uassert.True(t, strings.Contains(hp, "data:image/svg+xml;base64,"), "status card")
	uassert.True(t, strings.Contains(hp, `<gno-form exec="AddQuest">`), "add quest form")
	uassert.True(t, strings.Contains(hp, `<gno-form exec="CompleteQuest">`), "complete form")
	uassert.True(t, strings.Contains(hp, `value="#2 Open quest"`), "quest option")
	uassert.True(t, strings.Contains(hp, "[!TIP]"), "daily quest alert")
	uassert.True(t, strings.Contains(hp, "[!CAUTION]"), "guild alert")
	uassert.True(t, strings.Contains(hp, `\|`), "pipes escaped")
	uassert.True(t, strings.Contains(hp, `\*bold\*`), "markdown escaped")
	uassert.False(t, strings.Contains(hp, "| pipe [link](x)"), "raw title must not appear")
	uassert.True(t, strings.Contains(Render("hunter?addr="+a.String()), "status: E-Rank"), "find form route")

	gp := Render("guild/1")
	uassert.True(t, strings.Contains(gp, "data:image/svg+xml;base64,"), "gate card")
	uassert.True(t, strings.Contains(gp, `<gno-form exec="JoinGuild">`), "join form")
	uassert.True(t, strings.Contains(gp, "WitnessQuest"), "witness link")

	help := Render("help")
	uassert.True(t, strings.Contains(help, "How to play"), "help")
	uassert.True(t, strings.Contains(help, "15,300"), "rank table")

	bad := Render("guild/<script>alert(1)</script>")
	uassert.True(t, strings.Contains(bad, "Gate not found"), "error page")
	uassert.False(t, strings.Contains(bad, "<script>"), "path not echoed")
	uassert.True(t, strings.Contains(Render("nope"), "Gate not found"), "unknown path")
	uassert.True(t, strings.Contains(Render("hunter/g1nobody"), "Hunter not found"), "unknown hunter")
	uassert.True(t, strings.Contains(Render("hunter?addr=g1nobody"), "Hunter not found"), "unknown hunter query")
	uassert.True(t, strings.Contains(Render("guild/99"), "Gate not found"), "unknown guild")
}

func TestSVGSafe(t *testing.T) {
	h := &Hunter{Name: "Abcdefghijklmnopqrstuvwx", XP: 15300, BestStreak: 9, EchoCount: 12}
	card := statusCard(h)
	uassert.True(t, strings.HasPrefix(card, "![Abcdefghijklmnopqrstuvwx status: S-Rank, level 18](data:image/svg+xml;base64,"), card[:60])
	uassert.Equal(t, "&lt;b&gt; &amp; &quot;x&quot; &#39;y&#39;", esc(`<b> & "x" 'y'`))
	uassert.Equal(t, "Ship bold  pipe linkx quoted", optionLabel(`Ship *bold* | pipe [link](x) "quoted"`, 40))
	uassert.Equal(t, "abc", optionLabel("abcdef", 3))
}

func TestBase64AndQuery(t *testing.T) {
	uassert.Equal(t, "", b64([]byte("")))
	uassert.Equal(t, "Zg==", b64([]byte("f")))
	uassert.Equal(t, "Zm8=", b64([]byte("fo")))
	uassert.Equal(t, "Zm9v", b64([]byte("foo")))
	uassert.Equal(t, "Zm9vYmFy", b64([]byte("foobar")))
	uassert.Equal(t, "4pyF", b64([]byte("✅")))
	uassert.Equal(t, "g1abc", queryAddr("addr=g1abc"))
	uassert.Equal(t, "g1abc", queryAddr("x=1&addr=g1abc"))
	uassert.Equal(t, "", queryAddr("x=1"))
}

func TestParsers(cur realm, t *testing.T) {
	uassert.Equal(t, ClassMage, parseClass("Mage - INT, study / code"))
	uassert.Equal(t, ClassRanger, parseClass("4"))
	uassert.Equal(t, ClassHealer, parseClass(" healer "))
	uassert.Equal(t, 3, parseDifficulty("Hard (50 XP)"))
	uassert.Equal(t, 1, parseDifficulty("easy"))
	uassert.Equal(t, 2, parseDifficulty("2"))
	uassert.Equal(t, StatVIT, parseStat("VIT - health / habits"))
	uassert.Equal(t, StatSEN, parseStat("4"))
	uassert.Equal(t, 12, parseQuestRef("#12 Call mum"))
	uassert.Equal(t, 7, parseQuestRef("7"))
	uassert.PanicsContains(t, cur, "Class must be", func() { parseClass("Wizard") })
	uassert.PanicsContains(t, cur, "Difficulty must be", func() { parseDifficulty("Extreme") })
	uassert.PanicsContains(t, cur, "Stat must be", func() { parseStat("LUK") })
	uassert.PanicsContains(t, cur, "Quest not found", func() { parseQuestRef("#abc") })
}

func TestRelativeLinks(t *testing.T) {
	uassert.Equal(t, "./rankup", baseFor(""))
	uassert.Equal(t, "./rankup", baseFor("help"))
	uassert.Equal(t, "./rankup", baseFor("hunter?addr=g1/x"))
	uassert.Equal(t, "../rankup", baseFor("hunter/g1abc"))
	uassert.Equal(t, "../rankup", baseFor("guild/1"))
	uassert.True(t, strings.Contains(Render("guild/99"), "](../rankup)"), "error page link")
	uassert.True(t, strings.Contains(Render("help"), "](./rankup)"), "help page link")
}

func TestGetters(cur realm, t *testing.T) {
	reset()
	uassert.Equal(t, "", GetHunter(testutils.TestAddress("nobody")))
	uassert.Equal(t, "", GetGuild(1))
	a := user("getter")
	testing.SetRealm(testing.NewUserRealm(a))
	Awaken(cross(cur), "getter", classNames[ClassMage])
	CreateGuild(cross(cur), "Getters")
	uassert.True(t, strings.Contains(GetHunter(a), "getter | Mage | Lv 1 | E-Rank"), GetHunter(a))
	uassert.True(t, strings.Contains(GetGuild(1), "Getters | members 1"), GetGuild(1))
	uassert.True(t, strings.Contains(Stats(), "hunters 1 | guilds 1"), Stats())
}
