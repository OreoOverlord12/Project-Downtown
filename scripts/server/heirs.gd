class_name Heirs
extends RefCounted
## Works out who should take over when the host leaves: whoever has the best connection to
## everybody else, so the average ping is lowest and the fewest packets get lost. Before that
## come two questions: can the others reach them at all, and is their PC fast enough?

const LOSS_COSTS := 10.0 ## one lost packet in a hundred counts like this many ms of ping
const UNEVEN_COSTS := 0.3 ## how much it matters that one player has it worse than the average
const SLOW_PC := 5.0 ## see Neighbors.speed: from here on a full match could stutter
const FEW_CORES := 2 ## the host's side needs one for itself
const SETTLE_MS := 9000 ## by now two players who can reach each other should have managed to
const FALLBACK_PING := 80.0

class Info:
	var card := Neighbors.Card.new()
	var speed := 0.0
	var cores := 4
	var can_host := true
	var at := 0 ## when we first heard from them
	var links: Dictionary[int, Array] = {} ## who -> [ping or -1, loss]

var infos: Dictionary[int, Info] = {}
var order: Array[int] = [] ## best first
var why := {} ## id -> [how many they reach, cost], for the log and for tests


func info(id: int) -> Info:
	if not infos.has(id):
		infos[id] = Info.new()
		infos[id].card.id = id
		infos[id].at = Time.get_ticks_msec()
	return infos[id]


func forget(id: int) -> void:
	infos.erase(id)
	for i: Info in infos.values():
		i.links.erase(id)
	order.erase(id)


## How likely it is that "b" gets into a match that "a" hosts (0..1), and with what ping and loss.
func between(a: int, b: int, ping_a: float, ping_b: float) -> Array:
	var x := info(a)
	var y := info(b)
	var pings: Array[float] = []
	var losses: Array[float] = []
	for l: Array in [x.links.get(b, []), y.links.get(a, [])]:
		if not l.is_empty() and float(l[0]) >= 0.0:
			pings.append(l[0])
			losses.append(l[1])
	if not pings.is_empty():
		var n := pings.size()
		return [1.0, (pings[0] + pings[n - 1]) / 2.0, (losses[0] + losses[n - 1]) / 2.0]
	# Nothing measured. Over the present host it takes this long, and it can't be much worse.
	var guess := ping_a + ping_b if ping_a > 0.0 or ping_b > 0.0 else FALLBACK_PING
	var known := x.card.seen != "" and y.card.seen != ""
	var six := x.card.six != "" and y.card.six != ""
	if not known:
		return [0.4, guess, 0.0]
	if x.card.varies and y.card.varies:
		return [0.5 if six else 0.0, guess, 0.0] # two strict routers never find each other
	if x.card.strict or y.card.strict:
		return [0.9, guess, 0.0] # that needs a trick, but it works
	var now := Time.get_ticks_msec()
	return [0.9 if now - maxi(x.at, y.at) < SETTLE_MS else 0.6, guess, 0.0]


## Puts everybody in order. "pings" has the ping to the present host for each player who could
## take over or would come along.
func work_out(pings: Dictionary[int, float]) -> bool:
	var before := order.duplicate()
	var rank := {}
	why.clear()
	for a: int in pings:
		var x := info(a)
		var reached := 0.0
		var sum := 0.0
		var most := 0.0
		var count := 0
		for b: int in pings:
			if b == a:
				continue
			var r := between(a, b, pings[a], pings[b])
			reached += r[0]
			if float(r[0]) > 0.0:
				var cost := float(r[1]) + minf(float(r[2]), 40.0) * LOSS_COSTS
				sum += cost
				most = maxf(most, cost)
				count += 1
		var cost := 0.0
		if count > 0:
			cost = sum / count
			cost += (most - cost) * UNEVEN_COSTS
		else:
			cost = pings[a]
		if x.card.strict:
			cost += 25.0 # friends who join later have a harder time
		if x.speed > SLOW_PC or x.cores <= FEW_CORES:
			reached -= 1.2
			cost += 100.0
		elif x.speed <= 0.0:
			reached -= 0.6 # just joined, so we don't know their PC yet
		if not x.can_host:
			reached -= 100.0
		rank[a] = [reached, cost]
		why[a] = [snappedf(reached, 0.01), roundi(cost)]
	# Changing one's mind all the time helps nobody: whoever is first stays there until somebody
	# else is clearly better.
	var first: int = before[0] if not before.is_empty() else 0
	if rank.has(first):
		rank[first] = [rank[first][0] + 0.25, rank[first][1] * 0.85 - 4.0]
	order.assign(pings.keys())
	order.sort_custom(func(a: int, b: int) -> bool:
		if absf(rank[a][0] - rank[b][0]) > 0.35:
			return rank[a][0] > rank[b][0]
		return rank[a][1] < rank[b][1] if not is_equal_approx(rank[a][1], rank[b][1]) else a < b)
	return order != before
