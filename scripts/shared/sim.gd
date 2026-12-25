class_name Sim
extends RefCounted
## One tick of one player: guns and abilities first, then movement.


static func step(s: PlayerState, c: PlayerCmd, d: ClassDef, w: SimWorld, tick: int, ev: SimEvents) -> void:
	ev.clear()
	Loadout.step(s, c, d, w, tick, ev)
	Movement.step(s, c, d, w, tick, ev)
	s.buttons = c.buttons
