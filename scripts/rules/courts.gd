extends RefCounted
## The courts you can play on. `restitution` is bounce height, `friction` is grip.

const LIST := [
	{
		"name": "Hard, day", "about": "Medium pace, true bounce",
		"kind": 0, "restitution": 0.75, "friction": 0.60, "light": "day",
		"inner": Color(0.10, 0.30, 0.56), "outer": Color(0.12, 0.40, 0.33),
		"wall": Color(0.07, 0.20, 0.30), "seats": Color(0.16, 0.33, 0.50),
	},
	{
		"name": "Hard, night", "about": "Medium pace, under floodlights",
		"kind": 0, "restitution": 0.75, "friction": 0.58, "light": "night",
		"inner": Color(0.09, 0.22, 0.52), "outer": Color(0.10, 0.36, 0.62),
		"wall": Color(0.04, 0.10, 0.24), "seats": Color(0.12, 0.20, 0.42),
	},
	{
		"name": "Clay", "about": "Slow and high: long rallies, spin pays",
		"kind": 1, "restitution": 0.80, "friction": 0.80, "light": "day",
		"inner": Color(0.66, 0.29, 0.14), "outer": Color(0.62, 0.27, 0.13),
		"wall": Color(0.08, 0.26, 0.18), "seats": Color(0.20, 0.36, 0.28),
	},
	{
		"name": "Grass", "about": "Fast and low: big serves, slices and volleys",
		"kind": 2, "restitution": 0.68, "friction": 0.42, "light": "day",
		"inner": Color(0.23, 0.44, 0.15), "outer": Color(0.19, 0.38, 0.13),
		"wall": Color(0.06, 0.22, 0.13), "seats": Color(0.15, 0.32, 0.20),
	},
	{
		"name": "Indoor", "about": "Quick hard court, no sun",
		"kind": 0, "restitution": 0.74, "friction": 0.50, "light": "indoor",
		"inner": Color(0.15, 0.20, 0.42), "outer": Color(0.33, 0.35, 0.42),
		"wall": Color(0.05, 0.05, 0.09), "seats": Color(0.13, 0.13, 0.20),
	},
	{
		"name": "Hard, sunset", "about": "Medium pace, long evening shadows",
		"kind": 0, "restitution": 0.75, "friction": 0.60, "light": "sunset",
		"inner": Color(0.10, 0.30, 0.56), "outer": Color(0.12, 0.40, 0.33),
		"wall": Color(0.07, 0.20, 0.30), "seats": Color(0.16, 0.33, 0.50),
	},
	{
		"name": "Clay, night", "about": "Slow and high, under floodlights",
		"kind": 1, "restitution": 0.80, "friction": 0.80, "light": "night",
		"inner": Color(0.66, 0.29, 0.14), "outer": Color(0.62, 0.27, 0.13),
		"wall": Color(0.08, 0.26, 0.18), "seats": Color(0.20, 0.36, 0.28),
	},
	{
		"name": "Grass, sunset", "about": "Fast and low, in evening light",
		"kind": 2, "restitution": 0.68, "friction": 0.42, "light": "sunset",
		"inner": Color(0.23, 0.44, 0.15), "outer": Color(0.19, 0.38, 0.13),
		"wall": Color(0.06, 0.22, 0.13), "seats": Color(0.15, 0.32, 0.20),
	},
]
