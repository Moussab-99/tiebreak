extends RefCounted
## Players and opponent levels. Ratings are this game's own estimates (0 to 100),
## not official figures. `perk` widens the timing window for a player's best shot.

const ABILITIES := ["forehand", "backhand", "serve", "slice", "drop", "lob", "volley", "speed", "stamina"]

const PLAYERS := [
	{
		"name": "Carlos Alcaraz", "id": "alcaraz", "short": "ALCARAZ", "about": "All-court attacker. Deadly drop shot.",
		"height": 1.83, "hand": 1.0, "two_handed": true, "kmh": 216.0, "spin": 1.10,
		"forehand": 96, "backhand": 88, "serve": 84, "slice": 87, "drop": 99, "lob": 88,
		"volley": 90, "speed": 98, "stamina": 94,
		"perk": {"drop": 1.6, "drop_volley": 1.4}, "attack": 0.60, "net": 0.35, "drops": 0.34, "slices": 0.12,
		"shirt": Color(0.95, 0.80, 0.25), "shorts": Color(0.12, 0.13, 0.17), "trim": Color(0.12, 0.13, 0.17),
		"skin": "olive", "hair_style": "short01", "hair": Color(0.13, 0.08, 0.05), "eyes": "brown", "brows": "eyebrow001", "kit": 0,
	},
	{
		"name": "Jannik Sinner", "id": "sinner", "short": "SINNER", "about": "Heavy, clean hitting from both sides.",
		"height": 1.91, "hand": 1.0, "two_handed": true, "kmh": 214.0, "spin": 1.0,
		"forehand": 97, "backhand": 97, "serve": 91, "slice": 77, "drop": 82, "lob": 80,
		"volley": 80, "speed": 93, "stamina": 90,
		"perk": {"flat": 1.35}, "attack": 0.62, "net": 0.14, "drops": 0.08, "slices": 0.07,
		"shirt": Color(0.93, 0.94, 0.95), "shorts": Color(0.20, 0.36, 0.28), "trim": Color(0.20, 0.42, 0.30),
		"skin": "fair", "hair_style": "short02", "hair": Color(0.55, 0.24, 0.09), "eyes": "brownlight", "brows": "eyebrow006", "kit": 1,
	},
	{
		"name": "Novak Djokovic", "id": "djokovic", "short": "DJOKOVIC", "about": "Best returner. Superb lob and defence.",
		"height": 1.88, "hand": 1.0, "two_handed": true, "kmh": 208.0, "spin": 1.0,
		"forehand": 91, "backhand": 97, "serve": 89, "slice": 86, "drop": 89, "lob": 97,
		"volley": 85, "speed": 90, "stamina": 90,
		"perk": {"return": 1.5, "lob": 1.4, "topspin_lob": 1.4}, "attack": 0.42, "net": 0.16, "drops": 0.14, "slices": 0.12,
		"shirt": Color(0.16, 0.27, 0.55), "shorts": Color(0.92, 0.93, 0.95), "trim": Color(0.92, 0.93, 0.95),
		"skin": "light", "hair_style": "short04", "hair": Color(0.12, 0.09, 0.07), "eyes": "brown", "brows": "eyebrow002", "kit": 2,
	},
	{
		"name": "Alexander Zverev", "id": "zverev", "short": "ZVEREV", "about": "Tall, big first serve, rock-solid backhand.",
		"height": 1.98, "hand": 1.0, "two_handed": true, "kmh": 223.0, "spin": 0.98,
		"forehand": 85, "backhand": 94, "serve": 94, "slice": 77, "drop": 75, "lob": 80,
		"volley": 78, "speed": 86, "stamina": 93,
		"perk": {"serve_flat": 1.3}, "attack": 0.40, "net": 0.12, "drops": 0.05, "slices": 0.08,
		"shirt": Color(0.12, 0.14, 0.18), "shorts": Color(0.75, 0.22, 0.20), "trim": Color(0.75, 0.22, 0.20),
		"skin": "light", "hair_style": "short03", "hair": Color(0.42, 0.28, 0.15), "eyes": "brownlight", "brows": "eyebrow003", "kit": 3,
	},
	{
		"name": "Ben Shelton", "id": "shelton", "short": "SHELTON", "about": "Left-handed. Huge serve, loves the net.",
		"height": 1.93, "hand": -1.0, "two_handed": true, "kmh": 238.0, "spin": 1.05,
		"forehand": 92, "backhand": 78, "serve": 99, "slice": 79, "drop": 79, "lob": 77,
		"volley": 87, "speed": 88, "stamina": 87,
		"perk": {"serve_flat": 1.5, "serve_kick": 1.4, "serve_slice": 1.4, "smash": 1.4}, "attack": 0.66, "net": 0.38, "drops": 0.08, "slices": 0.12,
		"shirt": Color(0.25, 0.62, 0.72), "shorts": Color(0.10, 0.12, 0.20), "trim": Color(0.95, 0.95, 0.95),
		"skin": "brown", "hair_style": "afro01", "hair": Color(0.06, 0.04, 0.03), "eyes": "brown", "brows": "eyebrow004", "kit": 1,
	},
	{
		"name": "Daniil Medvedev", "id": "medvedev", "short": "MEDVEDEV", "about": "Wall from deep. Flat, awkward, tireless.",
		"height": 1.98, "hand": 1.0, "two_handed": true, "kmh": 212.0, "spin": 0.82,
		"forehand": 85, "backhand": 94, "serve": 90, "slice": 80, "drop": 77, "lob": 84,
		"volley": 75, "speed": 92, "stamina": 97,
		"perk": {"flat": 1.2, "return": 1.25}, "attack": 0.30, "net": 0.08, "drops": 0.06, "slices": 0.10,
		"shirt": Color(0.90, 0.91, 0.93), "shorts": Color(0.18, 0.20, 0.42), "trim": Color(0.70, 0.18, 0.22),
		"skin": "fair", "hair_style": "short04", "hair": Color(0.36, 0.24, 0.14), "eyes": "bluegreen", "brows": "eyebrow006", "kit": 3,
	},
	{
		"name": "Taylor Fritz", "id": "fritz", "short": "FRITZ", "about": "Powerful serve and forehand.",
		"height": 1.96, "hand": 1.0, "two_handed": true, "kmh": 226.0, "spin": 0.98,
		"forehand": 93, "backhand": 88, "serve": 95, "slice": 75, "drop": 72, "lob": 76,
		"volley": 78, "speed": 82, "stamina": 87,
		"perk": {"serve_flat": 1.35, "flat": 1.15}, "attack": 0.58, "net": 0.12, "drops": 0.04, "slices": 0.07,
		"shirt": Color(0.74, 0.20, 0.24), "shorts": Color(0.93, 0.93, 0.94), "trim": Color(0.10, 0.14, 0.30),
		"skin": "olive", "hair_style": "short02", "hair": Color(0.17, 0.11, 0.07), "eyes": "green", "brows": "eyebrow001", "kit": 2,
	},
	{
		"name": "Lorenzo Musetti", "id": "musetti", "short": "MUSETTI", "about": "One-handed backhand, slice and touch.",
		"height": 1.85, "hand": 1.0, "two_handed": false, "kmh": 205.0, "spin": 1.08,
		"forehand": 88, "backhand": 90, "serve": 80, "slice": 97, "drop": 95, "lob": 90,
		"volley": 86, "speed": 89, "stamina": 85,
		"perk": {"slice": 1.5, "drop": 1.35}, "attack": 0.44, "net": 0.20, "drops": 0.24, "slices": 0.32,
		"shirt": Color(0.30, 0.52, 0.42), "shorts": Color(0.94, 0.94, 0.93), "trim": Color(0.94, 0.94, 0.93),
		"skin": "light", "hair_style": "short02", "hair": Color(0.10, 0.07, 0.05), "eyes": "brown", "brows": "eyebrow002", "kit": 0,
	},
]

