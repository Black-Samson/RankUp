// Package rankup is a real-life to-do list run by an anime-inspired
// Hunter System. Awaken as an E-Rank Hunter, finish real tasks (quests)
// to gain XP and stats, clear the Daily Quest, join a Guild to clear
// Gates (boss fights) together, and collect an Echo from every boss.
//
// No website: the Render() pages on gnoweb are the whole app.
// No coins, no escrow, no admin powers.
package rankup

import (
	"strconv"
	"strings"
	"time"

	"gno.land/p/nt/avl/v0"
)

// ---------- constants ----------

const (
	MaxOpenQuests     = 20
	MaxDailyCompletes = 10
	MaxGuildMembers   = 8
	MaxEchoesListed   = 20
	MaxRecent         = 10
	DailyQuestTarget  = 3
	DailyRewardXP     = 30
	GateClearXP       = 25
	WitnessXP         = 5
	MaxEchoPower      = 10
	MaxProofLen       = 140
	SecondsPerDay     = 86400
)

const (
	StatSTR = iota
	StatINT
	StatAGI
	StatVIT
	StatSEN
	numStats
)

const (
	ClassFighter = iota
	ClassMage
	ClassAssassin
	ClassHealer
	ClassRanger
	numClasses
)

const (
	QuestOpen = iota
	QuestDone
	QuestAbandoned
)

var (
	statNames  = [numStats]string{"STR", "INT", "AGI", "VIT", "SEN"}
	statHints  = [numStats]string{"body / workout", "study / code", "errands / speed", "health / habits", "create / social"}
	classNames = [numClasses]string{"Fighter", "Mage", "Assassin", "Healer", "Ranger"}
	// class affinity: Fighter->STR, Mage->INT, Assassin->AGI, Healer->VIT, Ranger->SEN
	classAffinity = [numClasses]int{StatSTR, StatINT, StatAGI, StatVIT, StatSEN}
	baseDamage    = [4]int{0, 10, 25, 50}
	gateRanks     = []string{"E", "D", "C", "B", "A", "S"}
	bossNames     = []string{
		"Procrastination Ogre",
		"Inbox Hydra",
		"Deadline Dragon",
		"Couch Potato Golem",
		"Notification Imp King",
		"Laundry Leviathan",
		"Bugbear of Unfinished Code",
		"Snooze Button Spectre",
	}
)

// ---------- types ----------

type Quest struct {
	ID         int
	Owner      address
	Title      string
	Difficulty int
	Stat       int
	Status     int
	Proof      string
	Damage     int
	DoneDay    int64
	Witnesses  []address
}

type Hunter struct {
	Addr         address
	Name         string
	Class        int
	XP           int
	Stats        [numStats]int
	QuestsDone   int
	WitnessesGot int
	Streak       int
	BestStreak   int
	LastDay      int64 // last UTC day with a completion (-1 = never)
	TodayDay     int64 // UTC day that TodayCount refers to
	TodayCount   int
	ClaimedDay   int64 // UTC day the Daily Quest reward was claimed (-1 = never)
	GuildID      int
	EchoCount    int
	Echoes       []string // latest MaxEchoesListed
	GatesCleared int
	OpenQuests   []int
	RecentDone   []int // latest MaxRecent quest IDs
	JoinedDay    int64
}

type Guild struct {
	ID           int
	Name         string
	Founder      address
	Members      []address
	BossLevel    int
	Damage       int
	GatesCleared int
	TotalDamage  int
	Recent       []int // latest MaxRecent quest IDs completed by members
}

// ---------- state ----------

var (
	hunters     avl.Tree // address string -> *Hunter
	quests      avl.Tree // padded quest ID -> *Quest
	guilds      avl.Tree // padded guild ID -> *Guild
	hunterOrder []address
	guildCount  int
	questCount  int

	totalCompleted int
	totalGates     int
	totalEchoes    int
)

// ---------- helpers ----------

func today() int64 {
	return time.Now().Unix() / SecondsPerDay
}

func padID(id int) string {
	s := strconv.Itoa(id)
	for len(s) < 10 {
		s = "0" + s
	}
	return s
}

func getHunter(addr address) *Hunter {
	v := hunters.Get(addr.String())
	if v == nil {
		return nil
	}
	return v.(*Hunter)
}

func mustHunter(addr address) *Hunter {
	h := getHunter(addr)
	if h == nil {
		panic("[SYSTEM] You have not awakened yet. Call Awaken first.")
	}
	return h
}

func getQuest(id int) *Quest {
	v := quests.Get(padID(id))
	if v == nil {
		return nil
	}
	return v.(*Quest)
}

func mustQuest(id int) *Quest {
	q := getQuest(id)
	if q == nil {
		panic("[SYSTEM] Quest not found.")
	}
	return q
}

func getGuild(id int) *Guild {
	v := guilds.Get(padID(id))
	if v == nil {
		return nil
	}
	return v.(*Guild)
}

func mustGuild(id int) *Guild {
	g := getGuild(id)
	if g == nil {
		panic("[SYSTEM] Guild not found.")
	}
	return g
}

