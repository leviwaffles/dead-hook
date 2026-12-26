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
CARSPECS, BIKESPECS = specs.split('const BIKES')
CARS = sorted(int(p) for p in re.findall(r'"pay": (\d+)', CARSPECS) if 0 < int(p) < 3500)
# the rest of the garage: what it costs, and what one person brings from the street to the last handshake
hide, folks, tips, armsf = (text(f'scripts/hideout/{q}.gd') for q in ('hideout', 'folks', 'tips', 'arms'))
HOUSE = int(re.search(r'const PRICE := (\d+)', hide)[1])
FIX = {k: (int(c), int(m)) for k, c, m in re.findall(r'"(\w+)": \{"name": "[^"]*", "what": "[^"]*", "cost": (\d+), "most": (\d+)[,}]', hide)}
FIXALL = sum(sum(round(c * 1.6 ** i / 10) * 10 for i in range(m)) for c, m in FIX.values())
ARMS = [int(v) for v in re.findall(r'"price": (\d+)', armsf)]
MONEY = {k: (int(a) + int(b)) / 2 for k, a, b in re.findall(r'\t"(\w+)": \{"about":.*?"money": \[(\d+), (\d+)\]', folks)}
BASE = {k: int(v) for k, v in re.findall(r'"(\w+)": (\d+)', re.search(r'var base := \{(.*?)\}', tips)[1])}
DAILY = ['nurse', 'student', 'clerk', 'gambler', 'mover', 'cabbie', 'landlord', 'dealer', 'musician', 'dentist']   # who walks about most
PEOPLE = 0.7 * statistics.mean(MONEY[k] for k in DAILY) + 0.3 * statistics.mean(MONEY.values())
TOLD = 0.6 * (0.25 * 650 + 0.25 * 260 + 0.35 * 90)       # sixty in a hundred say something, and a third of that is a stash or a car
PAYOFF = 0.68 * statistics.mean(BASE.get(k, 450) for k in MONEY)   # one in three is a trap
# minutes from one job to the next, driving there included, when everything goes right
MINUTES = {'scam': 6.0, 'protection': 4.5, 'insurance': 4.5, 'chop': 9.5, 'rip': 5.0, 'getaway': 5.0, 'hijack': 5.5, 'armored': 8.0, 'smuggle': 4.0, 'cars': 3.0, 'shakedown': 7.5}
# 4.0: passing for a cop, the ship, and the bank
badge, docks, bank = text('scripts/police/badge.gd'), text('scripts/story/docks.gd'), text('scripts/crimes/bank_job.gd')
num = lambda name, src: float(re.search(rf'const {name} := ([\d.]+)', src)[1])
BRIBES = [int(a) * float(b) for a, b in re.findall(r'"pay": (\d+), "find": ([\d.]+)', badge)]
PAYS['stops'] = statistics.mean(BRIBES)                                     # everybody who offers is taken up on it
TIRED, EACH, FRESH = (num(q, docks) for q in ('TIRED', 'EACH', 'FRESH'))
CARGO = 4                                                                   # one of them wanted. More don't fit into the time a ship lies there
SHIP = statistics.mean(CARS[-22:]) * ALLEY * num('OVERSEAS', docks) * (CARGO - 1 + num('WANTED', docks)) - 450 - num('ENTRY', docks)
PAYS['ship'] = SHIP
PAYS['bank'] = 9.5 * num('WORTH', bank)                                     # seven to eleven bags, and one thrown or left now and then
MINUTES |= {'stops': 1.5, 'ship': (num('PORT', docks) + num('AWAY', docks)) / 60, 'bank': 24.0}          # the bank: a look inside, the wall upstairs, the uniform or the rope, the job, and losing three badges
WAIT = {'armored': REST, 'bank': num('REST', bank)}
# 4.2: motorcycles, the money train, and what a dog turns up
spots, under, mutt = text('scripts/cars/bike_spots.gd'), text('scripts/crimes/money_train.gd'), text('scripts/hideout/mutt.gd')
KINDS = {k: int(n) for k, n in re.findall(r'"(\w+)": (\d+)', re.search(r'const KINDS := \{(.*?)\}', spots)[1])}
BIKE = {k: int(p) for k, p in re.findall(r'"(\w+)": \{"name".*?"pay": (\d+)', BIKESPECS)}
BIKES = sum(BIKE[k] * n for k, n in KINDS.items()) / sum(KINDS.values())    # as they stand about, and what somebody picky finds, who rides past the scooters
PAYS['bikes'] = max(BIKES, (BIKE['cruiser'] + BIKE['sport']) * 0.5 * 0.7) * ALLEY
PAYS['money'] = int(num('BAGS', under)) * num('EACH', under)
MINUTES |= {'bikes': 3.0, 'money': 9.0}                                     # down, a wait for the right train, two guards, the pin, six bags, and up a ladder with the police behind
WAIT['money'] = float(re.search(r'\.rest = ([\d.]+)', under)[1])
DIG = [int(q) for q in re.search(r'randi_range\((\d+), (\d+)\) \* 5\n\t\tSave\.earn', mutt).groups()]
FIRST = ['engine', 'winch', 'armor', 'ram']

