# Every number that sets the pace of De9De9 City. Tune them here.
class_name CityEconomy

const START_COINS := 500

# The cities, in the order the map lists them, with their licence-plate code.
const CITIES := ["alger", "oran", "constantine", "bejaia"]
const PLATES := {"alger": "16", "oran": "31", "constantine": "25", "bejaia": "06"}

# The train between cities: free to a city where Nemla owns a house.
const TRAVEL_COST := 200

# Cars: top speed and acceleration in m/s. Nemla starts with the first.
const CARS := [
	{"id": "petite", "price": 0, "speed": 22.0, "accel": 9.0, "color": "#f4f2ec"},
	{"id": "berline", "price": 3000, "speed": 27.0, "accel": 10.5, "color": "#c8343c"},
	{"id": "suv", "price": 9000, "speed": 29.0, "accel": 12.0, "color": "#2f3f47"},
	{"id": "sport", "price": 30000, "speed": 38.0, "accel": 16.0, "color": "#ffc93c"},
]

# Homes in the cities. A home is a place to sleep and save, makes the train
# there free, and adds HOUSE_BONUS to job pay in its city.
const HOUSES := [
	{"id": "babeloued", "city": "alger", "price": 2500},
	{"id": "frontdemer", "city": "oran", "price": 8000},
	{"id": "rhumel", "city": "constantine", "price": 15000},
	{"id": "gouraya", "city": "bejaia", "price": 30000},
	{"id": "hydra", "city": "alger", "price": 80000},
]
const HOUSE_BONUS := 0.1

# De9De9 jobs. Each goes from one place to another: pick up a parcel, a
# client or the tools, then bring them. Pay is `base` plus `per_m` for each
# metre from start to end; the time allowed is the whole trip at `speed`
# plus `extra` seconds. A repair also takes `work` seconds at the client's.
const JOBS := {
	"delivery": {"service": "auto", "base": 80, "per_m": 0.25, "speed": 8.0, "extra": 30},
	"ride": {"service": "auto", "base": 100, "per_m": 0.3, "speed": 9.0, "extra": 30},
	"repair": {"service": "travaux", "base": 150, "per_m": 0.15, "speed": 7.0, "extra": 40, "work": 4.0},
}
const LATE_PAY := 0.5         # a late job still pays half: every job pays
const TIME_BONUS_MAX := 0.5   # time left adds up to half the pay again
const OFFERS := 3             # jobs offered at a time
const CLIENTS := ["Karim", "Amina", "Yacine", "Lina", "Sofiane", "Rania", "Mehdi", "Nesrine", "Walid", "Imane", "Anis", "Meriem"]
