extends RefCounted

# These values are deliberately kept separate from the simulation for balancing.
const SITES = [
	{"name": "Utilities waste pile", "location": "Earth", "pool": "earth", "price": 0, "unlock": 0, "searches": 180, "quality": 1.0, "pay_multiplier": 1.0},
	{"name": "Construction dig", "location": "Earth", "pool": "earth", "price": 550, "unlock": 700, "searches": 260, "quality": 1.8, "pay_multiplier": 1.0},
	{"name": "Archaeological site", "location": "Earth", "pool": "earth", "price": 3000, "unlock": 4000, "searches": 400, "quality": 3.2, "pay_multiplier": 1.0},
	{"name": "Moon crater", "location": "Moon", "pool": "moon", "price": 16000, "unlock": 20000, "searches": 550, "quality": 7.0, "pay_multiplier": 2.0},
	{"name": "Martian badlands", "location": "Mars", "pool": "mars", "price": 85000, "unlock": 100000, "searches": 800, "quality": 16.0, "pay_multiplier": 3.0},
	{"name": "Mercury basin", "location": "Mercury", "pool": "mercury", "price": 400000, "unlock": 500000, "searches": 1000, "quality": 32.0, "pay_multiplier": 4.0},
	{"name": "Venus highlands", "location": "Venus", "pool": "venus", "price": 2000000, "unlock": 2500000, "searches": 1300, "quality": 65.0, "pay_multiplier": 5.0},
]

# Minimum and maximum crew per site, in the same order as SITES. A site with fewer than
# its minimum crew cannot be searched.
const SITE_CREW = [[1, 2], [1, 3], [1, 4], [2, 3], [2, 3], [2, 3], [3, 4]]

# Staff entries are the standard agency tiers and the baseline for randomly generated candidates.
const STAFF = [
	{"name": "Alex", "title": "Rookie", "hire": 0, "salary": 0.10, "find": 0.42, "rare": 0.05, "seconds": 8.0},
	{"name": "Sam", "title": "Sifter", "hire": 180, "salary": 0.20, "find": 0.50, "rare": 0.07, "seconds": 7.0},
	{"name": "Jo", "title": "Prospector", "hire": 750, "salary": 0.45, "find": 0.58, "rare": 0.12, "seconds": 6.5},
	{"name": "Rae", "title": "Palaeontologist", "hire": 3000, "salary": 1.00, "find": 0.65, "rare": 0.20, "seconds": 6.0},
	{"name": "Kit", "title": "Astro-excavator", "hire": 15000, "salary": 2.50, "find": 0.72, "rare": 0.25, "seconds": 5.0},
]

# Save files use these indices: append new finds rather than reordering entries.
const FINDS = [
	{"name": "Chicken bone", "value": 12, "weight": 50, "rare": false, "pools": ["earth"]},
	{"name": "Sheep bone", "value": 22, "weight": 25, "rare": false, "pools": ["earth"]},
	{"name": "Cow bone", "value": 35, "weight": 15, "rare": false, "pools": ["earth"]},
	{"name": "Ancient tooth", "value": 80, "weight": 10, "rare": false, "pools": ["earth"]},
	{"name": "Mammoth fragment", "value": 180, "weight": 60, "rare": true, "pools": ["earth"]},
	{"name": "Dinosaur bone", "value": 450, "weight": 35, "rare": true, "pools": ["earth"]},
	{"name": "Mystery fossil", "value": 1000, "weight": 5, "rare": true, "pools": ["earth"]},
	{"name": "Iron-rich rock", "value": 12, "weight": 45, "rare": false, "pools": ["moon", "mars", "mercury"]},
	{"name": "Mineral crystal", "value": 22, "weight": 30, "rare": false, "pools": ["moon", "mars", "mercury", "venus"]},
	{"name": "Space glove", "value": 35, "weight": 15, "rare": false, "pools": ["moon", "mars"]},
	{"name": "Space helmet", "value": 80, "weight": 10, "rare": false, "pools": ["moon", "mars"]},
	{"name": "Precious metal deposit", "value": 180, "weight": 60, "rare": true, "pools": ["moon", "mars", "mercury", "venus"]},
	{"name": "Human space probe", "value": 450, "weight": 35, "rare": true, "pools": ["moon", "mars", "mercury", "venus"]},
	{"name": "Human lander", "value": 1000, "weight": 10, "rare": true, "pools": ["moon", "mars", "venus"]},
	{"name": "Alien probe", "value": 550, "weight": 20, "rare": true, "pools": ["moon", "mars", "mercury", "venus"]},
	{"name": "Alien lander", "value": 1000, "weight": 5, "rare": true, "pools": ["mars", "mercury", "venus"]},
	{"name": "Alien mirror", "value": 300, "weight": 25, "rare": true, "pools": ["moon", "mars", "mercury", "venus"]},
	{"name": "Basalt fragment", "value": 12, "weight": 45, "rare": false, "pools": ["venus"]},
	{"name": "Heat shield fragment", "value": 35, "weight": 25, "rare": false, "pools": ["mercury", "venus"]},
]

