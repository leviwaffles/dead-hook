"""How fast can somebody earn the truck upgrades in Free Roam? Plays the money side of the game with a player who always takes the best paid work.
Prices, pay and heat come from the game's own files; the minutes are estimates of a quick player, travel included, and are what to doubt first.
Run from the project root: python tools/economy.py"""
import re, random, statistics
text = lambda f: open(f, encoding='utf8').read()
crimes, garage, specs, armored = text('scripts/crimes/crimes.gd'), text('scripts/story/garage.gd'), text('scripts/cars/car_specs.gd'), text('scripts/crimes/crimes.gd')
PAYS = {k: int(v) for k, v in re.findall(r'"(\w+)": (\d+)', re.search(r'const PAYS := \{(.*?)\}', crimes)[1])}
STIR = float(re.search(r'const STIR := ([\d.]+)', crimes)[1])
COOL = 1 / float(re.search(r'const COOL := 1\.0 / ([\d.]+)', crimes)[1])
ALLEY = float(re.search(r'const ALLEY := ([\d.]+)', crimes)[1])
DROP = float(re.search(r'return 1\.0 - ([\d.]+) \* heat', crimes)[1])
REST = float(re.search(r'\trest = ([\d.]+)', crimes)[1])
COST = {k: [int(x) for x in v.split(',')] for k, v in re.findall(r'"(\w+)": \{"name": "[^"]*", "what": "[^"]*", "cost": \[([^\]]*)\]', garage)}
CARS = sorted(int(p) for p in re.findall(r'"pay": (\d+)', specs) if 0 < int(p) < 3500)
# the rest of the garage: what it costs, and what one person brings from the street to the last handshake
hide, folks, tips, armsf = (text(f'scripts/hideout/{q}.gd') for q in ('hideout', 'folks', 'tips', 'arms'))
HOUSE = int(re.search(r'const PRICE := (\d+)', hide)[1])
FIX = {k: (int(c), int(m)) for k, c, m in re.findall(r'"(\w+)": \{"name": "[^"]*", "what": "[^"]*", "cost": (\d+), "most": (\d+)\}', hide)}
FIXALL = sum(sum(round(c * 1.6 ** i / 10) * 10 for i in range(m)) for c, m in FIX.values())
ARMS = [int(v) for v in re.findall(r'"price": (\d+)', armsf)]
MONEY = {k: (int(a) + int(b)) / 2 for k, a, b in re.findall(r'\t"(\w+)": \{"about":.*?"money": \[(\d+), (\d+)\]', folks)}
BASE = {k: int(v) for k, v in re.findall(r'"(\w+)": (\d+)', re.search(r'var base := \{(.*?)\}', tips)[1])}
DAILY = ['nurse', 'student', 'clerk', 'gambler', 'mover', 'cabbie', 'landlord', 'dealer', 'musician', 'dentist']   # who walks about most
PEOPLE = 0.7 * statistics.mean(MONEY[k] for k in DAILY) + 0.3 * statistics.mean(MONEY.values())
TOLD = 0.6 * (0.25 * 650 + 0.25 * 260 + 0.35 * 90)       # sixty in a hundred say something, and a third of that is a stash or a car
PAYOFF = 0.68 * statistics.mean(BASE.get(k, 450) for k in MONEY)   # one in three is a trap
# minutes from one job to the next, driving there included, when everything goes right
MINUTES = {'scam': 6.0, 'protection': 4.5, 'insurance': 4.5, 'chop': 7.0, 'rip': 5.0, 'getaway': 5.0, 'hijack': 5.5, 'armored': 8.0, 'smuggle': 4.0, 'cars': 3.0, 'shakedown': 7.5}
FIRST = ['engine', 'winch', 'armor', 'ram']