## speed: running. grip: how quickly it gets going, m/s^2. react: seconds before moving. sigma: timing error in seconds.
## pace: shot speed. serve: serve speed. spread: how close to the lines it aims.
## window: size of your own timing window at this level.
## miss: chance of an unforced error on a comfortable ball; it grows under pressure.
## smart: how often it picks the right shot and leaves balls that are going out.
const LEVELS := [
	{"name": "Easy", "window": 1.10, "grip": 7.5, "miss": 0.125, "speed": 0.82, "react": 0.36, "sigma": 0.115, "pace": 0.72, "serve": 0.60, "spread": 0.50, "smart": 0.25},
	{"name": "Medium", "window": 0.64, "grip": 10.0, "miss": 0.052, "speed": 0.95, "react": 0.24, "sigma": 0.075, "pace": 0.87, "serve": 0.78, "spread": 0.78, "smart": 0.6},
	{"name": "Hard", "window": 0.52, "grip": 11.5, "miss": 0.036, "speed": 1.01, "react": 0.15, "sigma": 0.046, "pace": 0.98, "serve": 0.92, "spread": 0.95, "smart": 0.9},
	{"name": "Pro", "window": 0.46, "grip": 12.5, "miss": 0.032, "speed": 1.04, "react": 0.12, "sigma": 0.036, "pace": 1.01, "serve": 1.00, "spread": 1.00, "smart": 1.0},
]