const UPGRADES = [
	{"name": "Better sieves", "description": "+4% chance of finding an item per level (searchers want 5% more pay)", "base": 150},
	{"name": "Specialist training", "description": "+3% rare-find chance per level (searchers want 5% more pay)", "base": 300},
	{"name": "Market contacts", "description": "+20% sale value per level", "base": 250},
	{"name": "Power tools", "description": "Search 10% faster per level (searchers want 5% more pay)", "base": 400},
	{"name": "Canteen", "description": "Searcher lunch breaks 15% shorter per level", "base": 200},
]

const STOCKS = [
	{"name": "Bone Exchange", "base": 2, "bonus": 0.05, "effect": "value"},
	{"name": "Orbital Logistics", "base": 5, "bonus": 0.15, "effect": "value"},
	{"name": "Swift Shovels", "base": 5, "bonus": 0.05, "effect": "speed"},
]

const MYTHICAL = [
	{"name": "The misplaced border hoard", "site": 0, "value": 5000},
	{"name": "The mason's impossible compass", "site": 1, "value": 12000},
	{"name": "The crown beneath the roots", "site": 2, "value": 50000},
	{"name": "The moon's silent black pebble", "site": 3, "value": 200000},
	{"name": "The red wanderer's helmet", "site": 4, "value": 1000000},
	{"name": "The sunward whispering disc", "site": 5, "value": 5000000},
	{"name": "The cloud kingdom's teapot", "site": 6, "value": 25000000},
]

# Permanent purchases made with reputation. Save files use these indices: append new items.
const STORE = [
	{"id": "hr", "name": "HR department", "cost": 10, "description": "Employs an HR manager and unlocks the Office tab: recruit candidates with random abilities and potential, test aptitude and expand the office."},
	{"id": "scheduler", "name": "Crew scheduler", "cost": 25, "description": "Automatically sends your best people to the best open sites and moves them on when a site runs out. Paid a wage and works on an interval, with lunch breaks."},
	{"id": "seller", "name": "Seller", "cost": 25, "description": "Sells all stored finds automatically. Paid a wage; works on an interval and takes lunch breaks. Does not work while you are away, so finds are held for you."},
	{"id": "buy_all", "name": "Bulk upgrade licence", "cost": 10, "description": "Permanently unlocks buying all affordable upgrades."},
	{"id": "property", "name": "Property manager", "cost": 25, "description": "While working, reduces site purchase prices by 10% and increases sale prices by 10%. Automation is a separate purchase."},
	{"id": "seller_offline", "name": "Seller's remote working", "cost": 20, "description": "Allows the Seller to work and earn wages while you are away."},
	{"id": "property_offline", "name": "Property manager's remote working", "cost": 20, "description": "Allows the property manager to work and earn wages while you are away."},
	{"id": "analyst", "name": "Stock market analyst", "cost": 20, "description": "Reviews price levels and movements, and estimates profit or loss from known purchase prices. Never trades shares."},
	{"id": "trainer", "name": "Trainer", "cost": 20, "description": "Doubles the experience gained by crew assigned to training while the trainer is working."},
	{"id": "auto_hire", "name": "Automatic recruitment", "cost": 20, "description": "HR hires the best affordable candidate for open dig vacancies after a 60-second warning."},
	{"id": "property_automation", "name": "Property automation", "cost": 20, "description": "Allows the property manager to replace exhausted sites automatically, with a warning before buying."},
	{"id": "auto_replace", "name": "Advanced recruitment", "cost": 20, "description": "Allows HR to replace a worker with a substantially better candidate after a 60-second warning."},
	{"id": "property_development", "name": "Property development", "cost": 20, "description": "Allows the property manager to buy newly available sites after a 60-second warning."},
]

# Office staff employed through the store. Wages are per second; intervals are base seconds between actions.
const ROLES = [
	{"id": "seller", "name": "Seller", "wage": 0.10, "interval": 60.0, "task": "sale"},
	{"id": "hr", "name": "HR manager", "wage": 0.20, "interval": 600.0, "task": "new candidates"},
	{"id": "scheduler", "name": "Scheduler", "wage": 0.20, "interval": 20.0, "task": "scheduling round"},
	{"id": "property", "name": "Property manager", "wage": 0.20, "interval": 30.0, "task": "site review"},
	{"id": "analyst", "name": "Stock market analyst", "wage": 0.10, "interval": 60.0, "task": "market review"},
	{"id": "trainer", "name": "Trainer", "wage": 0.20, "interval": 60.0, "task": "training review"},
]

const NAMES = ["Alex", "Sam", "Jo", "Rae", "Kit", "Ash", "Bea", "Cal", "Dee", "Eli", "Fay", "Gus", "Hal", "Ivy", "Jem", "Kai", "Lou", "Mae", "Ned", "Oli", "Pip", "Quin", "Roz", "Sid", "Tess", "Uma", "Vic", "Wren", "Xan", "Yara", "Zed", "Moss", "Nell", "Otis", "Pru", "Rhys"]