def play(goal, rng, luck, bank=True):
    t = cash = 0.0; blocks = 0; nxt = 10.0; heat = {k: 0.0 for k in MINUTES}; ready = {k: 0.0 for k in WAIT}
    while cash < goal:
        def worth(k):
            if k == 'cars': pay = statistics.mean(CARS[-22:]) * ALLEY * 1.25   # a decent car each time, now and then the wanted one
            elif k == 'chop': pay = statistics.mean(CARS[-22:]) * ALLEY * 1.6 * 1.5     # the small things come on top
            elif k == 'shakedown': pay = PEOPLE + TOLD + PAYOFF                 # caught, asked, and handed back for money
            else: pay = PAYS[k] * (2.4 if k == 'scam' else 1.0)                 # four or five owners at the window
            return pay * (1 - (TIRED if k == 'ship' else DROP) * heat[k])
        k = max((k for k in MINUTES if (bank or k != 'bank') and t >= ready.get(k, 0.0)), key=lambda k: worth(k) / MINUTES[k])
        took = MINUTES[k] * rng.uniform(0.85, 1.3); cash += worth(k) if rng.random() < luck else 0
        heat[k] = min(1.0, heat[k] + (0.16 if k in ('cars', 'bikes') else EACH * CARGO if k == 'ship' else STIR)); t += took
        if k == 'ship': heat['cars'] = min(1.0, heat['cars'] + 0.05 * CARGO)       # the same garages hear about it
        if k == 'protection': blocks = min(3, blocks + 1)                        # each block looked after pays every ten minutes
        while t >= nxt: cash += blocks * 45; nxt += 10.0
        if k in WAIT: ready[k] = t + WAIT[k] / 60
        heat = {q: max(0.0, h - took * 60 * (1 / FRESH if q == 'ship' else COOL)) for q, h in heat.items()}
    return t