// validName allows letters, digits, spaces, '-', '_' and '.'.
// Keeping names simple means they are always safe to show on gnoweb.
func validName(s string, min, max int) bool {
	if len(s) < min || len(s) > max {
		return false
	}
	if strings.TrimSpace(s) != s {
		return false
	}
	for _, c := range s {
		ok := (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
			(c >= '0' && c <= '9') || c == ' ' || c == '-' || c == '_' || c == '.'
		if !ok {
			return false
		}
	}
	return true
}

// validText checks free text length and rejects control characters.
func validText(s string, min, max int) bool {
	if len(s) < min || len(s) > max {
		return false
	}
	for _, c := range s {
		if c < 32 || c == 127 {
			return false
		}
	}
	return true
}

func removeInt(list []int, v int) []int {
	out := make([]int, 0, len(list))
	for _, x := range list {
		if x != v {
			out = append(out, x)
		}
	}
	return out
}

func pushRecent(list []int, v int, max int) []int {
	list = append(list, v)
	if len(list) > max {
		list = list[len(list)-max:]
	}
	return list
}

// rollDay resets the per-day counter when a new UTC day starts.
func (h *Hunter) rollDay(day int64) {
	if h.TodayDay != day {
		h.TodayDay = day
		h.TodayCount = 0
	}
}

// callerOf returns the direct caller of a crossing function, guarded by
// cur.IsCurrent() as the Gno security guide recommends.
func callerOf(cur realm) address {
	if !cur.IsCurrent() {
		panic("[SYSTEM] spoofed realm")
	}
	return cur.Previous().Address()
}

// ---------- level / rank / titles (derived, never stored) ----------

// XPForLevel is the total XP needed to reach a level: 50 x L x (L-1).
// Lv2 = 100, Lv3 = 300, Lv5 = 1,000, Lv8 = 2,800, Lv12 = 6,600, Lv18 = 15,300.
func XPForLevel(level int) int {
	if level <= 1 {
		return 0
	}
	return 50 * level * (level - 1)
}

// LevelFromXP returns the level reached with the given total XP.
func LevelFromXP(xp int) int {
	level := 1
	for XPForLevel(level+1) <= xp {
		level++
	}
	return level
}

// RankForLevel maps level to Hunter Rank: E=Lv1, D=Lv3, C=Lv5, B=Lv8, A=Lv12, S=Lv18.
func RankForLevel(level int) string {
	switch {
	case level >= 18:
		return "S"
	case level >= 12:
		return "A"
	case level >= 8:
		return "B"
	case level >= 5:
		return "C"
	case level >= 3:
		return "D"
	}
	return "E"
}

func (h *Hunter) Level() int   { return LevelFromXP(h.XP) }
func (h *Hunter) Rank() string { return RankForLevel(h.Level()) }

// Title returns the highest title the Hunter has earned.
func (h *Hunter) Title() string {
	switch {
	case h.Rank() == "S":
		return "Sovereign of Discipline"
	case h.BestStreak >= 7:
		return "Unbroken"
	case h.EchoCount >= 3:
		return "Echo Keeper"
	case h.GatesCleared >= 1:
		return "Gate Crasher"
	case h.BestStreak >= 3:
		return "Daily Grinder"
	}
	return "Fresh Awakener"
}

// Titles returns every title the Hunter has earned, lowest first.
func (h *Hunter) Titles() []string {
	out := []string{"Fresh Awakener"}
	if h.BestStreak >= 3 {
		out = append(out, "Daily Grinder")
	}
	if h.GatesCleared >= 1 {
		out = append(out, "Gate Crasher")
	}
	if h.EchoCount >= 3 {
		out = append(out, "Echo Keeper")
	}
	if h.BestStreak >= 7 {
		out = append(out, "Unbroken")
	}
	if h.Rank() == "S" {
		out = append(out, "Sovereign of Discipline")
	}
	return out
}

// ---------- gates ----------

// GateRank cycles E, D, C, B, A, S by gates already cleared.
func (g *Guild) GateRank() string { return gateRanks[g.GatesCleared%len(gateRanks)] }

func (g *Guild) BossName() string { return bossNames[g.GatesCleared%len(bossNames)] }

// BossHP scales with boss level and guild size (min 2), so a solo
// guild cannot clear a Gate in one afternoon: 150 x level x max(2, members).
func (g *Guild) BossHP() int {
	n := len(g.Members)
	if n < 2 {
		n = 2
	}
	return 150 * g.BossLevel * n
}

func (g *Guild) isMember(addr address) bool {
	for _, m := range g.Members {
		if m == addr {
			return true
		}
	}
	return false
}

// ---------- public actions (transactions) ----------

// Awaken registers the caller as an E-Rank Hunter.
// name: 3-24 chars (letters, digits, space, - _ .).
// class: 0=Fighter, 1=Mage, 2=Assassin, 3=Healer, 4=Ranger.
func Awaken(cur realm, name string, class int) string {
	caller := callerOf(cur)
	if getHunter(caller) != nil {
		panic("[SYSTEM] You have already awakened.")
	}
	if !validName(name, 3, 24) {
		panic("[SYSTEM] Name must be 3-24 chars: letters, digits, space, - _ .")
	}
	if class < 0 || class >= numClasses {
