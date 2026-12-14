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