if __name__ == '__main__':
    truck = sum(sum(COST[k]) for k in FIRST); everything = sum(map(sum, COST.values()))
    print(f'the twelve truck upgrades ${truck}, everything in the garage ${everything}')
    bad = False
    for name, luck in [('never fails once', 1.0), ('fails one in five', 0.8), ('fails two in five', 0.6)]:
        a = statistics.mean(play(truck, random.Random(i), luck, False) for i in range(300)); b = statistics.mean(play(everything, random.Random(i), luck) for i in range(300))
        low = min(play(truck, random.Random(i), luck, False) for i in range(300)); bad |= low < 105 or luck < 1.0 and a < 120
        print(f'{name:18} twelve upgrades {a / 60:.1f} h (quickest {low / 60:.1f} h), everything {b / 60:.1f} h')
    home = statistics.mean(play(HOUSE, random.Random(i), 0.8) for i in range(300))
    print(f'the rest of the garage ${HOUSE} after {home:.0f} minutes; fixing all of it ${FIXALL}, every weapon ${sum(ARMS)}')
    seven = sum(FIX[k][0] for k in ('tunnel', 'bridges', 'lookout', 'floods', 'antenna', 'hangout', 'switch')); at = statistics.mean(play(truck + seven, random.Random(i), 0.8, False) - play(truck, random.Random(i), 0.8, False) for i in range(300))
    print(f"{'ok   ' if seven == 14500 and 60 <= at <= 130 else 'BAD  '} the seven of 5.1 cost ${seven}: {at:.0f} minutes of work once the truck is finished")
    rate = {k: 60 / MINUTES[k] * (statistics.mean(CARS[-22:]) * ALLEY * (1.25 if k == 'cars' else 2.4) if k in ('cars', 'chop') else PEOPLE + TOLD + PAYOFF if k == 'shakedown' else PAYS[k] * (2.4 if k == 'scam' else 1.0)) for k in MINUTES}
    for k, v in sorted(rate.items(), key=lambda q: -q[1]): print(f'  {k:12} ${v:5.0f} an hour while nobody is wise to it')
    print(f'  one person: ${PEOPLE:.0f} on them, ${TOLD:.0f} in what they know, ${PAYOFF:.0f} to have them back')
    a, b = sorted((rate['chop'], rate['rip'])); print('ok    a shakedown pays between the chop shop and rip and run' if a <= rate['shakedown'] <= b else 'BAD   a shakedown pays outside the chop shop and rip and run')
    def alone(k, hours=2.0): # nothing but this one thing, with the city getting wiser
        t = cash = heat = 0.0
        while t < hours * 60:
            took = MINUTES[k] + (max(0.0, WAIT[k] / 60 - MINUTES[k]) if k in WAIT else 0.0); cash += rate[k] * MINUTES[k] / 60 * (1 - (TIRED if k == 'ship' else DROP) * heat); heat = max(0.0, min(1.0, heat + (0.16 if k in ('cars', 'bikes') else EACH * CARGO if k == 'ship' else STIR)) - took * 60 * (1 / FRESH if k == 'ship' else COOL)); t += took
        return cash / hours
    last = sorted(((alone(k), k) for k in MINUTES), reverse=True); print('doing only one thing for two hours: ' + ', '.join(f'{k} ${v:.0f}' for v, k in last))
    mixed = truck / (statistics.mean(play(truck, random.Random(i), 1.0) for i in range(300)) / 60); print(f'mixing them all: ${mixed:.0f} an hour'); print('ok    mixing beats any one of them' if mixed > last[0][0] else 'BAD   one thing alone beats mixing')
    print('BAD   the twelve come too soon' if bad else 'ok    the twelve take two hours, or an hour and three quarters without a single mistake')
    most = max((v for k, v in PAYS.items() if k not in ('bank', 'ship')), default=0)
    print(f"one bank ${PAYS['bank']:.0f}, one ship ${SHIP:.0f}, one stop ${PAYS['stops']:.0f}")
    print('ok    the bank pays the most of any crime' if PAYS['bank'] > most else 'BAD   another crime pays more than the bank')
    print('ok    but not the most by the hour' if rate['bank'] < sorted(rate.values())[-3] else 'BAD   the bank is the best by the hour')
    # Danny's work: the same car taken apart by the player and by him, at the garage's prices, everything bought for the bench left out
    work, chop = text('scripts/hideout/work.gd'), text('scripts/crimes/chop.gd')
    TIME = {k: float(v) for k, v in re.findall(r'"(\w+)": ([\d.]+)', re.search(r'const TIME := \{(.*?)\}', chop, re.S)[1])}
    SMALL = re.findall(r'"(\w+)"', re.search(r'const SMALL := \[(.*?)\]', chop)[1]); COUNT = {'door': 4, 'wheel': 4, 'lamp': 4, 'glass': 3, 'fender': 2, 'mirror': 2, 'plate': 2, 'bumper': 2}
    PACE = [float(q) for q in re.search(r'const PACE := \[(.*?)\]', work)[1].split(',')]; whole = statistics.mean(CARS[-22:]) * ALLEY * 1.6 * 1.5
    hands = sum(t * COUNT.get(k, 1) for k, t in TIME.items()); trips = sum(COUNT.get(k, 1) for k in TIME if k not in SMALL)
    me = (hands + trips * 2 * 15 / 4.2) / 60; mine = whole * 0.8 / me * 60
    cut, slow, cheap = (float(re.search(rf'const {q} := ([\d.]+)', work)[1]) for q in ('CUT', 'SLOW', 'CHEAP')); him = []
    for q in PACE: took = (hands * slow * q + trips * 15 * (1 / 3.8 + 1 / 2.8)) / 60; him.append((whole * cheap * (1 - cut) / took * 60, took))
    print(f'one car taken apart: ${whole * 0.8:.0f} in {me:.1f} minutes by the player, ${whole * cheap * (1 - cut):.0f} in {him[0][1]:.1f} minutes by Danny, {him[-1][1]:.1f} at his best')
    print('ok    doing it myself pays better by the hour' if mine > him[-1][0] else 'BAD   Danny earns more by the hour than the player', f'(${mine:.0f}, ${him[0][0]:.0f} to ${him[-1][0]:.0f})')
    print(f'ok    a car left for him brings ${whole * cheap * (1 - cut):.0f}, sold whole ${whole / 2.4:.0f}, taken apart by hand ${whole * 0.8:.0f}' if whole / 2.4 < whole * cheap * (1 - cut) < whole * 0.8 else 'BAD   what he does with a car is worth too much or nothing')
    best = sorted(((v, k) for k, v in rate.items()), reverse=True)
    print(f"one bike ${PAYS['bikes']:.0f}, the money train ${PAYS['money']:.0f} every {WAIT['money'] / 60:.0f} minutes, what the dog digs out ${statistics.mean(DIG) * 5:.0f}")
    print('ok    the money train pays between a truck and the armored car' if PAYS['hijack'] < PAYS['money'] < PAYS['armored'] else 'BAD   the money train is out of line')
    print('ok    neither bikes nor the money train are the best by the hour' if best[0][1] not in ('bikes', 'money') and last[0][1] not in ('bikes', 'money') else 'BAD   something new is the best by the hour')
