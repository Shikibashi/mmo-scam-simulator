extends RefCounted
## Design definitions copied into a campaign by Campaign.new_campaign.

const STUDIO := "Minutehand Interactive"
const GAME := "Parish of Stars"

const FOUNDERS := [
	{"id": "engineer", "name": "The Engineer", "description": "The prototype works if you leave the inventory closed. You know why.", "benefit": "Better opening prototype and lower technical debt."},
	{"id": "promoter", "name": "The Promoter", "description": "You've built an excellent relationship with an industry that has never seen your build.", "benefit": "More opening backers and public attention."},
	{"id": "producer", "name": "The Producer", "description": "You budgeted for the launch party under incident response.", "benefit": "More opening cash and a calmer team."}
]

const DIFFICULTIES := [
	{"id": "forgiving", "name": "Patient Capital", "description": "More runway and a market inclined to hear you out."},
	{"id": "standard", "name": "Market Rate", "description": "Payroll clears on time if you manage to pay it."},
	{"id": "brutal", "name": "Hostile Market", "description": "Tighter reserves, weaker demand, and less patience for variance."}
]

const SCENARIOS := [
	{"id": "main", "name": "Founding Round", "description": "Take a prototype and an overcommitted pitch into the founding campaign.", "unlock": 0},
	{"id": "after_the_leak", "name": "After the Leak", "description": "The founding pitch has already escaped the building. Your staff and backers disagree about which version was confidential.", "unlock": 1},
	{"id": "credit_crunch", "name": "Credit Crunch", "description": "The market closed overnight. Your next board meeting is in a room leased by the hour.", "unlock": 2}
]

const MODIFIERS := [
	{"id": "none", "name": "Standard Terms", "description": "Play using the scenario's normal rules."},
	{"id": "no_overtime", "name": "Hours on Record", "description": "The studio works regular hours. Plan deadlines around the capacity you can sustain."},
	{"id": "hot_market", "name": "Everyone Is Hiring", "description": "MMOs are selling again. The people who know how to make them have noticed."}
]

const FEATURES := [
	{"id": "netcode", "name": "Live Servers", "description": "Two players should be able to disagree about the same inventory in real time.", "work": 48, "required": 48, "core": true, "prerequisites": []},
	{"id": "world", "name": "The First Province", "description": "A starter region with enough roads to make walking look intentional.", "work": 38, "required": 38, "core": true, "prerequisites": []},
	{"id": "combat", "name": "Combat and Talents", "description": "Three combat roles, a talent system, and enemies capable of noticing both.", "work": 35, "required": 35, "core": true, "prerequisites": []},
	{"id": "quests", "name": "The Parish Chronicle", "description": "A main quest with a beginning, a consequence, and a memorial that remembers the right person.", "work": 42, "required": 42, "core": true, "prerequisites": ["world"]},
	{"id": "economy", "name": "Crafting and Trade", "description": "Accounts, crafting, and a market that conserves the amount of silver in a purse.", "work": 33, "required": 33, "core": true, "prerequisites": ["netcode"]},
	{"id": "tooling", "name": "Build and Support Tools", "description": "Repeatable releases, usable diagnostics, and a way to remove a horse from an account without deleting the account.", "work": 31, "required": 31, "core": true, "prerequisites": []},
	{"id": "housing", "name": "Shared Housing", "description": "Player-owned homes with invited guests, locks, and a tax office that knows where everyone lives.", "work": 45, "required": 45, "core": false, "prerequisites": ["world", "netcode"]},
	{"id": "weather", "name": "Living Weather", "description": "Weather that affects play across a whole province. The concept artist has already drawn the insurance office.", "work": 34, "required": 34, "core": false, "prerequisites": ["world"]},
	{"id": "caravans", "name": "Persistent Caravans", "description": "Merchants cross the map on schedules and keep those schedules after a server restart.", "work": 41, "required": 41, "core": false, "prerequisites": ["economy", "quests"]},
	{"id": "ecology", "name": "Reactive Ecology", "description": "Wildlife remembers how a region was treated. Your marketing department has called this forgiveness.", "work": 51, "required": 51, "core": false, "prerequisites": ["world", "tooling"]}
]

const STAFF := [
	{"id": "marta", "name": "Marta Bellwether", "role": "Lead engineer", "skill": 13, "morale": 72, "voice": "Writes estimates in complete sentences because screenshots of the spreadsheet keep appearing in the pitch deck."},
	{"id": "heath", "name": "Heath Nettle", "role": "Systems engineer", "skill": 10, "morale": 68, "voice": "Stays late for real incidents. Refers to voluntary presentations by their ticket number."},
	{"id": "suri", "name": "Suri Fenwick", "role": "Producer", "skill": 9, "morale": 77, "voice": "Can reconcile three calendars and remember every time someone called the fourth one aspirational."},
	{"id": "len", "name": "Len Vann", "role": "Community lead", "skill": 7, "morale": 71, "voice": "Used to run an unpaid guild with actual grievance procedures."},
	{"id": "della", "name": "Della Wren", "role": "QA lead", "skill": 11, "morale": 76, "voice": "Marks issues reproducible and refuses to sit on the release readiness panel until somebody reads them."},
	{"id": "nikki", "name": "Nikki Brackett", "role": "Tools engineer", "skill": 12, "morale": 70, "voice": "Needs three uninterrupted afternoons. Has been offered a branded water bottle."},
	{"id": "anika", "name": "Anika Purl", "role": "World designer", "skill": 10, "morale": 75, "voice": "Built the first town to be lived in. Has asked twice who owns the night sky."},
	{"id": "merritt", "name": "Jo Merritt", "role": "Support specialist", "skill": 8, "morale": 80, "voice": "Keeps a separate queue for people who have been told their ticket is closed."}
]