def play(goal, rng, luck):
    t = cash = 0.0; blocks = 0; nxt = 10.0; heat = {k: 0.0 for k in MINUTES}; ready = 0.0
    while cash < goal:
        def worth(k):
            if k == 'cars': pay = statistics.mean(CARS[-22:]) * ALLEY * 1.25   # a decent car each time, now and then the wanted one
            elif k == 'chop': pay = statistics.mean(CARS[-22:]) * ALLEY * 1.6
            elif k == 'shakedown': pay = PEOPLE + TOLD + PAYOFF                 # caught, asked, and handed back for money
            else: pay = PAYS[k] * (2.4 if k == 'scam' else 1.0)                 # four or five owners at the window
            return pay * (1 - DROP * heat[k])
        k = max((k for k in MINUTES if k != 'armored' or t >= ready), key=lambda k: worth(k) / MINUTES[k])
        took = MINUTES[k] * rng.uniform(0.85, 1.3); cash += worth(k) if rng.random() < luck else 0
        heat[k] = min(1.0, heat[k] + (0.16 if k == 'cars' else STIR)); t += took
        if k == 'protection': blocks = min(3, blocks + 1)                        # each block looked after pays every ten minutes
        while t >= nxt: cash += blocks * 45; nxt += 10.0
        if k == 'armored': ready = t + REST / 60
        heat = {q: max(0.0, h - took * 60 * COOL) for q, h in heat.items()}
    return t

if __name__ == '__main__':
    truck = sum(sum(COST[k]) for k in FIRST); everything = sum(map(sum, COST.values()))
    print(f'the twelve truck upgrades ${truck}, everything in the garage ${everything}')
    bad = False
    for name, luck in [('never fails once', 1.0), ('fails one in five', 0.8), ('fails two in five', 0.6)]:
        a = statistics.mean(play(truck, random.Random(i), luck) for i in range(300)); b = statistics.mean(play(everything, random.Random(i), luck) for i in range(300))
        low = min(play(truck, random.Random(i), luck) for i in range(300)); bad |= low < 120
        print(f'{name:18} twelve upgrades {a / 60:.1f} h (quickest {low / 60:.1f} h), everything {b / 60:.1f} h')
    home = statistics.mean(play(HOUSE, random.Random(i), 0.8) for i in range(300))
    print(f'the rest of the garage ${HOUSE} after {home:.0f} minutes; fixing all of it ${FIXALL}, every weapon ${sum(ARMS)}')
    rate = {k: 60 / MINUTES[k] * (statistics.mean(CARS[-22:]) * ALLEY * (1.25 if k == 'cars' else 1.6) if k in ('cars', 'chop') else PEOPLE + TOLD + PAYOFF if k == 'shakedown' else PAYS[k] * (2.4 if k == 'scam' else 1.0)) for k in MINUTES}
    for k, v in sorted(rate.items(), key=lambda q: -q[1]): print(f'  {k:12} ${v:5.0f} an hour while nobody is wise to it')
    print(f'  one person: ${PEOPLE:.0f} on them, ${TOLD:.0f} in what they know, ${PAYOFF:.0f} to have them back')
    a, b = sorted((rate['chop'], rate['rip'])); print('ok    a shakedown pays between the chop shop and rip and run' if a <= rate['shakedown'] <= b else 'BAD   a shakedown pays outside the chop shop and rip and run')
    def alone(k, hours=2.0): # nothing but this one thing, with the city getting wiser
        t = cash = heat = 0.0
        while t < hours * 60:
            took = MINUTES[k] + (max(0.0, REST / 60 - MINUTES[k]) if k == 'armored' else 0.0); cash += rate[k] * MINUTES[k] / 60 * (1 - DROP * heat); heat = max(0.0, min(1.0, heat + (0.16 if k == 'cars' else STIR)) - took * 60 * COOL); t += took
        return cash / hours
    last = sorted(((alone(k), k) for k in MINUTES), reverse=True); print('doing only one thing for two hours: ' + ', '.join(f'{k} ${v:.0f}' for v, k in last))
    mixed = truck / (statistics.mean(play(truck, random.Random(i), 1.0) for i in range(300)) / 60); print(f'mixing them all: ${mixed:.0f} an hour'); print('ok    mixing beats any one of them' if mixed > last[0][0] else 'BAD   one thing alone beats mixing')
    print('BAD   the twelve can be had in under two hours' if bad else 'ok    nobody has the twelve in under two hours')
