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
# minutes from one job to the next, driving there included, when everything goes right
MINUTES = {'scam': 6.0, 'protection': 4.5, 'insurance': 4.5, 'chop': 7.0, 'rip': 5.0, 'getaway': 5.0, 'hijack': 5.5, 'armored': 8.0, 'smuggle': 4.0, 'cars': 3.0}
FIRST = ['engine', 'winch', 'armor', 'ram']

def play(goal, rng, luck):
    t = cash = 0.0; blocks = 0; nxt = 10.0; heat = {k: 0.0 for k in MINUTES}; ready = 0.0
    while cash < goal:
        def worth(k):
            if k == 'cars': pay = statistics.mean(CARS[-22:]) * ALLEY * 1.25   # a decent car each time, now and then the wanted one
            elif k == 'chop': pay = statistics.mean(CARS[-22:]) * ALLEY * 1.6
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
    print('BAD   the twelve can be had in under two hours' if bad else 'ok    nobody has the twelve in under two hours')