const CREATORS := [
	{"id": "vesper", "name": "Iona Vesper", "archetype": "The unquestioning superfan", "description": "Maintains the original campaign timeline and corrects it when the studio resurfaces an old promise. Her viewers are founders in every sense except the legal one.", "reach": 46, "trust": 78, "credibility": 42, "audience": "founders", "allegiance": "loyal", "rival": "quill", "outlet": "Vesper's Window"},
	{"id": "quill", "name": "Bram Quill", "archetype": "The professional contrarian", "description": "Builds a living out of disagreeing with the strongest consensus in the room. He will defend a good patch if enough people have already condemned it.", "reach": 42, "trust": 37, "credibility": 56, "audience": "spectators", "allegiance": "neutral", "rival": "vesper", "outlet": "Minority Copy"},
	{"id": "rusk", "name": "Ada Rusk", "archetype": "The industry veteran", "description": "Shipped enough games to recognize the font used in a one-week slip. She'll lend a studio credibility when its staff can speak plainly.", "reach": 39, "trust": 50, "credibility": 86, "audience": "craft", "allegiance": "neutral", "rival": "gloss", "outlet": "Rusk's Build Notes"},
	{"id": "flint", "name": "Milo Flint", "archetype": "The outrage merchant", "description": "Measures a conversation by the number of cuts he can get out of it. His audience follows the conflict, whichever side is currently paying for lighting.", "reach": 68, "trust": 40, "credibility": 25, "audience": "spectators", "allegiance": "neutral", "rival": "trace", "outlet": "Flint in Frame"},
	{"id": "trace", "name": "Nessa Trace", "archetype": "The investigative journalist", "description": "Keeps verbatim copies of forecasts with the original publication dates. Usually calls for a comment even when the silence would be easier to write.", "reach": 37, "trust": 45, "credibility": 94, "audience": "accountability", "allegiance": "neutral", "rival": "flint", "outlet": "The Patch Record"},
	{"id": "vale", "name": "Oren Vale", "archetype": "The disgruntled former employee", "description": "His staff pass stopped working before anyone told him why. He still knows how much of the pitch was drawn on the back of an actual schedule.", "reach": 29, "trust": 28, "credibility": 66, "audience": "craft", "allegiance": "critical", "rival": "gloss", "outlet": "Exit Interview"},
	{"id": "gloss", "name": "Tamsin Gloss", "archetype": "The sponsored enthusiast", "description": "Runs a meticulous production. The part where she learns a feature is usually shot last.", "reach": 64, "trust": 61, "credibility": 40, "audience": "founders", "allegiance": "loyal", "rival": "rusk", "outlet": "Good First Impressions"},
	{"id": "morrow", "name": "Kit Morrow", "archetype": "The MMORPG nostalgia merchant", "description": "Collects old manuals and misses the years when the server went down at a known time. Practical social features can win him over.", "reach": 47, "trust": 53, "credibility": 63, "audience": "craft", "allegiance": "neutral", "rival": "quill", "outlet": "Second Character"}
]

const FACTIONS := [
	{"id": "founders", "name": "Founding Circle", "description": "Crowdfunding regulars who want the original vision and a visible place in it.", "size": 34, "trust": 68, "sentiment": 68},
	{"id": "craft", "name": "Workshop Regulars", "description": "Players and developers who judge the studio by its playable builds.", "size": 24, "trust": 56, "sentiment": 56},
	{"id": "spectators", "name": "Gallery Seats", "description": "An audience that follows the saga of the studio as closely as the fictional world.", "size": 24, "trust": 48, "sentiment": 48},
	{"id": "accountability", "name": "Receipt Keepers", "description": "Backers who organize around clear promises, useful answers, and refund outcomes.", "size": 18, "trust": 48, "sentiment": 48}
]

const RIVALS := [
	{"id": "northgale", "name": "Northgale Works", "game": "Cradle Harbour", "description": "A cautious team shipping the kind of small, working improvements that leave your comparative slides out of date.", "progress": 18, "pace": 4, "feature": "housing"},
	{"id": "silt_lantern", "name": "Silt Lantern", "game": "Fathom Ledger", "description": "A well-funded studio whose press office will happily provide the comparison your board requested.", "progress": 10, "pace": 6, "feature": "weather"}
]
