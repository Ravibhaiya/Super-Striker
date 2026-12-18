extends RefCounted
class_name TacticalAIBrain

## Autonomous Tactical AI Brain for 4v4 Turn-Based Slingshot Football.
## Every player on both teams shares the same universal objective:
## score in the opponent's goal and prevent the opponent from scoring in their own goal.
## No fixed roles (GK/DEF/MID/FWD) — each AI player dynamically evaluates the pitch state
## to decide between direct shots, bank shots, passes, clearances, intercepts, goal-line cover,
## and attacking support runs.

enum Intent {
	NONE = 0,
	SHOOT = 1,
	BANK_SHOT = 2,
	PASS = 3,
	CLEAR = 4,
	INTERCEPT = 5,
	DEFEND = 6,
	SUPPORT = 7,
	COLLECT_ITEM = 8,
	SCREEN = 9,
}

const PITCH_RECT := Rect2(168.0, 136.0, 944.0, 464.0)
const PITCH_CENTER := Vector2(640.0, 368.0)
const GOAL_Y_MIN := 260.0
const GOAL_Y_MAX := 476.0
const GOALPOST_RADIUS := 10.5
const CORNER_BUMPER_DEPTH := 52.0
const WALL_RESTITUTION_DISC := 0.86
const WALL_RESTITUTION_BALL := 0.93
const CORNER_BUMPER_RESTITUTION_DISC := 1.08
const CORNER_BUMPER_RESTITUTION_BALL := 1.20
const CORNER_MIN_POP_DISC := 270.0
const CORNER_MIN_POP_BALL := 420.0
const CORNER_BOOST_ADD := 95.0
const CORNER_TANGENT_KEEP := 0.93
const POST_RESTITUTION_DISC := 0.86
const POST_RESTITUTION_BALL := 0.94
const DISC_BALL_RESTITUTION := 1.06
const GOAL_SHIELD_OFFSET := 38.0
const GOAL_SHIELD_HALF_THICK := 10.0
const GOAL_SHIELD_Y_PAD := 16.0
const GOAL_SHIELD_RESTITUTION := 1.12

const _INV_SQRT2 := 0.7071067811865476
const _CORNER_VERTS: Array[Vector2] = [
	Vector2(168.0, 136.0),
	Vector2(1112.0, 136.0),
	Vector2(168.0, 600.0),
	Vector2(1112.0, 600.0),
]
const _CORNER_NORMALS: Array[Vector2] = [
	Vector2(_INV_SQRT2, _INV_SQRT2),
	Vector2(-_INV_SQRT2, _INV_SQRT2),
	Vector2(_INV_SQRT2, -_INV_SQRT2),
	Vector2(-_INV_SQRT2, -_INV_SQRT2),
]

var _cached_board_turn: int = -1
var _cached_board_by_team: Dictionary = {} # team_id -> board Dictionary


func invalidate_turn_cache() -> void:
	_cached_board_turn = -1
	_cached_board_by_team.clear()


## Deterministic-per-turn pseudo-random float in [-1.0, 1.0] for organic human-like reads
## (stable within a single aiming phase so intent arrows never flicker when the human drags!).
func _turn_hash_signed(turn_num: int, team_id: int, squad_idx: int, salt: int = 0) -> float:
	var h: int = (turn_num * 374761393 + team_id * 668265263 + squad_idx * 2147483647 + salt * 1274126177) & 0x7FFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7FFFFFFF
	h = h ^ (h >> 16)
	return (float(h % 2001) / 1000.0) - 1.0


## Subtle individual playstyle tendencies per athlete so the 4-player squad feels like
## 4 distinct human players with natural spacing and varied reads, while strictly preserving
## Priority 1 (Scoring) > Priority 2 (Saving/Defending) > Priority 3 (Magical Items).
func _get_athlete_persona(ath: StreetAthlete, turn_num: int) -> Dictionary:
	var idx: int = ath.squad_index % 4
	var turn_mix := _turn_hash_signed(turn_num, ath.team_id, idx, 11)
	match idx:
		0:
			# Poacher / clinical finisher — loves far-post angles & hunting rebounds
			return {
				"finisher_bias": 1.0,
				"bank_bias": 0.25,
				"press_bias": 0.30,
				"wing_pref": -0.55 if (turn_num % 2 == 0) else 0.35,
				"corner_pref": 1.0 if turn_mix >= 0.0 else -1.0,
				"organic_offset": Vector2(_turn_hash_signed(turn_num, ath.team_id, idx, 1) * 14.0, _turn_hash_signed(turn_num, ath.team_id, idx, 2) * 16.0),
			}
		1:
			# Playmaker / bank-shot artist — spots wall banks & through-ball layoffs
			return {
				"finisher_bias": 0.45,
				"bank_bias": 1.0,
				"press_bias": 0.20,
				"wing_pref": 0.65 if (turn_num % 2 == 0) else -0.45,
				"corner_pref": -1.0 if turn_mix >= 0.0 else 1.0,
				"organic_offset": Vector2(_turn_hash_signed(turn_num, ath.team_id, idx, 3) * 15.0, _turn_hash_signed(turn_num, ath.team_id, idx, 4) * 16.0),
			}
		2:
			# Pressing enforcer — sharp on 50/50 tackles, intercepts & physical duels
			return {
				"finisher_bias": 0.35,
				"bank_bias": 0.40,
				"press_bias": 1.0,
				"wing_pref": -0.30 if (turn_num % 3 == 0) else 0.50,
				"corner_pref": 1.0 if turn_mix >= 0.1 else -1.0,
				"organic_offset": Vector2(_turn_hash_signed(turn_num, ath.team_id, idx, 5) * 13.0, _turn_hash_signed(turn_num, ath.team_id, idx, 6) * 15.0),
			}
		_:
			# Calm sweeper / wide runner — wide spacing, counter outlets & goal-side reads
			return {
				"finisher_bias": 0.30,
				"bank_bias": 0.55,
				"press_bias": 0.55,
				"wing_pref": 0.25 if (turn_num % 2 == 0) else -0.60,
				"corner_pref": -1.0 if turn_mix >= -0.1 else 1.0,
				"organic_offset": Vector2(_turn_hash_signed(turn_num, ath.team_id, idx, 7) * 14.0, _turn_hash_signed(turn_num, ath.team_id, idx, 8) * 14.0),
			}


static func get_intent_color(intent: int, team_col: Color) -> Color:
	match intent:
		Intent.SHOOT:
			return PopUITheme.YELLOW.lerp(PopUITheme.CORAL, 0.35)
		Intent.BANK_SHOT:
			return PopUITheme.YELLOW
		Intent.PASS:
			return PopUITheme.LIME
		Intent.CLEAR:
			return team_col.lerp(PopUITheme.CREAM, 0.38)
		Intent.INTERCEPT:
			return PopUITheme.ORANGE
		Intent.DEFEND:
			return team_col.lerp(PopUITheme.CYAN, 0.30)
		Intent.SUPPORT:
			return team_col.lerp(PopUITheme.LIME, 0.28)
		Intent.COLLECT_ITEM:
			return Color("#C86BF5").lerp(PopUITheme.YELLOW, 0.25)
		Intent.SCREEN:
			return PopUITheme.CORAL.lerp(PopUITheme.ORANGE, 0.35)
		_:
			return team_col


## Helper: exact active Goal Shield bounce matching NeonArena._collide_entity_with_shield.
func _sim_collide_shield(pos: Vector2, vel: Vector2, rad: float, is_left: bool, is_ball: bool, max_spd: float) -> Dictionary:
	var shield_x := (PITCH_RECT.position.x + GOAL_SHIELD_OFFSET) if is_left else (PITCH_RECT.end.x - GOAL_SHIELD_OFFSET)
	var closest_y := clampf(pos.y, GOAL_Y_MIN - GOAL_SHIELD_Y_PAD, GOAL_Y_MAX + GOAL_SHIELD_Y_PAD)
	var closest := Vector2(shield_x, closest_y)
	var diff := pos - closest
	var dist_sq := diff.length_squared()
	var min_d := rad + GOAL_SHIELD_HALF_THICK
	if dist_sq >= min_d * min_d:
		return {"hit": false}
	var normal := (diff / sqrt(dist_sq)) if dist_sq > 0.0001 else (Vector2.RIGHT if is_left else Vector2.LEFT)
	var new_pos := closest + normal * min_d
	var new_vel := vel
	var vn := vel.dot(normal)
	if vn < 0.0:
		var out_n := maxf(absf(vn) * GOAL_SHIELD_RESTITUTION, 240.0 if is_ball else 180.0)
		new_vel = (vel - normal * vn) * 0.94 + normal * out_n
		if is_ball:
			new_vel = new_vel.limit_length(max_spd)
	return {"hit": true, "pos": new_pos, "vel": new_vel}


## Exact physics-accurate strike & ball-outcome simulator for AI decision making.
## Matches NeonArena physics 1:1 (shared friction helpers, walls, corner bumpers, goalposts,
## active goal shields, Power Surge boost, and magical pickup collection)
## and supports optional moving-ball prediction for timed one-timers and follow-ups.
func simulate_strike(
	arena: Node,
	ath: StreetAthlete,
	launch_vel: Vector2,
	team: Array[StreetAthlete],
	opponents: Array[StreetAthlete],
	team_id: int,
	moving_ball_vel: Vector2 = Vector2.ZERO,
	moving_ball_delay: float = 0.0
) -> Dictionary:
	if arena == null or arena.ball == null or ath == null or not launch_vel.is_finite():
		return {
			"hit_ball": false,
			"ball_hit_time": 99.0,
			"hit_teammate_first": false,
			"hit_opponent_first": false,
			"hit_opponent_target": null,
			"scored_enemy_goal": false,
			"scored_own_goal": false,
			"own_goal_danger": false,
			"ball_end_pos": PITCH_CENTER,
			"ball_init_vel": Vector2.ZERO,
			"ball_blocked_by_opp": false,
			"ball_blocked_by_mate": false,
			"ball_block_pos": Vector2.INF,
			"ball_rebound_pos": Vector2.INF,
			"ball_rebound_vel": Vector2.ZERO,
			"ball_bounced_wall": false,
			"ball_bounce_pos": Vector2.INF,
			"min_opp_clearance": 999.0,
			"min_dist_to_enemy_goal": 999.0,
			"ath_end_pos": ath.pos2d if ath != null else PITCH_CENTER,
			"contact_pos": PITCH_CENTER,
			"collected_pickup": null,
			"pickup_hit_time": 99.0,
		}
	var ball: StreetBall = arena.ball
	var attack_dir := 1.0 if team_id == 0 else -1.0
	var own_goal_x := PITCH_RECT.position.x if team_id == 0 else PITCH_RECT.end.x
	var own_goal := Vector2(own_goal_x, PITCH_CENTER.y)
	var enemy_goal_x := PITCH_RECT.end.x if team_id == 0 else PITCH_RECT.position.x
	var enemy_goal := Vector2(enemy_goal_x, PITCH_CENTER.y)

	var left_shield_on: bool = (int(arena.player_active_item) == MagicItems.ItemType.GOAL_SHIELD)
	var right_shield_on: bool = (int(arena.rival_active_item) == MagicItems.ItemType.GOAL_SHIELD)
	var is_power_surge: bool = (ath.active_magic_item == MagicItems.ItemType.POWER_SURGE)
	var ball_impulse_mult := 1.34 if is_power_surge else 1.0
	var eff_ball_max_spd := 2180.0 if is_power_surge else ball.max_speed

	var team_inv: Array[int] = arena.player_held_items if team_id == 0 else arena.rival_held_items
	var team_inv_full := team_inv.size() >= MagicItems.MAX_INVENTORY_SIZE
	var valid_pickups: Array[MagicalPickup] = []
	if not team_inv_full:
		for p_v in arena._active_pickups:
			if p_v != null and is_instance_valid(p_v) and not (p_v as MagicalPickup).is_collected:
				valid_pickups.append(p_v as MagicalPickup)
	var has_pickups := not valid_pickups.is_empty()

	var r := ath.body_radius
	var left := PITCH_RECT.position.x + r
	var right := PITCH_RECT.end.x - r
	var top := PITCH_RECT.position.y + r
	var bottom := PITCH_RECT.end.y - r
	var disc_corner_min_d := CORNER_BUMPER_DEPTH + r
	var disc_post_min_d := r + GOALPOST_RADIUS
	var disc_post_min_d_sq := disc_post_min_d * disc_post_min_d
	var ball_r := ball.radius
	var hit_r := r + ball_r
	var hit_r_sq := hit_r * hit_r
	var goalposts: Array[Vector2] = arena._goalposts

	var sim_pos := ath.pos2d
	var sim_vel := launch_vel
	var sim_ball_pos := ball.pos2d
	var sim_ball_vel := ball.velocity
	var has_delayed_ball := moving_ball_vel.length_squared() > 25.0
	if has_delayed_ball and moving_ball_delay <= 0.001:
		sim_ball_vel = moving_ball_vel
		has_delayed_ball = false
	var dt := 0.008
	var hit_ball := false
	var ball_hit_time := 99.0
	var hit_teammate_first := false
	var hit_opponent_first := false
	var hit_opponent_target: StreetAthlete = null
	var ball_init_vel := Vector2.ZERO
	var contact_pos := ball.pos2d
	var collected_pickup: MagicalPickup = null
	var pickup_hit_time := 99.0

	for step_i in range(90):
		var cur_t := float(step_i) * dt
		if has_delayed_ball and cur_t >= moving_ball_delay:
			sim_ball_vel = moving_ball_vel
			has_delayed_ball = false

		var spd_sq := sim_vel.length_squared()
		if spd_sq < 225.0:
			break
		var next_pos := sim_pos + sim_vel * dt
		sim_vel = StreetAthlete.apply_friction_vel(sim_vel, ath.linear_drag, ath.stop_decel, dt)

		if sim_ball_vel.length_squared() > 4.0:
			sim_ball_pos += sim_ball_vel * dt
			sim_ball_vel = StreetBall.apply_friction_vel(sim_ball_vel, ball.linear_drag, ball.stop_decel, eff_ball_max_spd, dt)
			if sim_ball_pos.y < PITCH_RECT.position.y + ball_r:
				sim_ball_pos.y = PITCH_RECT.position.y + ball_r
				if sim_ball_vel.y < 0.0:
					sim_ball_vel.y = absf(sim_ball_vel.y) * WALL_RESTITUTION_BALL
			elif sim_ball_pos.y > PITCH_RECT.end.y - ball_r:
				sim_ball_pos.y = PITCH_RECT.end.y - ball_r
				if sim_ball_vel.y > 0.0:
					sim_ball_vel.y = -absf(sim_ball_vel.y) * WALL_RESTITUTION_BALL
			var mb_in_goal_y := sim_ball_pos.y > GOAL_Y_MIN + ball_r * 0.18 and sim_ball_pos.y < GOAL_Y_MAX - ball_r * 0.18
			if not mb_in_goal_y:
				if sim_ball_pos.x < PITCH_RECT.position.x + ball_r:
					sim_ball_pos.x = PITCH_RECT.position.x + ball_r
					if sim_ball_vel.x < 0.0:
						sim_ball_vel.x = absf(sim_ball_vel.x) * WALL_RESTITUTION_BALL
				elif sim_ball_pos.x > PITCH_RECT.end.x - ball_r:
					sim_ball_pos.x = PITCH_RECT.end.x - ball_r
					if sim_ball_vel.x > 0.0:
						sim_ball_vel.x = -absf(sim_ball_vel.x) * WALL_RESTITUTION_BALL

		# Check magical pickup collection along athlete path
		if has_pickups and collected_pickup == null:
			for p in valid_pickups:
				var pr := r + p.pickup_radius
				if next_pos.distance_squared_to(p.pos2d) <= pr * pr:
					collected_pickup = p
					pickup_hit_time = float(step_i + 1) * dt
					break

		# Check obstructions before ball contact (squared distance avoids sqrt)
		if not hit_teammate_first:
			for mate in team:
				if mate == ath:
					continue
				var mr := r + mate.body_radius - 3.0
				if next_pos.distance_squared_to(mate.pos2d) < mr * mr:
					hit_teammate_first = true
					break
		if not hit_opponent_first:
			for opp in opponents:
				var orad := r + opp.body_radius - 3.0
				if next_pos.distance_squared_to(opp.pos2d) < orad * orad:
					hit_opponent_first = true
					hit_opponent_target = opp
					break

		# Check ball contact
		var ball_dist_sq := next_pos.distance_squared_to(sim_ball_pos)
		if ball_dist_sq <= hit_r_sq:
			var normal := (sim_ball_pos - next_pos) / sqrt(ball_dist_sq) if ball_dist_sq > 0.0001 else sim_vel.normalized()
			var rel_v := sim_ball_vel - sim_vel
			var vel_along_normal := rel_v.dot(normal)
			if vel_along_normal < -6.0:
				var inv_ma := 1.0 / ath.disc_mass
				var inv_mb := 1.0 / ball.mass
				var j := -(1.0 + DISC_BALL_RESTITUTION) * vel_along_normal / (inv_ma + inv_mb)
				ball_init_vel = (sim_ball_vel + normal * (j * inv_mb * ball_impulse_mult)).limit_length(eff_ball_max_spd)
				hit_ball = true
				ball_hit_time = float(step_i + 1) * dt
				contact_pos = next_pos
				sim_pos = next_pos
				break

		# Wall reflections for athlete
		if next_pos.x < left:
			next_pos.x = left
			if sim_vel.x < 0.0:
				sim_vel.x = absf(sim_vel.x) * WALL_RESTITUTION_DISC
		elif next_pos.x > right:
			next_pos.x = right
			if sim_vel.x > 0.0:
				sim_vel.x = -absf(sim_vel.x) * WALL_RESTITUTION_DISC
		if next_pos.y < top:
			next_pos.y = top
			if sim_vel.y < 0.0:
				sim_vel.y = absf(sim_vel.y) * WALL_RESTITUTION_DISC
		elif next_pos.y > bottom:
			next_pos.y = bottom
			if sim_vel.y > 0.0:
				sim_vel.y = -absf(sim_vel.y) * WALL_RESTITUTION_DISC

		# Inline zero-allocation corner bumper check (only when near pitch corners)
		if next_pos.x < PITCH_RECT.position.x + 150.0 or next_pos.x > PITCH_RECT.end.x - 150.0:
			if next_pos.y < PITCH_RECT.position.y + 150.0 or next_pos.y > PITCH_RECT.end.y - 150.0:
				for ci in range(4):
					var cv: Vector2 = _CORNER_VERTS[ci]
					var cn: Vector2 = _CORNER_NORMALS[ci]
					var dist_c := (next_pos - cv).dot(cn)
					if dist_c < disc_corner_min_d:
						var pen := disc_corner_min_d - dist_c
						next_pos += cn * pen
						var vn := sim_vel.dot(cn)
						if vn < -5.0:
							var out_n := maxf(absf(vn) * CORNER_BUMPER_RESTITUTION_DISC + CORNER_BOOST_ADD, CORNER_MIN_POP_DISC)
							sim_vel = ((sim_vel - cn * vn) * CORNER_TANGENT_KEEP + cn * out_n).limit_length(ath.max_launch_speed * 1.18)
						elif pen > 0.6 and vn < 110.0:
							var out_n := maxf(vn, CORNER_MIN_POP_DISC * 0.68)
							sim_vel = ((sim_vel - cn * vn) + cn * out_n).limit_length(ath.max_launch_speed * 1.18)
						break

		# Goalpost & active Goal Shield collision for athlete
		if next_pos.x < PITCH_RECT.position.x + 95.0 or next_pos.x > PITCH_RECT.end.x - 95.0:
			for post in goalposts:
				var dv := next_pos - post
				var pd_sq := dv.length_squared()
				if pd_sq < disc_post_min_d_sq and pd_sq > 0.0001:
					var pd := sqrt(pd_sq)
					var pn := dv / pd
					next_pos = post + pn * disc_post_min_d
					var vn := sim_vel.dot(pn)
					if vn < 0.0:
						sim_vel -= pn * ((1.0 + POST_RESTITUTION_DISC) * vn)
			if left_shield_on and next_pos.x < PITCH_RECT.position.x + 95.0:
				var s_res := _sim_collide_shield(next_pos, sim_vel, r, true, false, ath.max_launch_speed)
				if bool(s_res["hit"]):
					next_pos = s_res["pos"]
					sim_vel = s_res["vel"]
			elif right_shield_on and next_pos.x > PITCH_RECT.end.x - 95.0:
				var s_res := _sim_collide_shield(next_pos, sim_vel, r, false, false, ath.max_launch_speed)
				if bool(s_res["hit"]):
					next_pos = s_res["pos"]
					sim_vel = s_res["vel"]

		sim_pos = next_pos

	var result := {
		"hit_ball": hit_ball,
		"ball_hit_time": ball_hit_time,
		"hit_teammate_first": hit_teammate_first,
		"hit_opponent_first": hit_opponent_first,
		"hit_opponent_target": hit_opponent_target,
		"scored_enemy_goal": false,
		"scored_own_goal": false,
		"own_goal_danger": false,
		"ball_end_pos": sim_ball_pos,
		"ball_init_vel": ball_init_vel,
		"ball_blocked_by_opp": false,
		"ball_blocked_by_mate": false,
		"ball_block_pos": Vector2.INF,
		"ball_rebound_pos": Vector2.INF,
		"ball_rebound_vel": Vector2.ZERO,
		"ball_bounced_wall": false,
		"ball_bounce_pos": Vector2.INF,
		"min_opp_clearance": 999.0,
		"min_dist_to_enemy_goal": sim_ball_pos.distance_to(enemy_goal),
		"ath_end_pos": sim_pos,
		"contact_pos": contact_pos,
		"collected_pickup": collected_pickup,
		"pickup_hit_time": pickup_hit_time,
	}

	if not hit_ball:
		return result

	# Check immediate own-goal vector danger (never kick ball toward own goalmouth!)
	var init_dir := ball_init_vel.normalized()
	var to_own := (own_goal - sim_ball_pos).normalized()
	var ball_near_own := sim_ball_pos.distance_squared_to(own_goal) < 400.0 * 400.0
	if init_dir.dot(to_own) > 0.30 and (ball_near_own or ball_init_vel.length_squared() > 300.0 * 300.0):
		result["own_goal_danger"] = true

	# Trace the ball's resulting path with exact physics parity (including realistic blocker deflections!)
	var b_pos := sim_ball_pos
	var b_vel := ball_init_vel
	var br := ball_r
	var b_left := PITCH_RECT.position.x + br
	var b_right := PITCH_RECT.end.x - br
	var b_top := PITCH_RECT.position.y + br
	var b_bottom := PITCH_RECT.end.y - br
	var ball_corner_min_d := CORNER_BUMPER_DEPTH + br
	var b_dt := 0.010
	var min_opp_clear_sq := 999.0 * 999.0
	var min_eg_dist_sq := b_pos.distance_squared_to(enemy_goal)
	var blocked_opp := false
	var blocked_mate := false
	var block_pos := Vector2.INF
	var rebound_vel := Vector2.ZERO
	var bounced_wall := false
	var bounce_pos := Vector2.INF
	var scored_enemy := false
	var scored_own := false
	var own_danger := bool(result["own_goal_danger"])
	var min_pd := br + GOALPOST_RADIUS
	var min_pd_sq := min_pd * min_pd
	var deflected_opp: StreetAthlete = null
	var deflected_mate: StreetAthlete = null

	for _bstep in range(118):
		var b_spd_sq := b_vel.length_squared()
		if b_spd_sq < 225.0:
			break
		var nb := b_pos + b_vel * b_dt
		b_vel = StreetBall.apply_friction_vel(b_vel, ball.linear_drag, ball.stop_decel, eff_ball_max_spd, b_dt)

		var d_eg_sq := nb.distance_squared_to(enemy_goal)
		if d_eg_sq < min_eg_dist_sq:
			min_eg_dist_sq = d_eg_sq

		# Check if ball hits or passes close to opponents — physically deflect on solid contact
		# so blocked shots don't falsely register as goals and rebounds reflect real geometry!
		for opp in opponents:
			var diff_o := nb - opp.pos2d
			var d_opp_sq := diff_o.length_squared()
			if d_opp_sq < min_opp_clear_sq:
				min_opp_clear_sq = d_opp_sq
			var opp_blk := opp.body_radius + br + 2.0
			if d_opp_sq < opp_blk * opp_blk:
				if not blocked_opp:
					block_pos = nb
				blocked_opp = true
				var solid_r := opp.body_radius + br - 1.5
				if opp != deflected_opp and d_opp_sq < solid_r * solid_r and d_opp_sq > 0.0001:
					var d_o := sqrt(d_opp_sq)
					var n_o := diff_o / d_o
					nb = opp.pos2d + n_o * (solid_r + 1.5)
					var vn_o := b_vel.dot(n_o)
					if vn_o < 0.0:
						b_vel -= n_o * ((1.0 + 0.82) * vn_o)
						b_vel *= 0.84
						rebound_vel = b_vel
					deflected_opp = opp
					break

		# Check if ball hits a teammate — physically deflect so AI never shoots through its own squad!
		for mate in team:
			if mate == ath:
				continue
			var diff_m := nb - mate.pos2d
			var d_mate_sq := diff_m.length_squared()
			var mate_blk := mate.body_radius + br + 3.0
			if d_mate_sq < mate_blk * mate_blk:
				blocked_mate = true
				var solid_m := mate.body_radius + br - 1.5
				if mate != deflected_mate and d_mate_sq < solid_m * solid_m and d_mate_sq > 0.0001:
					var d_m := sqrt(d_mate_sq)
					var n_m := diff_m / d_m
					nb = mate.pos2d + n_m * (solid_m + 1.5)
					var vn_m := b_vel.dot(n_m)
					if vn_m < 0.0:
						b_vel -= n_m * ((1.0 + 0.80) * vn_m)
						b_vel *= 0.84
					deflected_mate = mate
				break

		# Active Goal Shield collisions for ball (checked before goal line!)
		if left_shield_on and nb.x < PITCH_RECT.position.x + 88.0:
			var sb_l := _sim_collide_shield(nb, b_vel, br, true, true, eff_ball_max_spd)
			if bool(sb_l["hit"]):
				nb = sb_l["pos"]
				b_vel = sb_l["vel"]
				if not bounced_wall:
					bounce_pos = nb
				bounced_wall = true
				if team_id == 1:
					blocked_opp = true
					if block_pos == Vector2.INF:
						block_pos = nb
					rebound_vel = b_vel
		elif right_shield_on and nb.x > PITCH_RECT.end.x - 88.0:
			var sb_r := _sim_collide_shield(nb, b_vel, br, false, true, eff_ball_max_spd)
			if bool(sb_r["hit"]):
				nb = sb_r["pos"]
				b_vel = sb_r["vel"]
				if not bounced_wall:
					bounce_pos = nb
				bounced_wall = true
				if team_id == 0:
					blocked_opp = true
					if block_pos == Vector2.INF:
						block_pos = nb
					rebound_vel = b_vel

		# Goal line checks
		var in_goal_y := nb.y > GOAL_Y_MIN + br * 0.18 and nb.y < GOAL_Y_MAX - br * 0.18
		if in_goal_y:
			if (team_id == 0 and nb.x > PITCH_RECT.end.x + br * 0.35) or (team_id == 1 and nb.x < PITCH_RECT.position.x - br * 0.35):
				scored_enemy = true
				b_pos = nb
				break
			if (team_id == 0 and nb.x < PITCH_RECT.position.x - br * 0.35) or (team_id == 1 and nb.x > PITCH_RECT.end.x + br * 0.35):
				scored_own = true
				own_danger = true
				b_pos = nb
				break

		# Check if ball travels dangerously into own goalmouth area (including off rebounds/deflections!)
		if nb.y > GOAL_Y_MIN - 52.0 and nb.y < GOAL_Y_MAX + 52.0:
			if nb.distance_squared_to(own_goal) < 185.0 * 185.0:
				if (nb.x - b_pos.x) * attack_dir < -0.9:
					own_danger = true

		# Goalpost collisions (only check when near endlines)
		if nb.x < PITCH_RECT.position.x + 70.0 or nb.x > PITCH_RECT.end.x - 70.0:
			for post in goalposts:
				var dv := nb - post
				var pd_sq := dv.length_squared()
				if pd_sq < min_pd_sq and pd_sq > 0.0001:
					var pd := sqrt(pd_sq)
					var pn := dv / pd
					nb = post + pn * min_pd
					var vn := b_vel.dot(pn)
					if vn < 0.0:
						b_vel -= pn * ((1.0 + POST_RESTITUTION_BALL) * vn)
						if block_pos == Vector2.INF and nb.distance_squared_to(enemy_goal) < 180.0 * 180.0:
							block_pos = nb
							rebound_vel = b_vel

		# Wall bounces
		var hit_w := false
		if nb.y < b_top:
			nb.y = b_top
			if b_vel.y < 0.0:
				b_vel.y = absf(b_vel.y) * WALL_RESTITUTION_BALL
				hit_w = true
		elif nb.y > b_bottom:
			nb.y = b_bottom
			if b_vel.y > 0.0:
				b_vel.y = -absf(b_vel.y) * WALL_RESTITUTION_BALL
				hit_w = true

		if not in_goal_y:
			if nb.x < b_left:
				nb.x = b_left
				if b_vel.x < 0.0:
					b_vel.x = absf(b_vel.x) * WALL_RESTITUTION_BALL
					hit_w = true
			elif nb.x > b_right:
				nb.x = b_right
				if b_vel.x > 0.0:
					b_vel.x = -absf(b_vel.x) * WALL_RESTITUTION_BALL
					hit_w = true

		# Inline zero-allocation corner bumper check for ball
		if nb.x < PITCH_RECT.position.x + 150.0 or nb.x > PITCH_RECT.end.x - 150.0:
			if nb.y < PITCH_RECT.position.y + 150.0 or nb.y > PITCH_RECT.end.y - 150.0:
				for ci in range(4):
					var cv: Vector2 = _CORNER_VERTS[ci]
					var cn: Vector2 = _CORNER_NORMALS[ci]
					var dist_c := (nb - cv).dot(cn)
					if dist_c < ball_corner_min_d:
						var pen := ball_corner_min_d - dist_c
						nb += cn * pen
						var vn := b_vel.dot(cn)
						if vn < -5.0:
							var out_n := maxf(absf(vn) * CORNER_BUMPER_RESTITUTION_BALL + CORNER_BOOST_ADD, CORNER_MIN_POP_BALL)
							b_vel = ((b_vel - cn * vn) * CORNER_TANGENT_KEEP + cn * out_n).limit_length(eff_ball_max_spd)
							hit_w = true
						elif pen > 0.6 and vn < 130.0:
							var out_n := maxf(vn, CORNER_MIN_POP_BALL * 0.68)
							b_vel = ((b_vel - cn * vn) + cn * out_n).limit_length(eff_ball_max_spd)
						break

		if hit_w:
			if not bounced_wall:
				bounce_pos = nb
			bounced_wall = true
			# Detect dangerous rebound heading back toward own goal
			if b_vel.length_squared() > 240.0 * 240.0 and nb.distance_squared_to(own_goal) < 385.0 * 385.0:
				if b_vel.normalized().dot((own_goal - nb).normalized()) > 0.50:
					own_danger = true

		b_pos = nb

	# Extra safety check: if ball ended much closer to own goal than it started while in own half
	if sim_ball_pos.distance_to(own_goal) < 380.0 and b_pos.distance_to(own_goal) < sim_ball_pos.distance_to(own_goal) - 28.0:
		if absf(b_pos.y - PITCH_CENTER.y) < 155.0:
			own_danger = true

	result["scored_enemy_goal"] = scored_enemy
	result["scored_own_goal"] = scored_own
	result["own_goal_danger"] = own_danger
	result["ball_end_pos"] = b_pos
	result["ball_blocked_by_opp"] = blocked_opp
	result["ball_blocked_by_mate"] = blocked_mate
	result["ball_block_pos"] = block_pos
	result["ball_rebound_pos"] = b_pos if block_pos != Vector2.INF else Vector2.INF
	result["ball_rebound_vel"] = rebound_vel
	result["ball_bounced_wall"] = bounced_wall
	result["ball_bounce_pos"] = bounce_pos
	result["min_opp_clearance"] = sqrt(min_opp_clear_sq)
	result["min_dist_to_enemy_goal"] = sqrt(min_eg_dist_sq)
	return result


## Predicts a moving ball's exact trajectory (including wall bounces, corner bumpers,
## goalposts, and active goal shields) for intercept timing, rebounds, and one-timers.
func _predict_ball_trajectory(
	arena: Node,
	start_pos: Vector2,
	start_vel: Vector2,
	start_time: float,
	max_duration: float = 1.15,
	dt: float = 0.016,
	is_power_surge: bool = false
) -> Array[Dictionary]:
	var waypoints: Array[Dictionary] = []
	if start_vel.length_squared() < 225.0:
		return waypoints
	var ball: StreetBall = arena.ball
	var br: float = ball.radius
	var eff_max_spd: float = 2180.0 if is_power_surge else ball.max_speed
	var b_left := PITCH_RECT.position.x + br
	var b_right := PITCH_RECT.end.x - br
	var b_top := PITCH_RECT.position.y + br
	var b_bottom := PITCH_RECT.end.y - br
	var ball_corner_min_d := CORNER_BUMPER_DEPTH + br
	var min_pd := br + GOALPOST_RADIUS
	var min_pd_sq := min_pd * min_pd
	var goalposts: Array[Vector2] = arena._goalposts
	var left_shield_on: bool = (int(arena.player_active_item) == MagicItems.ItemType.GOAL_SHIELD)
	var right_shield_on: bool = (int(arena.rival_active_item) == MagicItems.ItemType.GOAL_SHIELD)

	var b_pos := start_pos
	var b_vel := start_vel
	var bounced_any := false
	var steps := int(max_duration / dt)

	for step_i in range(steps):
		if b_vel.length_squared() < 225.0:
			break
		var nb := b_pos + b_vel * dt
		b_vel = StreetBall.apply_friction_vel(b_vel, ball.linear_drag, ball.stop_decel, eff_max_spd, dt)
		var hit_w := false

		if left_shield_on and nb.x < PITCH_RECT.position.x + 88.0:
			var sb_l := _sim_collide_shield(nb, b_vel, br, true, true, eff_max_spd)
			if bool(sb_l["hit"]):
				nb = sb_l["pos"]
				b_vel = sb_l["vel"]
				hit_w = true
		elif right_shield_on and nb.x > PITCH_RECT.end.x - 88.0:
			var sb_r := _sim_collide_shield(nb, b_vel, br, false, true, eff_max_spd)
			if bool(sb_r["hit"]):
				nb = sb_r["pos"]
				b_vel = sb_r["vel"]
				hit_w = true

		var in_goal_y := nb.y > GOAL_Y_MIN + br * 0.18 and nb.y < GOAL_Y_MAX - br * 0.18
		if in_goal_y and (nb.x > PITCH_RECT.end.x + br * 0.35 or nb.x < PITCH_RECT.position.x - br * 0.35):
			waypoints.append({"t": start_time + float(step_i + 1) * dt, "pos": nb, "vel": b_vel, "bounced": bounced_any})
			break

		if nb.x < PITCH_RECT.position.x + 70.0 or nb.x > PITCH_RECT.end.x - 70.0:
			for post in goalposts:
				var dv := nb - post
				var pd_sq := dv.length_squared()
				if pd_sq < min_pd_sq and pd_sq > 0.0001:
					var pd := sqrt(pd_sq)
					var pn := dv / pd
					nb = post + pn * min_pd
					var vn := b_vel.dot(pn)
					if vn < 0.0:
						b_vel -= pn * ((1.0 + POST_RESTITUTION_BALL) * vn)
						hit_w = true

		if nb.y < b_top:
			nb.y = b_top
			if b_vel.y < 0.0:
				b_vel.y = absf(b_vel.y) * WALL_RESTITUTION_BALL
				hit_w = true
		elif nb.y > b_bottom:
			nb.y = b_bottom
			if b_vel.y > 0.0:
				b_vel.y = -absf(b_vel.y) * WALL_RESTITUTION_BALL
				hit_w = true

		if not in_goal_y:
			if nb.x < b_left:
				nb.x = b_left
				if b_vel.x < 0.0:
					b_vel.x = absf(b_vel.x) * WALL_RESTITUTION_BALL
					hit_w = true
			elif nb.x > b_right:
				nb.x = b_right
				if b_vel.x > 0.0:
					b_vel.x = -absf(b_vel.x) * WALL_RESTITUTION_BALL
					hit_w = true

		if nb.x < PITCH_RECT.position.x + 150.0 or nb.x > PITCH_RECT.end.x - 150.0:
			if nb.y < PITCH_RECT.position.y + 150.0 or nb.y > PITCH_RECT.end.y - 150.0:
				for ci in range(4):
					var cv: Vector2 = _CORNER_VERTS[ci]
					var cn: Vector2 = _CORNER_NORMALS[ci]
					var dist_c := (nb - cv).dot(cn)
					if dist_c < ball_corner_min_d:
						var pen := ball_corner_min_d - dist_c
						nb += cn * pen
						var vn := b_vel.dot(cn)
						if vn < -5.0:
							var out_n := maxf(absf(vn) * CORNER_BUMPER_RESTITUTION_BALL + CORNER_BOOST_ADD, CORNER_MIN_POP_BALL)
							b_vel = ((b_vel - cn * vn) * CORNER_TANGENT_KEEP + cn * out_n).limit_length(eff_max_spd)
							hit_w = true
						break

		if hit_w:
			bounced_any = true
		b_pos = nb
		if hit_w or (step_i % 3 == 2):
			waypoints.append({"t": start_time + float(step_i + 1) * dt, "pos": b_pos, "vel": b_vel, "bounced": bounced_any})

	return waypoints


## Physics-accurate travel time for an athlete covering `dist` with initial `launch_spd`.
func _estimate_arrival_time(ath: StreetAthlete, dist: float, launch_spd: float) -> float:
	if dist <= 1.0:
		return 0.0
	if launch_spd < 20.0:
		return 99.0
	var k := maxf(ath.linear_drag, 0.05)
	var ratio := (dist * k) / launch_spd
	if ratio >= 0.96:
		return 99.0
	return -log(1.0 - ratio) / k


## Analyses every manually aimed (or currently dragged) player-team athlete
## so remaining AI teammates dynamically react: backing off into support/rebound/defence
## when the human strikes, receiving passes, clearing shot corridors (including bank shots),
## avoiding duplicate magic pickup chases, or stepping up when the human aims away.
func analyze_user_plans(arena: Node) -> Dictionary:
	if arena == null or arena.ball == null:
		return {
			"any_user_aimed": false,
			"user_striking_ball": false,
			"user_strike_time": 99.0,
			"user_shot_scored": false,
			"user_shot_blocked": false,
			"user_clearing": false,
			"user_intercepting": false,
			"has_rebound_zone": false,
			"rebound_zone": Vector2.ZERO,
			"user_shot_origin": Vector2.ZERO,
			"predicted_ball_pos": PITCH_CENTER,
			"predicted_ball_dir": Vector2.ZERO,
			"predicted_ball_vel": Vector2.ZERO,
			"predicted_ball_path": [],
			"user_passing_to": null,
			"user_attack_runner": null,
			"user_runner_dest": Vector2.ZERO,
			"user_defending": false,
			"user_defender_count": 0,
			"user_planned_destinations": [],
			"user_lanes": [],
			"user_trajectories": [],
			"user_collecting_pickups": [],
		}
	var ball: StreetBall = arena.ball
	var user_striking_ball := false
	var user_strike_time := 99.0
	var user_shot_scored := false
	var user_shot_blocked := false
	var user_clearing := false
	var user_intercepting := false
	var rebound_zone := Vector2.ZERO
	var has_rebound_zone := false
	var predicted_ball_pos := ball.pos2d
	var predicted_ball_dir := Vector2.ZERO
	var predicted_ball_vel := Vector2.ZERO
	var predicted_ball_path: Array[Dictionary] = []
	var user_bounced_wall := false
	var user_bounce_pos := Vector2.INF
	var user_passing_to: StreetAthlete = null
	var user_attack_runner: StreetAthlete = null
	var user_runner_dest := Vector2.ZERO
	var user_defending := false
	var user_defender_count := 0
	var any_user_aimed := false
	var user_planned_destinations: Array[Vector2] = []
	var user_lanes: Array[Dictionary] = []
	var user_trajectories: Array[Dictionary] = []
	var user_shot_origin := Vector2.ZERO
	var user_collecting_pickups: Array[MagicalPickup] = []
	var ball_in_own_half := ball.pos2d.x < PITCH_CENTER.x + 50.0

	for ath_v in arena.player_team:
		var ath: StreetAthlete = ath_v
		var planned_vel := Vector2.ZERO
		if ath == arena._dragging_athlete:
			planned_vel = arena._compute_launch_velocity(ath, arena._drag_pitch_pos, arena._drag_anchor_pos)
		elif ath.is_manual_aim and ath.has_aim:
			planned_vel = ath.aim_velocity
		else:
			continue

		if planned_vel.length() < 25.0:
			user_planned_destinations.append(ath.pos2d)
			continue
		any_user_aimed = true

		var sim := simulate_strike(arena, ath, planned_vel, arena.player_team, arena.rival_team, 0)
		var end_pt: Vector2 = sim["ath_end_pos"]
		user_planned_destinations.append(end_pt)
		user_lanes.append({"start": ath.pos2d, "end": end_pt, "ath": ath})
		user_trajectories.append({"ath": ath, "start": ath.pos2d, "vel": planned_vel})

		var u_pickup: Variant = sim.get("collected_pickup", null)
		if u_pickup != null and u_pickup is MagicalPickup and not user_collecting_pickups.has(u_pickup):
			user_collecting_pickups.append(u_pickup as MagicalPickup)

		if bool(sim["hit_ball"]):
			var hit_t: float = float(sim["ball_hit_time"])
			# Prioritize the earliest human striker as the primary ball-outcome driver
			if not user_striking_ball or hit_t < user_strike_time:
				user_striking_ball = true
				user_strike_time = hit_t
				user_shot_origin = ath.pos2d
				var b_vel: Vector2 = sim["ball_init_vel"]
				predicted_ball_vel = b_vel
				predicted_ball_dir = b_vel.normalized() if b_vel.length_squared() > 0.01 else planned_vel.normalized()
				predicted_ball_pos = sim["ball_end_pos"]
				user_shot_scored = bool(sim["scored_enemy_goal"])
				user_shot_blocked = bool(sim["ball_blocked_by_opp"])
				user_bounced_wall = bool(sim["ball_bounced_wall"])
				user_bounce_pos = sim["ball_bounce_pos"]
				user_clearing = ball_in_own_half and not user_shot_scored and (predicted_ball_pos.x - ball.pos2d.x) > 105.0
				var is_surge := (ath.active_magic_item == MagicItems.ItemType.POWER_SURGE)
				predicted_ball_path = _predict_ball_trajectory(arena, ball.pos2d, b_vel, hit_t, 1.15, 0.018, is_surge)
				has_rebound_zone = false
				user_passing_to = null

				if user_shot_blocked and Vector2(sim["ball_block_pos"]) != Vector2.INF:
					var bp: Vector2 = sim["ball_block_pos"]
					var reb_end: Vector2 = sim.get("ball_rebound_pos", Vector2.INF)
					if reb_end != Vector2.INF and reb_end.distance_to(bp) > 20.0:
						# Position slightly behind the exact physics-deflected rebound spot facing the enemy goal!
						var to_eg := (Vector2(PITCH_RECT.end.x, PITCH_CENTER.y) - reb_end).normalized()
						rebound_zone = _clamp_to_pitch_margin(reb_end - to_eg * 56.0, 74.0)
					else:
						var spill_y := -95.0 if bp.y > PITCH_CENTER.y else 95.0
						rebound_zone = _clamp_to_pitch_margin(Vector2(bp.x - 110.0, bp.y + spill_y), 76.0)
					has_rebound_zone = true
				elif not user_shot_scored:
					var best_recv: StreetAthlete = null
					var best_recv_d := 265.0
					for mate_v in arena.player_team:
						var mate: StreetAthlete = mate_v
						if mate == ath or mate == arena._dragging_athlete or (mate.is_manual_aim and mate.has_aim):
							continue
						# Check both final resting spot and moving-ball waypoints for crisp through-balls!
						var d: float = mate.pos2d.distance_to(predicted_ball_pos)
						for wp in predicted_ball_path:
							var wp_pos: Vector2 = wp["pos"]
							if wp_pos.x > PITCH_CENTER.x + 20.0:
								d = minf(d, mate.pos2d.distance_to(wp_pos))
						if d < best_recv_d and (predicted_ball_pos.x > PITCH_CENTER.x + 30.0 or d < 190.0):
							best_recv_d = d
							best_recv = mate
					if best_recv != null:
						user_passing_to = best_recv
		else:
			if bool(sim["hit_opponent_first"]):
				user_intercepting = true
			var dx: float = end_pt.x - ath.pos2d.x
			if dx > 55.0 and end_pt.x > ball.pos2d.x - 80.0:
				user_attack_runner = ath
				user_runner_dest = end_pt
			elif dx < -55.0 or end_pt.x < PITCH_RECT.position.x + 300.0:
				user_defending = true
				user_defender_count += 1

	# Reserve the human's predicted ball shot corridor (including banked V-paths!) so AI teammates clear out!
	if user_striking_ball and (user_shot_scored or predicted_ball_dir.x > 0.25 or user_bounced_wall):
		if user_bounced_wall and user_bounce_pos != Vector2.INF:
			user_lanes.append({"start": ball.pos2d, "end": user_bounce_pos, "ath": null})
			user_lanes.append({"start": user_bounce_pos, "end": predicted_ball_pos, "ath": null})
		else:
			user_lanes.append({"start": ball.pos2d, "end": predicted_ball_pos, "ath": null})

	return {
		"any_user_aimed": any_user_aimed,
		"user_striking_ball": user_striking_ball,
		"user_strike_time": user_strike_time,
		"user_shot_scored": user_shot_scored,
		"user_shot_blocked": user_shot_blocked,
		"user_clearing": user_clearing,
		"user_intercepting": user_intercepting,
		"has_rebound_zone": has_rebound_zone,
		"rebound_zone": rebound_zone,
		"user_shot_origin": user_shot_origin,
		"predicted_ball_pos": predicted_ball_pos,
		"predicted_ball_dir": predicted_ball_dir,
		"predicted_ball_vel": predicted_ball_vel,
		"predicted_ball_path": predicted_ball_path,
		"user_passing_to": user_passing_to,
		"user_attack_runner": user_attack_runner,
		"user_runner_dest": user_runner_dest,
		"user_defending": user_defending,
		"user_defender_count": user_defender_count,
		"user_planned_destinations": user_planned_destinations,
		"user_lanes": user_lanes,
		"user_trajectories": user_trajectories,
		"user_collecting_pickups": user_collecting_pickups,
	}


## Main entry point: plans autonomous tactical decisions for all non-manually-aimed athletes on `team`.
func plan_team(
	arena: Node,
	team: Array[StreetAthlete],
	opponents: Array[StreetAthlete],
	team_id: int,
	diff_cfg: Dictionary,
	user_ctx: Dictionary,
	is_final_launch: bool = false
) -> void:
	if arena == null or arena.ball == null:
		return
	var candidates: Array[StreetAthlete] = []
	for ath in team:
		if ath == null or not is_instance_valid(ath):
			continue
		if team_id == 0 and ((ath.is_manual_aim and ath.has_aim) or ath == arena._dragging_athlete):
			continue
		candidates.append(ath)
	if candidates.is_empty():
		return
	plan_candidates(arena, candidates, team, opponents, team_id, diff_cfg, user_ctx, is_final_launch)


## Plans autonomous tactical decisions for a list of equal, role-free athletes.
func plan_candidates(
	arena: Node,
	candidates: Array[StreetAthlete],
	team: Array[StreetAthlete],
	opponents: Array[StreetAthlete],
	team_id: int,
	diff_cfg: Dictionary,
	user_ctx: Dictionary,
	_is_final_launch: bool = false
) -> void:
	if arena == null or arena.ball == null or candidates.is_empty():
		return
	var ball: StreetBall = arena.ball
	var attack_dir := 1.0 if team_id == 0 else -1.0
	var enemy_goal := Vector2(PITCH_RECT.end.x if team_id == 0 else PITCH_RECT.position.x, PITCH_CENTER.y)
	var own_goal := Vector2(PITCH_RECT.position.x if team_id == 0 else PITCH_RECT.end.x, PITCH_CENTER.y)

	# Difficulty profile (AI teammates stay smart & helpful even on Chill, while scaling sharper on Pro/Legend)
	var raw_acc: float = float(diff_cfg.get("ai_shot_accuracy", 0.88))
	var raw_agg: float = float(diff_cfg.get("ai_press_aggression", 0.90))
	var raw_spd: float = float(diff_cfg.get("ai_speed_mult", 0.96))
	var raw_fore: float = float(diff_cfg.get("ai_foresight", 0.74))

	var accuracy: float = clampf(raw_acc + 0.10, 0.88, 0.99) if team_id == 0 else raw_acc
	var aggression: float = clampf(raw_agg + 0.06, 0.86, 1.05) if team_id == 0 else raw_agg
	var speed_mult: float = 1.0 if team_id == 0 else clampf(raw_spd, 0.78, 1.02)
	var foresight: float = maxf(raw_fore, 0.78) if team_id == 0 else raw_fore
	var target_spread: float = 0.0 if team_id == 0 else lerpf(28.0, 1.5, clampf(accuracy, 0.0, 1.0))

	# Deep Board-State Analysis (cached per turn per team while board is stationary during aiming)
	var cur_turn: int = int(arena.turn_number)
	if _cached_board_turn != cur_turn:
		_cached_board_turn = cur_turn
		_cached_board_by_team.clear()
	var board: Dictionary
	if _cached_board_by_team.has(team_id):
		board = _cached_board_by_team[team_id]
	else:
		board = _analyze_board_state(arena, team, opponents, team_id, own_goal, enemy_goal, attack_dir)
		_cached_board_by_team[team_id] = board

	var user_striking: bool = bool(user_ctx.get("user_striking_ball", false))
	var user_strike_time: float = float(user_ctx.get("user_strike_time", 99.0))
	var user_shot_scored: bool = bool(user_ctx.get("user_shot_scored", false))
	var user_clearing: bool = bool(user_ctx.get("user_clearing", false))
	var user_intercepting: bool = bool(user_ctx.get("user_intercepting", false))
	var pred_ball: Vector2 = user_ctx.get("predicted_ball_pos", ball.pos2d)
	var pred_ball_vel: Vector2 = user_ctx.get("predicted_ball_vel", Vector2.ZERO)
	var user_passing_to: StreetAthlete = user_ctx.get("user_passing_to", null)
	var user_runner: StreetAthlete = user_ctx.get("user_attack_runner", null)
	var user_runner_dest: Vector2 = user_ctx.get("user_runner_dest", Vector2.ZERO)
	var user_defending: bool = bool(user_ctx.get("user_defending", false))
	var has_rebound_zone: bool = bool(user_ctx.get("has_rebound_zone", false))
	var rebound_zone: Vector2 = user_ctx.get("rebound_zone", Vector2.ZERO)
	if user_clearing and not has_rebound_zone:
		# Human is clearing upfield — send an attacking teammate to win the second ball!
		rebound_zone = _clamp_to_pitch_margin(pred_ball + Vector2(attack_dir * 38.0, 0.0), 74.0)
		has_rebound_zone = true
	var claimed_pickups: Array[MagicalPickup] = []
	var u_pickups_raw: Variant = user_ctx.get("user_collecting_pickups", [])
	if u_pickups_raw is Array:
		for up in u_pickups_raw:
			if up is MagicalPickup:
				claimed_pickups.append(up as MagicalPickup)

	# Reserved target destinations, ball shot corridors, AND time-parameterized athlete trajectories
	var reserved_targets: Array[Vector2] = []
	var reserved_lanes: Array[Dictionary] = []
	var planned_trajectories: Array[Dictionary] = []
	var user_dests: Variant = user_ctx.get("user_planned_destinations", [])
	if user_dests is Array:
		for ud in user_dests:
			if ud is Vector2:
				reserved_targets.append(ud as Vector2)
	var u_lanes: Variant = user_ctx.get("user_lanes", [])
	if u_lanes is Array:
		for ul in u_lanes:
			if ul is Dictionary:
				reserved_lanes.append(ul as Dictionary)
	var u_trajs: Variant = user_ctx.get("user_trajectories", [])
	if u_trajs is Array:
		for ut in u_trajs:
			if ut is Dictionary:
				planned_trajectories.append(ut as Dictionary)

	var ball_in_own_half: bool = bool(board["ball_in_own_half"])
	var ball_in_danger: bool = bool(board["ball_in_danger"])
	var ball_in_def_third: bool = bool(board.get("ball_in_def_third", ball_in_danger))
	var threat_urgency: float = float(board["threat_urgency"])
	var threat_has_scoring_shot: bool = bool(board.get("threat_has_scoring_shot", false))
	var own_shield_active: bool = bool(board.get("own_shield_active", false))
	var enemy_shield_active: bool = bool(board.get("enemy_shield_active", false))
	var high_threat: bool = (not own_shield_active) and (threat_urgency > 0.55 or threat_has_scoring_shot)
	var urgent_defence: bool = (not own_shield_active) and (ball_in_danger or ball_in_def_third or threat_has_scoring_shot or (ball_in_own_half and threat_urgency > 0.68))

	# 1. Primary Ball-Action Negotiation (all candidates evaluated equally — no fixed roles!)
	var primary_actor: StreetAthlete = null
	var primary_plan: Dictionary = {}
	var best_primary_score := -99999.0

	if not user_striking and not candidates.is_empty():
		for ath in candidates:
			var eval_res := _evaluate_ball_actions_for_athlete(
				arena, ath, team, opponents, team_id, own_goal, enemy_goal, attack_dir,
				board, aggression, speed_mult, foresight, target_spread, user_runner, user_runner_dest,
				reserved_lanes, planned_trajectories
			)
			var sc: float = float(eval_res["score"])
			if sc > best_primary_score:
				best_primary_score = sc
				primary_actor = ath
				primary_plan = eval_res

	# Check if our primary actor is outpaced by a rival striker in our defensive zone or against a lethal shot:
	# If the rival will hit the ball significantly before us, our planned strike won't connect cleanly —
	# switch to an active INTERCEPT (shot-lane block or tackle) unless we win the race for a clean counter-goal!
	var already_has_interceptor: bool = user_intercepting
	if primary_actor != null and foresight >= 0.45 and not own_shield_active and not already_has_interceptor:
		var primary_threat: StreetAthlete = board["primary_threat"]
		var rival_fast_t: float = float(board["rival_fastest_time"])
		var my_hit_t: float = float(primary_plan.get("hit_time", 99.0))
		var my_scored_clean: bool = bool(primary_plan.get("scored_clean", false))
		var ball_in_def_zone: bool = ball_in_def_third or float(board["ball_dist_to_own"]) < 460.0
		var clearly_beaten_to_ball := my_hit_t > rival_fast_t + (0.08 if threat_has_scoring_shot else 0.11)
		var doomed_goal_chase := my_scored_clean and threat_has_scoring_shot and (my_hit_t > rival_fast_t + 0.08)
		var late_non_goal := (not my_scored_clean) and clearly_beaten_to_ball and best_primary_score < 660.0
		if primary_threat != null and (ball_in_def_zone or threat_has_scoring_shot) and threat_urgency > 0.48 and (doomed_goal_chase or late_non_goal):
			var intercept_res := _evaluate_intercept_for_athlete(
				arena, primary_actor, team, opponents, team_id, own_goal, attack_dir,
				board, speed_mult, foresight, reserved_targets, reserved_lanes, planned_trajectories
			)
			var int_sc: float = float(intercept_res["score"])
			if Vector2(intercept_res["vel"]).length() > 35.0 and (doomed_goal_chase or int_sc > best_primary_score):
				primary_plan = intercept_res
				best_primary_score = int_sc
				already_has_interceptor = true

	var primary_has_clean_shot := primary_actor != null and (
		bool(primary_plan.get("scored_clean", false))
		or (int(primary_plan.get("intent", Intent.NONE)) in [Intent.SHOOT, Intent.BANK_SHOT] and best_primary_score >= 600.0)
	)
	# Strictly at most ONE player per team (human OR AI) goes for a magical item at a time.
	var team_collector_assigned: bool = not claimed_pickups.is_empty()
	var primary_pickup_v: Variant = primary_plan.get("collected_pickup", null) if primary_actor != null else null
	if primary_pickup_v is MagicalPickup:
		team_collector_assigned = true
		if not claimed_pickups.has(primary_pickup_v):
			claimed_pickups.append(primary_pickup_v as MagicalPickup)

	# Priority 3 (Primary Actor fallback): Only peel off for a magical item if NO urgent defence,
	# low rival threat, NO clean scoring shot, and no strong ball play exists.
	var active_pickups: Array[MagicalPickup] = board["active_pickups"]
	var held_count_base: int = int(board.get("team_item_count", 0))
	var team_inv_full: bool = (held_count_base + claimed_pickups.size()) >= MagicItems.MAX_INVENTORY_SIZE
	var primary_item_cap := 320.0 if enemy_shield_active else 210.0
	if not team_inv_full and not team_collector_assigned and not active_pickups.is_empty() and primary_actor != null and not urgent_defence and threat_urgency < 0.46 and not primary_has_clean_shot and best_primary_score < primary_item_cap:
		var best_p_item_plan: Dictionary = {}
		var best_p_item_score := 185.0
		for pickup in active_pickups:
			if not is_instance_valid(pickup) or pickup.is_collected or claimed_pickups.has(pickup):
				continue
			var p_eval := _evaluate_item_collection_for_athlete(
				arena, primary_actor, pickup, team, opponents, team_id, own_goal, enemy_goal, attack_dir,
				board, speed_mult, reserved_targets, reserved_lanes, false, planned_trajectories
			)
			if bool(p_eval.get("valid", false)) and float(p_eval["score"]) > best_p_item_score:
				best_p_item_score = float(p_eval["score"])
				best_p_item_plan = p_eval
		if not best_p_item_plan.is_empty():
			primary_plan = best_p_item_plan
			best_primary_score = best_p_item_score
			team_collector_assigned = true
			var cp_v: Variant = best_p_item_plan.get("collected_pickup", null)
			if cp_v is MagicalPickup and not claimed_pickups.has(cp_v):
				claimed_pickups.append(cp_v as MagicalPickup)

	# Propagate AI primary actor's predicted rebound pocket to support runners if the shot may be deflected!
	if not user_striking and primary_actor != null and not has_rebound_zone:
		var p_reb_v: Variant = primary_plan.get("rebound_zone", Vector2.INF)
		if p_reb_v is Vector2 and Vector2(p_reb_v) != Vector2.INF:
			rebound_zone = Vector2(p_reb_v)
			has_rebound_zone = true

	# 2. Fluid Situation-Driven Squad Allocation (NOT hardcoded to 2 players!)
	# Dynamically decides how many players are needed for the primary ball/goal objective vs.
	# collapsing to defend, covering counter-attack lanes, screening defenders, or peeling off for items.
	var user_defender_count: int = int(user_ctx.get("user_defender_count", 1 if user_defending else 0))
	var alloc := _compute_squad_allocation(
		board, user_ctx, primary_actor, primary_plan, primary_has_clean_shot, urgent_defence, user_defender_count
	)
	var situation: String = str(alloc["situation"])
	var desired_defenders: int = int(alloc["desired_defenders"])
	var desired_ball_unit: int = int(alloc["desired_ball_unit"])
	var max_screeners: int = int(alloc["max_screeners"])
	var need_counter_cover: bool = bool(alloc["need_counter_cover"])
	var allow_item_peel: bool = bool(alloc["allow_item_peel"])
	var item_score_thresh: float = float(alloc["item_score_thresh"])
	var screen_score_thresh: float = float(alloc["screen_score_thresh"])

	var remaining: Array[StreetAthlete] = []
	for ath in candidates:
		if ath != primary_actor:
			remaining.append(ath)

	var defenders: Array[StreetAthlete] = []
	var support_runners: Array[StreetAthlete] = []

	var ai_pass_receiver: StreetAthlete = null
	if primary_actor != null and int(primary_plan.get("intent", Intent.NONE)) == Intent.PASS:
		var pass_mate: Variant = primary_plan.get("pass_mate", null)
		if pass_mate is StreetAthlete:
			ai_pass_receiver = pass_mate as StreetAthlete

	if not remaining.is_empty():
		var def_pool: Array[StreetAthlete] = []
		for r_ath in remaining:
			# During a heavy siege collapse, everyone is eligible to defend; otherwise protect active pass receivers
			if situation == "siege_collapse" or (r_ath != user_passing_to and r_ath != ai_pass_receiver):
				def_pool.append(r_ath)
		if def_pool.is_empty() and desired_defenders > 0:
			def_pool = remaining.duplicate()
		def_pool.sort_custom(func(a, b): return a.pos2d.distance_to(own_goal) < b.pos2d.distance_to(own_goal))

		var def_count := mini(desired_defenders, def_pool.size())
		if def_count >= 1:
			# Slot 0: Deepest Goal-Line Protector (closest to own goal)
			defenders.append(def_pool[0])
			def_pool.remove_at(0)

		if def_count >= 2 and not def_pool.is_empty():
			# Slot 1: Best remaining defender to close down primary threat / shot lane
			var p_threat: StreetAthlete = board["primary_threat"]
			var lane_anchor: Vector2 = ball.pos2d.lerp(own_goal, 0.38)
			if p_threat != null:
				lane_anchor = p_threat.pos2d.lerp(ball.pos2d, 0.55)
			var best_mid: StreetAthlete = def_pool[0]
			var best_mid_val := -99999.0
			for d_cand in def_pool:
				var persona := _get_athlete_persona(d_cand, cur_turn)
				var d_lane := d_cand.pos2d.distance_to(lane_anchor)
				var d_own := d_cand.pos2d.distance_to(own_goal)
				var mid_val := -d_lane - d_own * 0.22 + float(persona["press_bias"]) * 28.0
				if mid_val > best_mid_val:
					best_mid_val = mid_val
					best_mid = d_cand
			defenders.append(best_mid)
			def_pool.erase(best_mid)

		if def_count >= 3 and not def_pool.is_empty():
			# Slot 2 (3-4 player heavy-threat collapse): seal the opposite goal window / secondary attacker
			var sec_y: float = float(board.get("own_second_window_y", PITCH_CENTER.y))
			var sec_anchor := Vector2(own_goal.x + attack_dir * 136.0, sec_y)
			var best_third: StreetAthlete = def_pool[0]
			var best_third_d := 99999.0
			for d_cand in def_pool:
				var d_sec := d_cand.pos2d.distance_to(sec_anchor)
				if d_sec < best_third_d:
					best_third_d = d_sec
					best_third = d_cand
			defenders.append(best_third)
			def_pool.erase(best_third)

		for r_ath in remaining:
			if not defenders.has(r_ath):
				support_runners.append(r_ath)

	var deepest_defender: StreetAthlete = defenders[0] if not defenders.is_empty() else null

	# Determine focal ball position for off-ball teammates
	var focus_ball := ball.pos2d
	var team_shooting := false
	if user_striking:
		focus_ball = pred_ball
		team_shooting = user_shot_scored or ((pred_ball.x - ball.pos2d.x) * attack_dir > 60.0 and not user_clearing)
	elif primary_actor != null and primary_plan.has("ball_end_pos"):
		var p_intent: int = int(primary_plan.get("intent", Intent.NONE))
		if p_intent in [Intent.SHOOT, Intent.BANK_SHOT, Intent.PASS, Intent.CLEAR]:
			focus_ball = primary_plan["ball_end_pos"]
			team_shooting = p_intent in [Intent.SHOOT, Intent.BANK_SHOT]

	var planned_actions: Dictionary = {} # StreetAthlete -> {vel, intent, target}

	# 3. Commit Primary Actor & reserve its corridor (+ ball corridor if shooting, including bank shots!)
	if primary_actor != null:
		var p_vel: Vector2 = primary_plan.get("vel", Vector2.ZERO)
		var p_intent: int = int(primary_plan.get("intent", Intent.NONE))
		var p_target: Vector2 = primary_plan.get("target", ball.pos2d)
		planned_actions[primary_actor] = {"vel": p_vel, "intent": p_intent, "target": p_target}
		var p_end := _estimate_end_pos(primary_actor, p_vel)
		reserved_targets.append(p_end)
		if p_vel.length() > 35.0:
			reserved_lanes.append({"start": primary_actor.pos2d, "end": p_end, "ath": primary_actor})
			planned_trajectories.append({"ath": primary_actor, "start": primary_actor.pos2d, "vel": p_vel})
		if p_intent in [Intent.SHOOT, Intent.BANK_SHOT] and primary_plan.has("ball_end_pos"):
			var p_b_end: Vector2 = Vector2(primary_plan["ball_end_pos"])
			if p_intent == Intent.BANK_SHOT and p_target != Vector2.ZERO and p_target != p_b_end:
				reserved_lanes.append({"start": ball.pos2d, "end": p_target, "ath": null})
				reserved_lanes.append({"start": p_target, "end": p_b_end, "ath": null})
			else:
				reserved_lanes.append({"start": ball.pos2d, "end": p_b_end, "ath": null})

	var teammate_handling_ball := user_striking or (primary_actor != null and best_primary_score > 140.0 and int(primary_plan.get("intent", Intent.NONE)) in [Intent.SHOOT, Intent.BANK_SHOT, Intent.CLEAR, Intent.PASS])

	# 4. Plan Dynamic Defenders (0 to 3 players depending on live threat & pitch state!)
	for def_slot in range(defenders.size()):
		var def_ath: StreetAthlete = defenders[def_slot]
		var def_plan := _plan_defensive_action(
			arena, def_ath, team, opponents, team_id, own_goal, enemy_goal, attack_dir,
			focus_ball, board, speed_mult, foresight, reserved_targets, reserved_lanes,
			def_slot, teammate_handling_ball, not already_has_interceptor, planned_trajectories
		)
		var allow_contact := (def_slot == 0) and int(def_plan["intent"]) in [Intent.CLEAR, Intent.PASS]
		def_plan["vel"] = _ensure_safe_reposition(arena, def_ath, def_plan["vel"], team, opponents, team_id, allow_contact, reserved_lanes, planned_trajectories)
		if Vector2(def_plan["vel"]).length() < 35.0:
			def_plan["intent"] = Intent.NONE
		if int(def_plan["intent"]) == Intent.INTERCEPT:
			already_has_interceptor = true
		planned_actions[def_ath] = def_plan
		var d_end := _estimate_end_pos(def_ath, def_plan["vel"])
		reserved_targets.append(d_end)
		var d_tgt: Vector2 = def_plan.get("target", d_end)
		if d_tgt.is_finite() and d_tgt.distance_to(d_end) > 20.0:
			reserved_targets.append(d_tgt)
		if Vector2(def_plan["vel"]).length() > 35.0:
			reserved_lanes.append({"start": def_ath.pos2d, "end": d_end, "ath": def_ath})
			planned_trajectories.append({"ath": def_ath, "start": def_ath.pos2d, "vel": Vector2(def_plan["vel"])})

	# 5. Pre-compute live ball trajectories for One-Timer & Rebound Goal Finishes
	var user_ball_path: Array[Dictionary] = []
	var raw_u_path: Variant = user_ctx.get("predicted_ball_path", [])
	if raw_u_path is Array:
		for wp_v in raw_u_path:
			if wp_v is Dictionary:
				user_ball_path.append(wp_v as Dictionary)

	var ai_ball_path: Array[Dictionary] = []
	var ai_bvel_tmp: Vector2 = primary_plan.get("ball_init_vel", Vector2.ZERO) if primary_actor != null else Vector2.ZERO
	var ai_ht_tmp: float = float(primary_plan.get("hit_time", 99.0)) if primary_actor != null else 99.0
	var ai_already_scored: bool = bool(primary_plan.get("scored_clean", false)) if primary_actor != null else false
	if primary_actor != null and not ai_already_scored and ai_bvel_tmp.length_squared() > 900.0 and ai_ht_tmp < 1.0:
		var p_surge := (primary_actor.active_magic_item == MagicItems.ItemType.POWER_SURGE)
		ai_ball_path = _predict_ball_trajectory(arena, ball.pos2d, ai_bvel_tmp, ai_ht_tmp, 1.15, 0.020, p_surge)

	# Check if any support runner can bury a timed one-timer or rebound finish when the play calls for 2+ ball attackers
	var one_timer_runner: StreetAthlete = null
	var primary_intent_now: int = int(primary_plan.get("intent", Intent.NONE)) if primary_actor != null else Intent.NONE
	var should_check_one_timer := (
		desired_ball_unit >= 2
		or has_rebound_zone
		or user_passing_to != null
		or ai_pass_receiver != null
	)
	if should_check_one_timer and not support_runners.is_empty() and foresight >= 0.65:
		var best_ot_runner: StreetAthlete = null
		var best_ot_plan: Dictionary = {}
		var best_ot_score := -9999.0
		for runner in support_runners:
			var ot_plan: Dictionary = {}
			if user_striking and not user_shot_scored and pred_ball_vel.length_squared() > 900.0:
				ot_plan = _evaluate_one_timer_finish(
					arena, runner, team, opponents, team_id, enemy_goal,
					pred_ball, pred_ball_vel, user_strike_time, speed_mult, reserved_lanes,
					board["open_slots"], user_ball_path, planned_trajectories
				)
			elif not user_striking and not ai_already_scored and ai_bvel_tmp.length_squared() > 900.0 and ai_ht_tmp < 1.0:
				ot_plan = _evaluate_one_timer_finish(
					arena, runner, team, opponents, team_id, enemy_goal,
					focus_ball, ai_bvel_tmp, ai_ht_tmp, speed_mult, reserved_lanes,
					board["open_slots"], ai_ball_path, planned_trajectories
				)
			if not ot_plan.is_empty() and float(ot_plan.get("score", 0.0)) > best_ot_score:
				best_ot_score = float(ot_plan.get("score", 0.0))
				best_ot_runner = runner
				best_ot_plan = ot_plan
		if best_ot_runner != null and not best_ot_plan.is_empty():
			one_timer_runner = best_ot_runner
			planned_actions[one_timer_runner] = best_ot_plan
			var ot_end := _estimate_end_pos(one_timer_runner, best_ot_plan["vel"])
			reserved_targets.append(ot_end)
			reserved_lanes.append({"start": one_timer_runner.pos2d, "end": ot_end, "ath": one_timer_runner})
			planned_trajectories.append({"ath": one_timer_runner, "start": one_timer_runner.pos2d, "vel": Vector2(best_ot_plan["vel"])})
			support_runners.erase(one_timer_runner)

	# Determine how many players are already committed to the primary ball/goal objective
	var active_ball_unit_count := 1 if (user_striking or primary_actor != null) else 0
	if one_timer_runner != null:
		active_ball_unit_count += 1
	if (user_striking and user_passing_to != null and support_runners.has(user_passing_to)) or (primary_intent_now == Intent.PASS and ai_pass_receiver != null and support_runners.has(ai_pass_receiver)):
		active_ball_unit_count += 1
	var primary_objective_covered: bool = (
		(situation == "clean_breakaway")
		or (active_ball_unit_count >= desired_ball_unit and not urgent_defence and not threat_has_scoring_shot)
		or (primary_has_clean_shot and not urgent_defence)
		or (user_striking and user_shot_scored and not urgent_defence)
	)
	var play_origin: Vector2 = ball.pos2d
	var play_target: Vector2 = enemy_goal if (team_shooting or primary_has_clean_shot or user_shot_scored) else focus_ball
	var play_hit_time: float = user_strike_time if user_striking else float(primary_plan.get("hit_time", 0.35))
	var play_side_y: float = focus_ball.y if (user_striking or primary_actor != null) else ball.pos2d.y

	# 6. Fluid Off-Ball Team Play: Screening, Safe Magical Item Peel-Off & Counter-Attack Lane Cover
	# Order adapts to the live pitch situation:
	# - In packed-box or contested-midfield plays, high-value keeper/blocker screens run BEFORE item peel-offs.
	# - On clean breakaways or open attacks, safe item peel-offs & counter-lane cover take priority.
	var screened_opponents: Array[StreetAthlete] = []
	var screeners_assigned := 0
	var collected_pickup_target: MagicalPickup = null
	var prioritize_screen := (situation == "packed_box" or situation == "contested_midfield")
	var can_assign_screen := foresight >= 0.55 and max_screeners > 0 and (primary_objective_covered or team_shooting or teammate_handling_ball or not ball_in_own_half)

	# Pass A (when box is packed or midfield is contested): assign primary blocker screen first!
	if prioritize_screen and can_assign_screen and not support_runners.is_empty():
		var best_screener: StreetAthlete = null
		var best_screen_plan: Dictionary = {}
		var best_screen_score := screen_score_thresh
		for runner in support_runners:
			if (runner == user_passing_to and user_striking and not user_shot_scored) or runner == ai_pass_receiver:
				continue
			var sc_eval := _evaluate_coordinated_screen_for_athlete(
				arena, runner, team, opponents, team_id, own_goal, enemy_goal, attack_dir,
				play_origin, play_target, play_hit_time, primary_objective_covered,
				collected_pickup_target, screened_opponents,
				speed_mult, reserved_targets, reserved_lanes, planned_trajectories
			)
			if bool(sc_eval.get("valid", false)) and float(sc_eval["score"]) > best_screen_score:
				best_screen_score = float(sc_eval["score"])
				best_screener = runner
				best_screen_plan = sc_eval
		if best_screener != null and not best_screen_plan.is_empty():
			planned_actions[best_screener] = {
				"vel": best_screen_plan["vel"],
				"intent": Intent.SCREEN,
				"target": best_screen_plan["target"],
			}
			var s_end := _estimate_end_pos(best_screener, best_screen_plan["vel"])
			reserved_targets.append(s_end)
			reserved_lanes.append({"start": best_screener.pos2d, "end": s_end, "ath": best_screener})
			planned_trajectories.append({"ath": best_screener, "start": best_screener.pos2d, "vel": Vector2(best_screen_plan["vel"])})
			var s_opp: Variant = best_screen_plan.get("screened_opp", null)
			if s_opp is StreetAthlete:
				screened_opponents.append(s_opp as StreetAthlete)
			support_runners.erase(best_screener)
			screeners_assigned += 1

	# Pass B: Safe Single-Collector Magical Item Peel-Off (strictly at most ONE collector per team!)
	var designated_collector: StreetAthlete = null
	team_inv_full = (held_count_base + claimed_pickups.size()) >= MagicItems.MAX_INVENTORY_SIZE
	var allow_offball_pickup := allow_item_peel or (defenders.size() + user_defender_count >= 2 and not threat_has_scoring_shot)
	if not team_inv_full and not team_collector_assigned and not active_pickups.is_empty() and allow_offball_pickup:
		var collector_pool: Array[StreetAthlete] = []
		for runner in support_runners:
			if (runner == user_passing_to and user_striking and not user_shot_scored) or runner == ai_pass_receiver:
				continue
			collector_pool.append(runner)

		var held_count: int = held_count_base + claimed_pickups.size()
		var base_thresh := item_score_thresh
		if urgent_defence:
			base_thresh += 95.0
		var best_col_score := base_thresh if held_count == 0 else (base_thresh + (18.0 if primary_objective_covered else 32.0) + float(held_count) * 18.0)
		var best_col_plan: Dictionary = {}
		for col_ath in collector_pool:
			for pickup in active_pickups:
				if not is_instance_valid(pickup) or pickup.is_collected or claimed_pickups.has(pickup):
					continue
				if urgent_defence and col_ath.pos2d.distance_to(pickup.pos2d) > 235.0:
					continue
				var col_eval := _evaluate_item_collection_for_athlete(
					arena, col_ath, pickup, team, opponents, team_id, own_goal, enemy_goal, attack_dir,
					board, speed_mult, reserved_targets, reserved_lanes, teammate_handling_ball, planned_trajectories
				)
				if not bool(col_eval.get("valid", false)):
					continue
				var sc: float = float(col_eval["score"])
				if sc > best_col_score:
					best_col_score = sc
					designated_collector = col_ath
					best_col_plan = col_eval

		if designated_collector != null and not best_col_plan.is_empty():
			planned_actions[designated_collector] = {
				"vel": best_col_plan["vel"],
				"intent": int(best_col_plan["intent"]),
				"target": best_col_plan["target"],
			}
			var c_end := _estimate_end_pos(designated_collector, best_col_plan["vel"])
			reserved_targets.append(c_end)
			reserved_lanes.append({"start": designated_collector.pos2d, "end": c_end, "ath": designated_collector})
			planned_trajectories.append({"ath": designated_collector, "start": designated_collector.pos2d, "vel": Vector2(best_col_plan["vel"])})
			team_collector_assigned = true
			var col_p_v: Variant = best_col_plan.get("collected_pickup", null)
			if col_p_v is MagicalPickup:
				collected_pickup_target = col_p_v as MagicalPickup
				if not claimed_pickups.has(collected_pickup_target):
					claimed_pickups.append(collected_pickup_target)
			support_runners.erase(designated_collector)
		elif primary_objective_covered and not ball_in_own_half and threat_urgency < 0.35 and deepest_defender != null:
			# When the attacking play is covered and our own goal is safe, let deep cover sweep up an adjacent goal-side item!
			var best_deep_col_score := 135.0
			var best_deep_col_plan: Dictionary = {}
			for pickup in active_pickups:
				if not is_instance_valid(pickup) or pickup.is_collected or claimed_pickups.has(pickup):
					continue
				if deepest_defender.pos2d.distance_to(pickup.pos2d) > 225.0:
					continue
				if (pickup.pos2d.x - ball.pos2d.x) * attack_dir > 40.0:
					continue
				var d_col_eval := _evaluate_item_collection_for_athlete(
					arena, deepest_defender, pickup, team, opponents, team_id, own_goal, enemy_goal, attack_dir,
					board, speed_mult, reserved_targets, reserved_lanes, teammate_handling_ball, planned_trajectories
				)
				if bool(d_col_eval.get("valid", false)) and float(d_col_eval["score"]) > best_deep_col_score:
					best_deep_col_score = float(d_col_eval["score"])
					best_deep_col_plan = d_col_eval
			if not best_deep_col_plan.is_empty():
				# Replace deepest_defender's previous defensive lane/trajectory reservations so subsequent runners never collide with it!
				for li in range(reserved_lanes.size() - 1, -1, -1):
					if reserved_lanes[li].get("ath", null) == deepest_defender:
						reserved_lanes.remove_at(li)
				for ti in range(planned_trajectories.size() - 1, -1, -1):
					if planned_trajectories[ti].get("ath", null) == deepest_defender:
						planned_trajectories.remove_at(ti)
				planned_actions[deepest_defender] = {
					"vel": best_deep_col_plan["vel"],
					"intent": int(best_deep_col_plan["intent"]),
					"target": best_deep_col_plan["target"],
				}
				var dc_vel: Vector2 = Vector2(best_deep_col_plan["vel"])
				var dc_end := _estimate_end_pos(deepest_defender, dc_vel)
				reserved_targets.append(dc_end)
				if dc_vel.length() > 35.0:
					reserved_lanes.append({"start": deepest_defender.pos2d, "end": dc_end, "ath": deepest_defender})
					planned_trajectories.append({"ath": deepest_defender, "start": deepest_defender.pos2d, "vel": dc_vel})
				team_collector_assigned = true
				var dc_v: Variant = best_deep_col_plan.get("collected_pickup", null)
				if dc_v is MagicalPickup:
					collected_pickup_target = dc_v as MagicalPickup
					if not claimed_pickups.has(collected_pickup_target):
						claimed_pickups.append(collected_pickup_target)

	# Pass C: Remaining Coordinated Screen slots (blocking rival keepers, spoilers, or pickup contesters)
	if can_assign_screen and not support_runners.is_empty():
		while screeners_assigned < max_screeners and not support_runners.is_empty():
			var best_screener: StreetAthlete = null
			var best_screen_plan: Dictionary = {}
			var best_screen_score := screen_score_thresh if screeners_assigned == 0 else (screen_score_thresh + 48.0)

			for runner in support_runners:
				if (runner == user_passing_to and user_striking and not user_shot_scored) or runner == ai_pass_receiver:
					continue
				var sc_eval := _evaluate_coordinated_screen_for_athlete(
					arena, runner, team, opponents, team_id, own_goal, enemy_goal, attack_dir,
					play_origin, play_target, play_hit_time, primary_objective_covered,
					collected_pickup_target, screened_opponents,
					speed_mult, reserved_targets, reserved_lanes, planned_trajectories
				)
				if bool(sc_eval.get("valid", false)) and float(sc_eval["score"]) > best_screen_score:
					best_screen_score = float(sc_eval["score"])
					best_screener = runner
					best_screen_plan = sc_eval

			if best_screener != null and not best_screen_plan.is_empty():
				planned_actions[best_screener] = {
					"vel": best_screen_plan["vel"],
					"intent": Intent.SCREEN,
					"target": best_screen_plan["target"],
				}
				var s_end := _estimate_end_pos(best_screener, best_screen_plan["vel"])
				reserved_targets.append(s_end)
				reserved_lanes.append({"start": best_screener.pos2d, "end": s_end, "ath": best_screener})
				planned_trajectories.append({"ath": best_screener, "start": best_screener.pos2d, "vel": Vector2(best_screen_plan["vel"])})
				var s_opp: Variant = best_screen_plan.get("screened_opp", null)
				if s_opp is StreetAthlete:
					screened_opponents.append(s_opp as StreetAthlete)
				support_runners.erase(best_screener)
				screeners_assigned += 1
			else:
				break

	# Pass D: Fluid Counter-Attack Lane Cover when attacking forward against lurking rival counter-threats
	var counter_threats: Array[StreetAthlete] = board.get("opps_counter_threats", [])
	var need_extra_counter_pivot := (
		need_counter_cover
		and not counter_threats.is_empty()
		and (defenders.size() + user_defender_count) <= 1
		and not support_runners.is_empty()
		and (situation == "clean_breakaway" or primary_objective_covered or support_runners.size() >= 2)
	)
	if need_extra_counter_pivot:
		var best_cc_runner: StreetAthlete = null
		var best_cc_dist := 99999.0
		var key_counter_opp: StreetAthlete = counter_threats[0]
		var cc_ref_pt := key_counter_opp.pos2d.lerp(own_goal, 0.34)
		for runner in support_runners:
			if (runner == user_passing_to and user_striking and not user_shot_scored) or runner == ai_pass_receiver:
				continue
			var d_cc := runner.pos2d.distance_to(cc_ref_pt)
			if d_cc < best_cc_dist:
				best_cc_dist = d_cc
				best_cc_runner = runner
		if best_cc_runner != null:
			var cc_plan := _plan_counter_cover_action(
				arena, best_cc_runner, team, opponents, team_id, own_goal, attack_dir,
				focus_ball, counter_threats, speed_mult, reserved_targets, reserved_lanes, planned_trajectories
			)
			if bool(cc_plan.get("valid", false)):
				planned_actions[best_cc_runner] = {
					"vel": cc_plan["vel"],
					"intent": int(cc_plan["intent"]),
					"target": cc_plan["target"],
				}
				var cc_end := _estimate_end_pos(best_cc_runner, Vector2(cc_plan["vel"]))
				reserved_targets.append(cc_end)
				var cc_tgt: Vector2 = cc_plan.get("target", cc_end)
				if cc_tgt.is_finite() and cc_tgt.distance_to(cc_end) > 20.0:
					reserved_targets.append(cc_tgt)
				if Vector2(cc_plan["vel"]).length() > 35.0:
					reserved_lanes.append({"start": best_cc_runner.pos2d, "end": cc_end, "ath": best_cc_runner})
					planned_trajectories.append({"ath": best_cc_runner, "start": best_cc_runner.pos2d, "vel": Vector2(cc_plan["vel"])})
				support_runners.erase(best_cc_runner)

	# 7. Plan remaining Attacking Support / Pass-and-Go / Weak-Side Decoy / Rebound / Outlet Runners
	var open_slots_ref: Array = board.get("open_slots", [])
	for idx in range(support_runners.size()):
		var runner: StreetAthlete = support_runners[idx]
		var is_user_pass_recv := (user_passing_to == runner)
		var is_ai_pass_recv := (ai_pass_receiver == runner)
		var is_pass_recv := is_user_pass_recv or is_ai_pass_recv
		var sup_plan := _plan_support_run(
			arena, runner, team, opponents, own_goal, enemy_goal, attack_dir,
			focus_ball, team_shooting, is_pass_recv, has_rebound_zone, rebound_zone,
			reserved_targets, idx, speed_mult, primary_objective_covered, play_side_y, open_slots_ref, situation
		)
		sup_plan["vel"] = _ensure_safe_reposition(arena, runner, sup_plan["vel"], team, opponents, team_id, false, reserved_lanes, planned_trajectories)
		if Vector2(sup_plan["vel"]).length() < 35.0:
			sup_plan["intent"] = Intent.NONE
		planned_actions[runner] = sup_plan
		var r_end := _estimate_end_pos(runner, sup_plan["vel"])
		reserved_targets.append(r_end)
		var r_tgt: Vector2 = sup_plan.get("target", r_end)
		if r_tgt.is_finite() and r_tgt.distance_to(r_end) > 20.0:
			reserved_targets.append(r_tgt)
		if Vector2(sup_plan["vel"]).length() > 35.0:
			reserved_lanes.append({"start": runner.pos2d, "end": r_end, "ath": runner})
			planned_trajectories.append({"ath": runner, "start": runner.pos2d, "vel": Vector2(sup_plan["vel"])})

	# 8. Apply plans to athletes (with NaN/INF guards and safe rival aim jitter)
	for ath in candidates:
		var act: Dictionary = planned_actions.get(ath, {})
		var desired_vel: Vector2 = act.get("vel", Vector2.ZERO)
		var intent: int = int(act.get("intent", Intent.NONE))
		var target: Vector2 = act.get("target", Vector2.ZERO)
		if not target.is_finite():
			target = ball.pos2d

		if desired_vel.is_finite() and desired_vel.length() > 35.0:
			if team_id == 1 and target_spread > 2.5:
				var ang_jitter := deg_to_rad(lerpf(6.5, 0.4, clampf(accuracy, 0.0, 1.0)))
				var jittered := desired_vel.rotated(randf_range(-ang_jitter, ang_jitter))
				var j_sim := simulate_strike(arena, ath, jittered, team, opponents, team_id)
				if not bool(j_sim["scored_own_goal"]) and not bool(j_sim["own_goal_danger"]):
					desired_vel = jittered
			desired_vel = desired_vel.limit_length(ath.max_launch_speed * speed_mult)
			ath.set_ai_plan(desired_vel, intent, target)
		else:
			ath.clear_aim()


## Fluid situation-driven squad allocation: decides dynamically how many players are needed
## for the primary ball/goal objective vs. collapsing to defend, screening, counter-covering,
## or peeling off for magical items based on the live pitch state.
func _compute_squad_allocation(
	board: Dictionary,
	user_ctx: Dictionary,
	primary_actor: StreetAthlete,
	primary_plan: Dictionary,
	primary_has_clean_shot: bool,
	urgent_defence: bool,
	user_defender_count: int
) -> Dictionary:
	var ball_in_own_half: bool = bool(board["ball_in_own_half"])
	var ball_in_def_third: bool = bool(board.get("ball_in_def_third", false))
	var ball_in_att_third: bool = bool(board.get("ball_in_att_third", false))
	var ball_in_danger: bool = bool(board["ball_in_danger"])
	var direct_shot_blocked: bool = bool(board.get("direct_shot_blocked", false))
	var threat_urgency: float = float(board["threat_urgency"])
	var threat_has_scoring_shot: bool = bool(board.get("threat_has_scoring_shot", false))
	var own_shield_active: bool = bool(board.get("own_shield_active", false))
	var enemy_shield_active: bool = bool(board.get("enemy_shield_active", false))
	var rival_fastest_time: float = float(board.get("rival_fastest_time", 99.0))
	var opps_near_ball: int = int(board.get("opps_near_ball", 0))
	var opps_in_own_half: int = int(board.get("opps_in_own_half", 0))
	var opps_in_def_third: int = int(board.get("opps_in_def_third", 0))
	var opps_between_ball_and_enemy: int = int(board.get("opps_between_ball_and_enemy_goal", 0))
	var counter_threats: Array = board.get("opps_counter_threats", [])

	var user_striking: bool = bool(user_ctx.get("user_striking_ball", false))
	var user_shot_scored: bool = bool(user_ctx.get("user_shot_scored", false))
	var primary_hit_t: float = float(user_ctx.get("user_strike_time", 99.0)) if user_striking else (float(primary_plan.get("hit_time", 99.0)) if primary_actor != null else 99.0)
	var rival_outpaces_us: bool = rival_fastest_time + 0.05 < primary_hit_t
	var has_counter_threats: bool = not counter_threats.is_empty()

	# 1. HEAVY THREAT / SIEGE COLLAPSE: 3-4 players collapse to protect the goal, block shot lanes & mark threats!
	var heavy_siege := (not own_shield_active) and (
		(threat_has_scoring_shot and (ball_in_danger or opps_in_def_third >= 2 or rival_outpaces_us))
		or (ball_in_danger and opps_in_def_third >= 2 and threat_urgency > 0.70)
	)
	if heavy_siege:
		return {
			"situation": "siege_collapse",
			"desired_defenders": maxi(1, 3 - user_defender_count),
			"desired_ball_unit": 1,
			"max_screeners": 0,
			"need_counter_cover": false,
			"allow_item_peel": false,
			"item_score_thresh": 260.0,
			"screen_score_thresh": 240.0,
		}

	# 2. DEFENSIVE PRESSURE: 2 defenders + primary clearer/interceptor, leaving 1 outlet runner
	var def_press := (not own_shield_active) and (
		urgent_defence
		or ball_in_def_third
		or (ball_in_own_half and (threat_urgency > 0.52 or opps_in_own_half >= 2))
	)
	if def_press:
		return {
			"situation": "defensive_press",
			"desired_defenders": maxi(1, 2 - user_defender_count),
			"desired_ball_unit": 1,
			"max_screeners": 1 if (not threat_has_scoring_shot and not ball_in_danger) else 0,
			"need_counter_cover": false,
			"allow_item_peel": (not threat_has_scoring_shot) and (not ball_in_danger),
			"item_score_thresh": 185.0,
			"screen_score_thresh": 155.0,
		}

	# 3. CLEAN OPEN BREAKAWAY: Only 1 player needed on the ball/goal — other 3 fluidly cover counters, grab items, screen, or cut weak-side!
	var clean_breakaway := (not threat_has_scoring_shot) and (
		primary_has_clean_shot
		or (user_striking and user_shot_scored)
		or (not ball_in_own_half and opps_between_ball_and_enemy <= 1 and opps_near_ball == 0 and threat_urgency < 0.42 and not enemy_shield_active)
	)
	if clean_breakaway:
		var break_defs := 0 if (own_shield_active or user_defender_count >= 1 or (opps_in_own_half == 0 and threat_urgency < 0.28)) else 1
		return {
			"situation": "clean_breakaway",
			"desired_defenders": break_defs,
			"desired_ball_unit": 1,
			"max_screeners": 1,
			"need_counter_cover": (not own_shield_active) and has_counter_threats,
			"allow_item_peel": true,
			"item_score_thresh": 68.0,
			"screen_score_thresh": 120.0,
		}

	# 4. PACKED-BOX ATTACK: 2-3 players needed to unlock a crowded goalmouth (pass-and-go, keeper screen, rebound/decoy)!
	var packed_box := ball_in_att_third and (direct_shot_blocked or opps_between_ball_and_enemy >= 2 or enemy_shield_active)
	if packed_box:
		var box_defs := 0 if (own_shield_active and opps_in_own_half == 0) else maxi(0, 1 - user_defender_count)
		return {
			"situation": "packed_box",
			"desired_defenders": box_defs,
			"desired_ball_unit": 3,
			"max_screeners": 2,
			"need_counter_cover": (not own_shield_active) and has_counter_threats,
			"allow_item_peel": true,
			"item_score_thresh": 108.0,
			"screen_score_thresh": 105.0,
		}

	# 5. CONTESTED MIDFIELD BATTLE: 2-3 players work together for duels, pass-and-go triangles & enforcer screens
	var contested_mid := opps_near_ball >= 2 or (not ball_in_att_third and opps_near_ball >= 1)
	if contested_mid:
		var mid_defs := 0 if (own_shield_active and opps_in_own_half == 0) else maxi(0, (2 if (opps_in_own_half >= 2 and not own_shield_active) else 1) - user_defender_count)
		return {
			"situation": "contested_midfield",
			"desired_defenders": mid_defs,
			"desired_ball_unit": 3 if opps_near_ball >= 2 else 2,
			"max_screeners": 2 if opps_near_ball >= 2 else 1,
			"need_counter_cover": (not own_shield_active) and has_counter_threats,
			"allow_item_peel": opps_near_ball <= 2,
			"item_score_thresh": 122.0,
			"screen_score_thresh": 118.0,
		}

	# 6. OPEN ATTACK / BALANCED BUILD-UP: 2 players drive the attack while remaining teammates read counters, screens & items
	var open_defs := 0 if (own_shield_active and opps_in_own_half == 0) else maxi(0, 1 - user_defender_count)
	return {
		"situation": "open_attack",
		"desired_defenders": open_defs,
		"desired_ball_unit": 2,
		"max_screeners": 1,
		"need_counter_cover": (not own_shield_active) and has_counter_threats,
		"allow_item_peel": true,
		"item_score_thresh": 92.0,
		"screen_score_thresh": 132.0,
	}


# =============================================================================
# SMART MAGICAL ITEM ACTIVATION & COLLECTION EVALUATORS
# =============================================================================

## Chooses the highest-impact held magical item slot to activate this turn (-1 if none should be used yet).
func choose_best_magic_item_slot(
	arena: Node,
	team: Array[StreetAthlete],
	opponents: Array[StreetAthlete],
	team_id: int,
	held_items: Array[int],
	hold_turns: int
) -> int:
	if held_items.is_empty():
		return -1
	var best_slot := -1
	var best_score := 99.9
	for slot_idx in range(held_items.size()):
		var item_t: int = held_items[slot_idx]
		var sc := score_magic_item_activation(arena, team, opponents, team_id, item_t, hold_turns)
		if sc > best_score:
			best_score = sc
			best_slot = slot_idx
	return best_slot


## Backward-compatible boolean helper: returns true when `held_item` scores >= 100.0 impact this turn.
func should_activate_magic_item(
	arena: Node,
	team: Array[StreetAthlete],
	opponents: Array[StreetAthlete],
	team_id: int,
	held_item: int,
	hold_turns: int
) -> bool:
	return score_magic_item_activation(arena, team, opponents, team_id, held_item, hold_turns) >= 100.0


## Computes a tactical impact score for triggering `held_item` this turn (>= 100.0 means trigger now).
## Higher scores break ties cleanly when holding multiple magical items (e.g., GOAL_SHIELD vs POWER_SURGE).
func score_magic_item_activation(
	arena: Node,
	team: Array[StreetAthlete],
	opponents: Array[StreetAthlete],
	team_id: int,
	held_item: int,
	hold_turns: int
) -> float:
	if held_item == MagicItems.ItemType.NONE or arena == null or arena.ball == null:
		return 0.0
	var attack_dir := 1.0 if team_id == 0 else -1.0
	var enemy_goal := Vector2(PITCH_RECT.end.x if team_id == 0 else PITCH_RECT.position.x, PITCH_CENTER.y)
	var own_goal := Vector2(PITCH_RECT.position.x if team_id == 0 else PITCH_RECT.end.x, PITCH_CENTER.y)

	var cur_turn: int = int(arena.turn_number)
	var board: Dictionary
	if _cached_board_turn == cur_turn and _cached_board_by_team.has(team_id):
		board = _cached_board_by_team[team_id]
	else:
		board = _analyze_board_state(arena, team, opponents, team_id, own_goal, enemy_goal, attack_dir)
		_cached_board_turn = cur_turn
		_cached_board_by_team[team_id] = board

	var ball_pos: Vector2 = arena.ball.pos2d
	var ball_in_own_half: bool = bool(board["ball_in_own_half"])
	var ball_in_def_third: bool = bool(board.get("ball_in_def_third", false))
	var ball_in_danger: bool = bool(board["ball_in_danger"])
	var threat_urgency: float = float(board["threat_urgency"])
	var threat_scoring: bool = bool(board.get("threat_has_scoring_shot", false))
	var rival_fast_t: float = float(board.get("rival_fastest_time", 99.0))
	var enemy_shield_active: bool = bool(board.get("enemy_shield_active", false))

	var has_shooter := false
	var has_bank_shooter := false
	var has_clearer := false
	var has_interceptor := false
	var has_screener := false
	var any_striking := false
	var striker_ath: StreetAthlete = null
	var nearest_team_ball := 9999.0
	var nearest_opp_ball := 9999.0
	var team_best_t := 99.0
	for ath in team:
		var db := ath.pos2d.distance_to(ball_pos)
		nearest_team_ball = minf(nearest_team_ball, db)
		var est_t := _estimate_arrival_time(ath, maxf(0.0, db - (ath.body_radius + arena.ball.radius)), ath.max_launch_speed * 0.94)
		team_best_t = minf(team_best_t, est_t)
		if ath.ai_intent == Intent.SHOOT:
			has_shooter = true
			any_striking = true
			striker_ath = ath
		elif ath.ai_intent == Intent.BANK_SHOT:
			has_shooter = true
			has_bank_shooter = true
			any_striking = true
			striker_ath = ath
		elif ath.ai_intent == Intent.CLEAR:
			has_clearer = true
			any_striking = true
			if striker_ath == null:
				striker_ath = ath
		elif ath.ai_intent == Intent.PASS:
			any_striking = true
			if striker_ath == null:
				striker_ath = ath
		elif ath.ai_intent == Intent.INTERCEPT:
			has_interceptor = true
		elif ath.ai_intent == Intent.SCREEN:
			has_screener = true

	var opps_near_ball := 0
	var opps_clustered_striker := 0
	var opps_in_our_half := 0
	for opp in opponents:
		var dob := opp.pos2d.distance_to(ball_pos)
		nearest_opp_ball = minf(nearest_opp_ball, dob)
		if dob < 235.0:
			opps_near_ball += 1
		if striker_ath != null and opp.pos2d.distance_to(striker_ath.pos2d) < 235.0:
			opps_clustered_striker += 1
		if (opp.pos2d.x - PITCH_CENTER.x) * attack_dir < 60.0:
			opps_in_our_half += 1

	var my_score: int = GameState.player_score if team_id == 0 else GameState.rival_score
	var opp_score: int = GameState.rival_score if team_id == 0 else GameState.player_score
	var time_left: float = float(arena.match_time_left)
	var trailing := my_score < opp_score
	var leading := my_score > opp_score
	var close_race := absf(team_best_t - rival_fast_t) < 0.17 or (rival_fast_t < team_best_t + 0.11 and team_best_t < 0.68)
	var breakaway := (not ball_in_own_half) and has_shooter and (nearest_team_ball < nearest_opp_ball + 40.0)

	match held_item:
		MagicItems.ItemType.GOAL_SHIELD:
			# Pro defensive trump card: ONLY fire when our goal is genuinely threatened!
			if threat_scoring:
				return 255.0 + (30.0 if (leading and time_left < 28.0) else 0.0)
			if ball_in_danger and threat_urgency > 0.44:
				return 195.0 + threat_urgency * 30.0
			if ball_in_def_third and threat_urgency > 0.64:
				return 158.0
			if time_left < 20.0 and my_score >= opp_score and ball_in_own_half and threat_urgency > 0.42:
				return 172.0
			if hold_turns >= 6 and ball_in_own_half and threat_urgency > 0.50:
				return 112.0
			return 10.0

		MagicItems.ItemType.POWER_SURGE:
			# Never waste Power Surge blasting into an active enemy Goal Shield!
			if enemy_shield_active and not (has_clearer and ball_in_danger):
				return 15.0
			if has_shooter:
				var sc := 202.0 + (24.0 if has_bank_shooter else 0.0) + (20.0 if trailing else 0.0)
				if nearest_team_ball > 195.0:
					sc += 22.0 # Huge impact on long-range rockets
				if breakaway:
					sc += 16.0
				return sc
			if has_clearer and (ball_in_danger or threat_urgency > 0.62):
				return 152.0
			if any_striking and not ball_in_own_half and hold_turns >= 3:
				return 118.0
			if any_striking and hold_turns >= 5:
				return 106.0
			return 15.0

		MagicItems.ItemType.TITAN_SIZE:
			# Giant radius + 2.15x mass dominates goal blocks, intercepts, coordinated screens, and 50/50 collisions
			if threat_scoring:
				return 212.0
			if (ball_in_danger and threat_urgency > 0.52) or has_interceptor:
				return 174.0
			if has_screener and has_shooter and not enemy_shield_active:
				return 170.0
			if nearest_team_ball < 235.0 and nearest_opp_ball < 240.0:
				return 160.0 + (14.0 if opps_near_ball >= 2 else 0.0)
			if has_shooter and not enemy_shield_active and nearest_team_ball < 250.0 and opps_near_ball >= 1:
				return 146.0
			if (has_shooter or has_clearer) and nearest_team_ball < 260.0 and hold_turns >= 3:
				return 118.0
			if hold_turns >= 5 and any_striking:
				return 106.0
			return 18.0

		MagicItems.ItemType.BALL_MAGNET:
			# Pulls the ball into our striker's path, secures breakaways, or disrupts a rival's clean touch
			if enemy_shield_active and not ball_in_own_half:
				return 45.0
			if breakaway and nearest_team_ball < 390.0:
				return 186.0 + (16.0 if trailing else 0.0)
			if nearest_team_ball < 370.0 and not ball_in_own_half and any_striking:
				return 168.0 + (15.0 if trailing else 0.0)
			if nearest_team_ball < 350.0 and nearest_opp_ball < nearest_team_ball + 70.0:
				return 156.0
			if (threat_scoring or threat_urgency > 0.62) and nearest_team_ball < 360.0:
				return 148.0
			if hold_turns >= 4 and nearest_team_ball < 410.0 and any_striking:
				return 112.0
			return 18.0

		MagicItems.ItemType.TURBO_BOOST:
			# +48% speed & -28% drag flips 50/50 races and enables blistering breakaways & long-range strikes!
			if close_race and (any_striking or ball_in_danger or threat_scoring):
				return 198.0 + (22.0 if threat_scoring else 0.0)
			if has_shooter and not enemy_shield_active:
				return 180.0 + (22.0 if nearest_team_ball > 165.0 else 0.0) + (16.0 if trailing else 0.0)
			if has_clearer and (ball_in_danger or ball_in_def_third):
				return 166.0
			if any_striking and nearest_team_ball > 175.0:
				return 144.0
			if not ball_in_own_half and nearest_team_ball < 340.0 and hold_turns >= 3:
				return 118.0
			if hold_turns >= 4 and any_striking:
				return 108.0
			return 18.0

		MagicItems.ItemType.FROST_TRAP:
			# Slashes rival speed to 58% — devastating against lethal shots, clustered attacks & 50/50 contests
			if threat_scoring:
				return 236.0
			if ball_in_danger and threat_urgency > 0.44:
				return 188.0
			if opps_near_ball >= 2 and (ball_in_own_half or close_race):
				return 178.0 + float(opps_near_ball - 2) * 16.0
			if close_race and nearest_opp_ball < 290.0:
				return 168.0
			if (ball_in_def_third or opps_in_our_half >= 2) and threat_urgency > 0.58:
				return 158.0
			if time_left < 24.0 and leading and ball_in_own_half:
				return 162.0
			if hold_turns >= 5 and (ball_in_own_half or opps_near_ball >= 1):
				return 108.0
			return 18.0

		MagicItems.ItemType.SHOCKWAVE:
			# First contact blasts nearby rivals away — devastating against clustered opponents & with screeners!
			var cluster_cnt := maxi(opps_near_ball, opps_clustered_striker)
			if cluster_cnt >= 2 and (any_striking or threat_urgency > 0.44):
				return 196.0 + float(cluster_cnt - 2) * 24.0
			if has_screener and (has_shooter or any_striking):
				return 176.0
			if nearest_team_ball < 240.0 and nearest_opp_ball < 225.0:
				return 162.0
			if ball_in_danger and nearest_team_ball < 275.0 and nearest_opp_ball < 260.0:
				return 150.0
			if hold_turns >= 4 and any_striking and cluster_cnt >= 1:
				return 108.0
			return 18.0

	return 0.0


func _score_pickup_value(
	pickup: MagicalPickup,
	team_id: int,
	opponents: Array[StreetAthlete],
	board: Dictionary
) -> float:
	if bool(board.get("team_inventory_full", false)):
		return 0.0
	var item_type := pickup.item_type
	var held_items: Array = board.get("team_held_items", [])
	var held_count := held_items.size()
	var ball_in_own_half: bool = bool(board["ball_in_own_half"])
	var ball_in_danger: bool = bool(board["ball_in_danger"])
	var my_score: int = GameState.player_score if team_id == 0 else GameState.rival_score
	var opp_score: int = GameState.rival_score if team_id == 0 else GameState.player_score

	var type_val := 100.0
	match item_type:
		MagicItems.ItemType.POWER_SURGE:
			type_val = 128.0 if not ball_in_own_half else 108.0
			if my_score < opp_score:
				type_val += 18.0
		MagicItems.ItemType.GOAL_SHIELD:
			type_val = 132.0 if (ball_in_own_half or ball_in_danger or my_score > opp_score) else 104.0
		MagicItems.ItemType.TITAN_SIZE:
			type_val = 122.0 if (ball_in_own_half or float(board["threat_urgency"]) > 0.5) else 112.0
		MagicItems.ItemType.BALL_MAGNET:
			type_val = 118.0
		MagicItems.ItemType.TURBO_BOOST:
			type_val = 126.0 if not ball_in_own_half else 114.0
			if my_score < opp_score:
				type_val += 16.0
		MagicItems.ItemType.FROST_TRAP:
			type_val = 130.0 if (ball_in_own_half or ball_in_danger or float(board["threat_urgency"]) > 0.55 or my_score > opp_score) else 112.0
		MagicItems.ItemType.SHOCKWAVE:
			type_val = 124.0 if (ball_in_danger or float(board["threat_urgency"]) > 0.5) else 114.0

	# Check if an opponent is close to this pickup (denial value!)
	var nearest_opp_d := 9999.0
	for opp in opponents:
		nearest_opp_d = minf(nearest_opp_d, opp.pos2d.distance_to(pickup.pos2d))
	var denial_bonus := clampf((280.0 - nearest_opp_d) / 280.0, 0.0, 1.0) * 65.0

	if held_count == 0:
		return 175.0 + type_val + denial_bonus

	# Team has open inventory slots (1..3 of 4): still valuable to stockpile, slightly less if duplicate
	var dup_penalty := 24.0 if held_items.has(item_type) else 0.0
	var fill_scale := clampf(1.0 - float(held_count) * 0.14, 0.52, 1.0)
	return (135.0 + type_val - dup_penalty) * fill_scale + denial_bonus


func _evaluate_item_collection_for_athlete(
	arena: Node,
	ath: StreetAthlete,
	pickup: MagicalPickup,
	team: Array[StreetAthlete],
	opponents: Array[StreetAthlete],
	team_id: int,
	own_goal: Vector2,
	enemy_goal: Vector2,
	attack_dir: float,
	board: Dictionary,
	speed_mult: float,
	reserved_targets: Array[Vector2],
	reserved_lanes: Array[Dictionary],
	teammate_handling_ball: bool,
	planned_trajectories: Array[Dictionary] = []
) -> Dictionary:
	var to_pickup := pickup.pos2d - ath.pos2d
	var dist := to_pickup.length()
	if dist < 8.0 or dist > 540.0:
		return {"valid": false, "score": -9999.0}

	var base_dir := to_pickup / dist
	var pickup_val := _score_pickup_value(pickup, team_id, opponents, board)
	if pickup_val < 55.0:
		return {"valid": false, "score": -9999.0}

	# Nearest opponent arrival time to this pickup (to reward winning the race)
	var opp_min_t := 99.0
	for opp in opponents:
		var od := opp.pos2d.distance_to(pickup.pos2d)
		var ot := _estimate_arrival_time(opp, maxf(0.0, od - (opp.body_radius + pickup.pickup_radius)), opp.max_launch_speed * 0.90)
		opp_min_t = minf(opp_min_t, ot)

	# Physics-accurate speeds that either settle near the pickup or carry through into a good supporting lane
	var cand_vels: Array[Vector2] = []
	var stop_spd := _speed_for_distance(ath, dist, 55.0, speed_mult)
	var carry_spd := _speed_for_distance(ath, dist + 95.0, 120.0, speed_mult)
	cand_vels.append(base_dir * stop_spd)
	cand_vels.append(base_dir * carry_spd)
	if opp_min_t < 0.48:
		cand_vels.append(base_dir * (ath.max_launch_speed * speed_mult * 0.96))

	# Slight angular offsets allow grazing the pickup while rolling cleanly into space or onto the ball
	var max_offset_ang := atan2(minf(ath.body_radius + pickup.pickup_radius - 10.0, dist * 0.35), maxf(dist, 40.0))
	if max_offset_ang > 0.05:
		var off := minf(max_offset_ang * 0.65, 0.22)
		cand_vels.append(base_dir.rotated(off) * carry_spd)
		cand_vels.append(base_dir.rotated(-off) * carry_spd)

	var ball_pos: Vector2 = arena.ball.pos2d
	var best_score := -9999.0
	var best_vel := Vector2.ZERO
	var best_intent := Intent.COLLECT_ITEM
	var best_target := pickup.pos2d
	var best_ball_end := ball_pos
	var best_hit_time := 99.0

	for cv in cand_vels:
		var sim := simulate_strike(arena, ath, cv, team, opponents, team_id)
		if sim.get("collected_pickup", null) != pickup:
			continue
		# Hard safety gates: never own-goal, never hit a teammate, never cross ball shot lanes or collide in time
		if bool(sim["scored_own_goal"]) or bool(sim["own_goal_danger"]):
			continue
		if bool(sim["hit_teammate_first"]):
			continue
		var end_pos: Vector2 = sim["ath_end_pos"]
		if _ball_lanes_conflict(ath.pos2d, end_pos, reserved_lanes, ath.body_radius * 1.80):
			continue
		if _paths_collide_in_time(ath, cv, planned_trajectories, 1.0):
			continue

		var hit_ball := bool(sim["hit_ball"])
		if teammate_handling_ball and hit_ball:
			continue # Do not spoil a teammate's or human's active ball strike!

		var sc := pickup_val
		var p_time: float = float(sim["pickup_hit_time"])
		sc -= p_time * 175.0
		sc -= dist * 0.24

		# Bonus for beating the nearest opponent to the pickup
		if p_time < opp_min_t - 0.04:
			sc += 58.0
		elif p_time > opp_min_t + 0.14:
			sc -= 95.0 # Likely to lose the race

		if bool(sim["hit_opponent_first"]):
			sc -= 140.0

		# Bonus if this pickup run ALSO hits the ball productively (combo pickup + strike!)
		var cur_intent := Intent.COLLECT_ITEM
		var cur_target := pickup.pos2d
		var cur_ball_end := ball_pos
		var cur_hit_time := 99.0
		if hit_ball and not teammate_handling_ball:
			var b_end: Vector2 = sim["ball_end_pos"]
			var prog_x := (b_end.x - ball_pos.x) * attack_dir
			if bool(sim["scored_enemy_goal"]) and not bool(sim["ball_blocked_by_opp"]):
				sc += 980.0
				cur_intent = Intent.SHOOT
				cur_target = enemy_goal
			elif prog_x > 60.0:
				sc += 125.0 + minf(prog_x, 300.0) * 0.35
			elif prog_x < -20.0:
				continue # Don't knock ball backward while collecting an item
			cur_ball_end = b_end
			cur_hit_time = float(sim["ball_hit_time"])

		# Positional quality of where the athlete ends up after grabbing the item
		var nearest_res := 999.0
		for rt in reserved_targets:
			nearest_res = minf(nearest_res, end_pos.distance_to(rt))
		if nearest_res < 105.0:
			sc -= (105.0 - nearest_res) * 1.35
		else:
			sc += minf(nearest_res, 220.0) * 0.18

		# Slight bonus for ending in a useful attacking or goal-side position
		var end_to_own := end_pos.distance_to(own_goal)
		var ball_to_own := ball_pos.distance_to(own_goal)
		if end_to_own < ball_to_own + 120.0:
			sc += 28.0

		if sc > best_score:
			best_score = sc
			best_vel = cv
			best_intent = cur_intent
			best_target = cur_target
			best_ball_end = cur_ball_end
			best_hit_time = cur_hit_time

	if best_vel.length() > 35.0:
		return {
			"valid": true,
			"vel": best_vel,
			"score": best_score,
			"intent": best_intent,
			"target": best_target,
			"ball_end_pos": best_ball_end,
			"hit_time": best_hit_time,
			"collected_pickup": pickup,
		}
	return {"valid": false, "score": -9999.0}


# =============================================================================
# DEEP BOARD-STATE ANALYSIS (GOAL OPENINGS, THREATS & MAGICAL PICKUPS)
# =============================================================================

func _analyze_board_state(
	arena: Node,
	team: Array[StreetAthlete],
	opponents: Array[StreetAthlete],
	team_id: int,
	own_goal: Vector2,
	enemy_goal: Vector2,
	attack_dir: float
) -> Dictionary:
	var ball_pos: Vector2 = arena.ball.pos2d
	var ball_dist_to_own := ball_pos.distance_to(own_goal)
	var ball_dist_to_enemy := ball_pos.distance_to(enemy_goal)
	var ball_in_own_half := (ball_pos.x - PITCH_CENTER.x) * attack_dir < 50.0
	var ball_in_def_third := (ball_pos.x - own_goal.x) * attack_dir < PITCH_RECT.size.x * 0.34
	var ball_in_att_third := (enemy_goal.x - ball_pos.x) * attack_dir < PITCH_RECT.size.x * 0.36
	var ball_in_danger := ball_dist_to_own < 315.0

	var opps_near_ball := 0
	var opps_in_own_half := 0
	var opps_in_def_third := 0
	var opps_between_ball_and_enemy_goal := 0
	var opps_counter_threats: Array[StreetAthlete] = []
	for opp in opponents:
		if opp.pos2d.distance_to(ball_pos) < 260.0:
			opps_near_ball += 1
		var opp_own_prog := (opp.pos2d.x - own_goal.x) * attack_dir
		if (opp.pos2d.x - PITCH_CENTER.x) * attack_dir < 70.0:
			opps_in_own_half += 1
			opps_counter_threats.append(opp)
		if opp_own_prog < PITCH_RECT.size.x * 0.38:
			opps_in_def_third += 1
		if (opp.pos2d.x - ball_pos.x) * attack_dir > -24.0 or opp.pos2d.distance_to(enemy_goal) < 245.0:
			opps_between_ball_and_enemy_goal += 1
	opps_counter_threats.sort_custom(func(a, b): return a.pos2d.distance_to(own_goal) < b.pos2d.distance_to(own_goal))

	var active_pickups: Array[MagicalPickup] = []
	for p_v in arena._active_pickups:
		if p_v != null and is_instance_valid(p_v) and not (p_v as MagicalPickup).is_collected:
			active_pickups.append(p_v as MagicalPickup)

	var team_held_items: Array[int] = arena.player_held_items if team_id == 0 else arena.rival_held_items
	var team_active_item: int = int(arena.player_active_item) if team_id == 0 else int(arena.rival_active_item)
	var opp_held_items: Array[int] = arena.rival_held_items if team_id == 0 else arena.player_held_items
	var opp_active_item: int = int(arena.rival_active_item) if team_id == 0 else int(arena.player_active_item)
	var own_shield_active := (team_active_item == MagicItems.ItemType.GOAL_SHIELD)
	var enemy_shield_active := (opp_active_item == MagicItems.ItemType.GOAL_SHIELD)

	# 1. Rank vertical goalmouth windows on the enemy goal by openness (away from nearest goal-side opponents)
	var closest_goal_blocker: StreetAthlete = null
	var closest_goal_d := 230.0
	for opp in opponents:
		var d_eg := opp.pos2d.distance_to(enemy_goal)
		if d_eg < closest_goal_d:
			closest_goal_d = d_eg
			closest_goal_blocker = opp

	var open_slots: Array[Dictionary] = []
	var slot_count := 7
	for i in range(slot_count):
		var t := float(i) / float(slot_count - 1)
		var gy := lerpf(GOAL_Y_MIN + 20.0, GOAL_Y_MAX - 20.0, t)
		var slot_pt := Vector2(enemy_goal.x + attack_dir * 24.0, gy)
		var min_clear := _min_blocker_clearance(ball_pos, slot_pt, opponents)
		var blocker_sep := absf(gy - closest_goal_blocker.pos2d.y) if closest_goal_blocker != null else 80.0
		var openness := minf(min_clear, 160.0) * 1.45 + minf(blocker_sep, 140.0) * 0.90
		var corner_bonus := absf(gy - PITCH_CENTER.y) * 0.20
		open_slots.append({"y": gy, "pt": slot_pt, "openness": openness + corner_bonus, "clearance": min_clear})
	open_slots.sort_custom(func(a, b): return float(a["openness"]) > float(b["openness"]))

	var direct_shot_blocked: bool = enemy_shield_active or open_slots.is_empty() or float(open_slots[0]["clearance"]) < 34.0

	# 2. Rank all opponents by threat & arrival time, then simulate top 2 threats' actual shots (including banks!)
	var opp_ranks: Array[Dictionary] = []
	var rival_fastest_time := 99.0

	for opp in opponents:
		var d_ball := opp.pos2d.distance_to(ball_pos)
		var est_t := _estimate_arrival_time(opp, maxf(0.0, d_ball - (opp.body_radius + arena.ball.radius)), opp.max_launch_speed * 0.92)
		rival_fastest_time = minf(rival_fastest_time, est_t)

		var to_own := (own_goal - ball_pos).normalized()
		var opp_to_ball := (ball_pos - opp.pos2d).normalized()
		var align := opp_to_ball.dot(to_own)
		var threat := 0.0
		if d_ball < 420.0:
			threat += clampf((420.0 - d_ball) / 420.0, 0.0, 1.0) * 0.55
		if align > 0.20:
			threat += clampf((align - 0.20) / 0.80, 0.0, 1.0) * 0.35
		if ball_in_own_half:
			threat += 0.22
		if ball_in_danger or ball_in_def_third:
			threat += 0.28
		opp_ranks.append({"opp": opp, "threat": threat, "est_t": est_t})

	opp_ranks.sort_custom(func(a, b): return float(a["threat"]) > float(b["threat"]))

	var primary_threat: StreetAthlete = opp_ranks[0]["opp"] if not opp_ranks.is_empty() else null
	var secondary_threat: StreetAthlete = opp_ranks[1]["opp"] if opp_ranks.size() >= 2 else null
	var highest_threat: float = float(opp_ranks[0]["threat"]) if not opp_ranks.is_empty() else 0.0

	# Rank vertical windows of OUR OWN goal by openness (where a rival would shoot)
	var own_windows: Array[Dictionary] = []
	for gy: float in [GOAL_Y_MIN + 28.0, PITCH_CENTER.y, GOAL_Y_MAX - 28.0]:
		var gap := _min_blocker_clearance(ball_pos, Vector2(own_goal.x, gy), team)
		own_windows.append({"y": gy, "gap": gap})
	own_windows.sort_custom(func(a, b): return float(a["gap"]) > float(b["gap"]))

	var threat_shot_target := Vector2(own_goal.x, float(own_windows[0]["y"]))
	var own_second_window_y: float = float(own_windows[1]["y"]) if own_windows.size() >= 2 else PITCH_CENTER.y
	var threat_has_scoring_shot := false
	var threat_hit_time := rival_fastest_time
	var threat_ball_vel := Vector2.ZERO
	var threat_strike_pt := ball_pos
	var threat_ball_path: Array[Dictionary] = []
	var threat_ball_bounced := false
	var best_non_goal_dist := 260.0

	# Simulate the top 3 rival threats' direct shots, wall-bank shots, and corner-bumper banks toward our open goal windows
	var opp_team_id := 1 - team_id
	var ball_ref: StreetBall = arena.ball
	var top_wall_y: float = PITCH_RECT.position.y + ball_ref.radius
	var bot_wall_y: float = PITCH_RECT.end.y - ball_ref.radius
	var own_corner_indices: Array[int] = [0, 2]
	if team_id != 0:
		own_corner_indices = [1, 3]
	var own_bumper_offset := CORNER_BUMPER_DEPTH + ball_ref.radius

	for r_idx in range(mini(3, opp_ranks.size())):
		var cand_opp: StreetAthlete = opp_ranks[r_idx]["opp"]
		if r_idx >= 2 and float(opp_ranks[r_idx]["threat"]) < 0.42:
			continue
		var opp_targets: Array[Vector2] = [
			Vector2(own_goal.x, float(own_windows[0]["y"])),
			Vector2(own_goal.x, float(own_windows[1]["y"])),
			Vector2(own_goal.x, float(own_windows[2]["y"])),
		]
		# Also check top/bottom wall-bank (centre & corners) and corner-bumper bank shots when within range
		if ball_dist_to_own < 690.0:
			for bank_y: float in [PITCH_CENTER.y, GOAL_Y_MIN + 28.0, GOAL_Y_MAX - 28.0]:
				var top_my := top_wall_y - (bank_y - top_wall_y) / WALL_RESTITUTION_BALL
				var bot_my := bot_wall_y + (bot_wall_y - bank_y) / WALL_RESTITUTION_BALL
				opp_targets.append(Vector2(own_goal.x, top_my))
				opp_targets.append(Vector2(own_goal.x, bot_my))
			if ball_dist_to_own < 520.0:
				for ci in own_corner_indices:
					opp_targets.append(_CORNER_VERTS[ci] + _CORNER_NORMALS[ci] * own_bumper_offset)

		for w_target in opp_targets:
			var opp_vel := _solve_direct_strike_vel(arena, cand_opp, w_target, 0.96, 680.0)
			if opp_vel.length() < 40.0:
				continue
			var opp_sim := simulate_strike(arena, cand_opp, opp_vel, opponents, team, opp_team_id)
			if not bool(opp_sim["hit_ball"]):
				continue
			var opp_b_vel: Vector2 = opp_sim["ball_init_vel"]
			var opp_h_t: float = float(opp_sim["ball_hit_time"])
			if bool(opp_sim["scored_enemy_goal"]) and not bool(opp_sim["ball_blocked_by_opp"]):
				threat_has_scoring_shot = true
				primary_threat = cand_opp
				threat_shot_target = Vector2(own_goal.x, clampf(w_target.y, GOAL_Y_MIN + 20.0, GOAL_Y_MAX - 20.0))
				threat_hit_time = opp_h_t
				threat_ball_vel = opp_b_vel
				threat_strike_pt = opp_sim["contact_pos"]
				threat_ball_bounced = bool(opp_sim["ball_bounced_wall"])
				highest_threat = maxf(highest_threat + 0.38, 1.15)
				rival_fastest_time = minf(rival_fastest_time, threat_hit_time)
				break
			elif not threat_has_scoring_shot and not bool(opp_sim["ball_blocked_by_opp"]):
				# Record dangerous non-scoring rival shots into our defensive third for predictive intercepts!
				var min_d_our_goal: float = float(opp_sim["min_dist_to_enemy_goal"])
				if min_d_our_goal < best_non_goal_dist and opp_b_vel.length() > 360.0:
					best_non_goal_dist = min_d_our_goal
					primary_threat = cand_opp
					threat_hit_time = opp_h_t
					threat_ball_vel = opp_b_vel
					threat_strike_pt = opp_sim["contact_pos"]
					threat_ball_bounced = bool(opp_sim["ball_bounced_wall"])
		if threat_has_scoring_shot:
			break

	if threat_ball_vel.length_squared() > 900.0:
		var opp_surge := (primary_threat != null and primary_threat.active_magic_item == MagicItems.ItemType.POWER_SURGE)
		threat_ball_path = _predict_ball_trajectory(arena, ball_pos, threat_ball_vel, threat_hit_time, 1.10, 0.018, opp_surge)

	return {
		"ball_dist_to_own": ball_dist_to_own,
		"ball_dist_to_enemy": ball_dist_to_enemy,
		"ball_in_own_half": ball_in_own_half,
		"ball_in_def_third": ball_in_def_third,
		"ball_in_att_third": ball_in_att_third,
		"ball_in_danger": ball_in_danger,
		"opps_near_ball": opps_near_ball,
		"opps_in_own_half": opps_in_own_half,
		"opps_in_def_third": opps_in_def_third,
		"opps_between_ball_and_enemy_goal": opps_between_ball_and_enemy_goal,
		"opps_counter_threats": opps_counter_threats,
		"direct_shot_blocked": direct_shot_blocked,
		"open_slots": open_slots,
		"primary_threat": primary_threat,
		"secondary_threat": secondary_threat,
		"threat_urgency": clampf(highest_threat, 0.0, 1.35),
		"threat_has_scoring_shot": threat_has_scoring_shot,
		"threat_hit_time": threat_hit_time,
		"threat_ball_vel": threat_ball_vel,
		"threat_ball_path": threat_ball_path,
		"threat_ball_bounced": threat_ball_bounced,
		"threat_strike_pt": threat_strike_pt,
		"rival_fastest_time": rival_fastest_time,
		"threat_shot_target": threat_shot_target,
		"own_second_window_y": own_second_window_y,
		"active_pickups": active_pickups,
		"team_holds_item": not team_held_items.is_empty(),
		"team_held_items": team_held_items,
		"team_item_count": team_held_items.size(),
		"team_inventory_full": team_held_items.size() >= MagicItems.MAX_INVENTORY_SIZE,
		"team_active_item": team_active_item,
		"opp_active_item": opp_active_item,
		"opp_holds_item": not opp_held_items.is_empty(),
		"own_shield_active": own_shield_active,
		"enemy_shield_active": enemy_shield_active,
	}


func _min_blocker_clearance(from_pt: Vector2, to_pt: Vector2, blockers: Array[StreetAthlete]) -> float:
	var seg := to_pt - from_pt
	var seg_len := seg.length()
	if seg_len < 1.0:
		return 999.0
	var dir := seg / seg_len
	var min_c := 999.0
	for blk in blockers:
		var rel := blk.pos2d - from_pt
		var proj := rel.dot(dir)
		if proj > 10.0 and proj < seg_len - 8.0:
			var perp := absf(rel.cross(dir)) - blk.body_radius
			min_c = minf(min_c, maxf(0.0, perp))
	return min_c


# =============================================================================
# PER-ATHLETE BALL STRIKE, BANK SHOT, PASS & CLEAR EVALUATOR
# =============================================================================

func _evaluate_ball_actions_for_athlete(
	arena: Node,
	ath: StreetAthlete,
	team: Array[StreetAthlete],
	opponents: Array[StreetAthlete],
	team_id: int,
	own_goal: Vector2,
	enemy_goal: Vector2,
	attack_dir: float,
	board: Dictionary,
	aggression: float,
	speed_mult: float,
	foresight: float,
	target_spread: float,
	user_runner: StreetAthlete,
	user_runner_dest: Vector2,
	reserved_lanes: Array[Dictionary] = [],
	planned_trajectories: Array[Dictionary] = []
) -> Dictionary:
	var ball_pos: Vector2 = arena.ball.pos2d
	var ball_dist_to_own: float = float(board["ball_dist_to_own"])
	var ball_in_danger: bool = bool(board["ball_in_danger"])
	var ball_in_def_third: bool = bool(board.get("ball_in_def_third", ball_in_danger))
	var direct_shot_blocked: bool = bool(board.get("direct_shot_blocked", false))
	var enemy_shield_active: bool = bool(board.get("enemy_shield_active", false))
	var opp_active_item: int = int(board.get("opp_active_item", MagicItems.ItemType.NONE))
	var opp_titan_active := (opp_active_item == MagicItems.ItemType.TITAN_SIZE)
	var self_power_boosted := (
		ath.active_magic_item == MagicItems.ItemType.POWER_SURGE
		or ath.active_magic_item == MagicItems.ItemType.TURBO_BOOST
	)
	var ball_dist_to_enemy: float = float(board["ball_dist_to_enemy"])
	var open_slots: Array = board["open_slots"]
	var team_holds_item: bool = bool(board["team_holds_item"])
	var cur_turn: int = int(arena.turn_number)
	var persona := _get_athlete_persona(ath, cur_turn)
	var corner_pref: float = float(persona["corner_pref"])
	var bank_bias: float = float(persona["bank_bias"])

	var candidate_shots: Array[Dictionary] = []

	# A. Direct Goal Shots — aim at top-ranked open goal windows (away from GK!) with smart power selection
	var num_slots := 6 if foresight >= 0.65 else 3
	if not enemy_shield_active:
		for s_idx in range(mini(num_slots, open_slots.size())):
			var slot: Dictionary = open_slots[s_idx]
			var t_pt: Vector2 = slot["pt"]
			if target_spread > 0.5:
				t_pt.y = clampf(t_pt.y + randf_range(-target_spread, target_spread), GOAL_Y_MIN + 18.0, GOAL_Y_MAX - 18.0)
			# Full-power driven strike
			var v_dir := _solve_direct_strike_vel(arena, ath, t_pt, clampf(0.98 * aggression, 0.82, 1.0) * speed_mult, 740.0 * speed_mult)
			if v_dir.length() > 40.0:
				candidate_shots.append({"vel": v_dir, "intent": Intent.SHOOT, "target": t_pt, "is_user_pass": false})
			# Controlled finesse placement on the top 2 open corners (threads tight angles without post-outs!)
			if s_idx < 2 and ball_dist_to_enemy < 560.0 and foresight >= 0.65:
				var v_fin := _solve_direct_strike_vel(arena, ath, t_pt, clampf(0.78 * aggression, 0.66, 0.88) * speed_mult, 540.0 * speed_mult)
				if v_fin.length() > 40.0:
					candidate_shots.append({"vel": v_fin, "intent": Intent.SHOOT, "target": t_pt, "is_user_pass": false})

		# A2. Angled Deflection / Glancing-Cut Shots when athlete is oblique to the ball-goal line
		if foresight >= 0.60 and ball_dist_to_enemy < 700.0 and not open_slots.is_empty():
			var top_slot: Dictionary = open_slots[0]
			var cut_vels := _solve_angled_deflection_vels(arena, ath, Vector2(top_slot["pt"]), speed_mult)
			for cv in cut_vels:
				candidate_shots.append({"vel": cv, "intent": Intent.SHOOT, "target": Vector2(top_slot["pt"]), "is_user_pass": false})

	# B. Restitution-Exact Wall-Bank & Multi-Point Corner-Bumper Bank Shots
	var ball_ref: StreetBall = arena.ball
	var bank_range := 1020.0 if self_power_boosted else (900.0 if (direct_shot_blocked or opp_titan_active) else 830.0)
	if not enemy_shield_active and foresight >= 0.50 and ball_dist_to_enemy < bank_range:
		var top_wall_y: float = PITCH_RECT.position.y + ball_ref.radius
		var bot_wall_y: float = PITCH_RECT.end.y - ball_ref.radius
		var bank_goal_ys: Array[float] = [PITCH_CENTER.y]
		if (direct_shot_blocked or opp_titan_active) and foresight >= 0.68:
			bank_goal_ys = [GOAL_Y_MIN + 24.0, GOAL_Y_MIN + 56.0, PITCH_CENTER.y, GOAL_Y_MAX - 56.0, GOAL_Y_MAX - 24.0]
		elif foresight >= 0.78:
			bank_goal_ys = [GOAL_Y_MIN + 28.0, PITCH_CENTER.y, GOAL_Y_MAX - 28.0]
		for bgy in bank_goal_ys:
			# Exact mirror accounting for WALL_RESTITUTION_BALL < 1.0
			var top_mirror_y := top_wall_y - (bgy - top_wall_y) / WALL_RESTITUTION_BALL
			var bot_mirror_y := bot_wall_y + (bot_wall_y - bgy) / WALL_RESTITUTION_BALL
			for mirror_y: float in [top_mirror_y, bot_mirror_y]:
				var bank_target := Vector2(enemy_goal.x, mirror_y)
				var v_bank := _solve_direct_strike_vel(arena, ath, bank_target, clampf(1.00 * aggression, 0.86, 1.0) * speed_mult, 800.0 * speed_mult)
				if v_bank.length() > 40.0:
					candidate_shots.append({"vel": v_bank, "intent": Intent.BANK_SHOT, "target": Vector2(enemy_goal.x, bgy), "is_user_pass": false})

		# Offensive 45-degree corner-bumper bank shots (3 tangent points along each spring pad!)
		if foresight >= 0.65 and ball_dist_to_enemy < 700.0:
			var corner_indices: Array[int] = [1, 3]
			if team_id != 0:
				corner_indices = [0, 2]
			var bumper_offset := CORNER_BUMPER_DEPTH + ball_ref.radius
			for ci in corner_indices:
				var cn: Vector2 = _CORNER_NORMALS[ci]
				var c_tan := Vector2(-cn.y, cn.x)
				var c_face: Vector2 = _CORNER_VERTS[ci] + cn * bumper_offset
				for t_off: float in [0.0, 26.0, -26.0]:
					var aim_pt := c_face + c_tan * t_off
					var v_cb := _solve_direct_strike_vel(arena, ath, aim_pt, clampf(0.98 * aggression, 0.84, 1.0) * speed_mult, 760.0 * speed_mult)
					if v_cb.length() > 40.0:
						candidate_shots.append({"vel": v_cb, "intent": Intent.BANK_SHOT, "target": aim_pt, "is_user_pass": false})

	# C. Smart Setup Pass to Human Runner (high priority when human is making an off-ball run!)
	if user_runner != null and (user_runner_dest.x - ball_pos.x) * attack_dir > 25.0:
		var lead_user := _clamp_to_pitch_margin(user_runner_dest + Vector2(attack_dir * 28.0, 0.0), 70.0)
		var v_u := _solve_direct_strike_vel(arena, ath, lead_user, 0.78 * speed_mult, 480.0 * speed_mult)
		if v_u.length() > 40.0:
			candidate_shots.append({"vel": v_u, "intent": Intent.PASS, "target": lead_user, "is_user_pass": true, "mate": user_runner})

	# D. Smart Forward / Diagonal / One-Timer & Wall-Bank Passes to Open Teammates
	if foresight >= 0.45:
		var top_wall_y_p: float = PITCH_RECT.position.y + ball_ref.radius
		var bot_wall_y_p: float = PITCH_RECT.end.y - ball_ref.radius
		for mate in team:
			if mate == ath:
				continue
			var mate_closer_to_goal := mate.pos2d.distance_to(enemy_goal) < ath.pos2d.distance_to(enemy_goal) - 28.0
			var mate_ahead := (mate.pos2d.x - ball_pos.x) * attack_dir > 20.0
			if not mate_ahead and not mate_closer_to_goal and not direct_shot_blocked:
				continue

			# Shift pass target slightly toward the side with cleaner goal-lane clearance (one-timer pocket!)
			var pocket_y_bias := 0.0
			var up_pt := _clamp_to_pitch_margin(mate.pos2d + Vector2(attack_dir * 52.0, -34.0), 70.0)
			var dn_pt := _clamp_to_pitch_margin(mate.pos2d + Vector2(attack_dir * 52.0, 34.0), 70.0)
			if _min_blocker_clearance(up_pt, enemy_goal, opponents) > _min_blocker_clearance(dn_pt, enemy_goal, opponents) + 14.0:
				pocket_y_bias = -26.0
			elif _min_blocker_clearance(dn_pt, enemy_goal, opponents) > _min_blocker_clearance(up_pt, enemy_goal, opponents) + 14.0:
				pocket_y_bias = 26.0

			var lead_pt := _clamp_to_pitch_margin(mate.pos2d + Vector2(attack_dir * 60.0, pocket_y_bias), 70.0)
			var v_p := _solve_direct_strike_vel(arena, ath, lead_pt, 0.76 * speed_mult, 470.0 * speed_mult)
			if v_p.length() > 40.0:
				candidate_shots.append({"vel": v_p, "intent": Intent.PASS, "target": lead_pt, "is_user_pass": false, "mate": mate})

			# When direct shot is blocked, also test a softer one-timer lay-off right into the teammate's stride
			if direct_shot_blocked and foresight >= 0.65:
				var layoff_pt := _clamp_to_pitch_margin(mate.pos2d + Vector2(attack_dir * 26.0, pocket_y_bias * 0.7), 68.0)
				var v_lo := _solve_direct_strike_vel(arena, ath, layoff_pt, 0.64 * speed_mult, 410.0 * speed_mult)
				if v_lo.length() > 40.0:
					candidate_shots.append({"vel": v_lo, "intent": Intent.PASS, "target": layoff_pt, "is_user_pass": false, "mate": mate})

			# If direct pass lane is obstructed by a defender, try a wall-bank pass off the nearer touchline!
			if foresight >= 0.68 and _is_lane_blocked(ball_pos, lead_pt, opponents, 24.0):
				var use_top := (ball_pos.y + lead_pt.y) * 0.5 < PITCH_CENTER.y
				var wall_y_p := top_wall_y_p if use_top else bot_wall_y_p
				var mirror_py := (wall_y_p - (lead_pt.y - wall_y_p) / WALL_RESTITUTION_BALL) if use_top else (wall_y_p + (wall_y_p - lead_pt.y) / WALL_RESTITUTION_BALL)
				var bank_pass_pt := Vector2(lead_pt.x, mirror_py)
				var v_bp := _solve_direct_strike_vel(arena, ath, bank_pass_pt, 0.86 * speed_mult, 540.0 * speed_mult)
				if v_bp.length() > 40.0:
					candidate_shots.append({"vel": v_bp, "intent": Intent.PASS, "target": lead_pt, "is_user_pass": false, "mate": mate})

	# E. Safe Wide Sideline & Upfield Clearances (prioritise wide flanks in defensive third!)
	var clear_targets: Array[Vector2] = [
		Vector2(clampf(ball_pos.x + attack_dir * 400.0, PITCH_RECT.position.x + 92.0, PITCH_RECT.end.x - 92.0), PITCH_RECT.position.y + 62.0),
		Vector2(clampf(ball_pos.x + attack_dir * 400.0, PITCH_RECT.position.x + 92.0, PITCH_RECT.end.x - 92.0), PITCH_RECT.end.y - 62.0),
		Vector2(clampf(ball_pos.x + attack_dir * 440.0, PITCH_RECT.position.x + 96.0, PITCH_RECT.end.x - 96.0), PITCH_CENTER.y),
	]
	if ball_in_def_third or ball_in_danger:
		# Add sharper wide escape angles toward the touchlines to clear out of the goalmouth corridor
		clear_targets.append(Vector2(clampf(ball_pos.x + attack_dir * 250.0, PITCH_RECT.position.x + 90.0, PITCH_RECT.end.x - 90.0), PITCH_RECT.position.y + 50.0))
		clear_targets.append(Vector2(clampf(ball_pos.x + attack_dir * 250.0, PITCH_RECT.position.x + 90.0, PITCH_RECT.end.x - 90.0), PITCH_RECT.end.y - 50.0))
	for ct in clear_targets:
		var v_c := _solve_direct_strike_vel(arena, ath, ct, 0.94 * speed_mult, 600.0 * speed_mult)
		if v_c.length() > 40.0:
			candidate_shots.append({"vel": v_c, "intent": Intent.CLEAR, "target": ct, "is_user_pass": false})

	# F. Touchline Bank-Around Approach whenever athlete is ahead of the ball OR direct approach is obstructed!
	var approach_obstructed := _is_lane_blocked_excluding(ath.pos2d, ball_pos, opponents, null, null, 20.0) or _is_lane_blocked_excluding(ath.pos2d, ball_pos, team, ath, null, 20.0)
	var athlete_ahead_of_ball := (ath.pos2d.x - ball_pos.x) * attack_dir > -18.0
	if foresight >= 0.50 and (candidate_shots.size() < 2 or approach_obstructed or athlete_ahead_of_ball):
		var primary_goal: Vector2 = Vector2(open_slots[0]["pt"]) if not open_slots.is_empty() else Vector2(enemy_goal.x, PITCH_CENTER.y)
		for bank_top in [true, false]:
			var v_ba := _solve_bank_approach_vel(arena, ath, primary_goal, bank_top, 0.96 * speed_mult)
			if v_ba.length() > 40.0:
				candidate_shots.append({"vel": v_ba, "intent": Intent.BANK_SHOT, "target": primary_goal, "is_user_pass": false})

	# Evaluate every candidate using our exact strike simulator
	var best_score := -99999.0
	var best_vel := Vector2.ZERO
	var best_intent := Intent.NONE
	var best_target := ball_pos
	var best_ball_end := ball_pos
	var best_ball_init_vel := Vector2.ZERO
	var best_hit_time := 99.0
	var best_scored_clean := false
	var best_collected_pickup: MagicalPickup = null
	var best_pass_mate: StreetAthlete = null
	var best_rebound_zone := Vector2.INF
	var found_valid_strike := false

	# Track the best scoring-shot candidate independently so micro-refinement can turn near-misses into goals!
	var best_shot_score := -99999.0
	var best_shot_vel := Vector2.ZERO
	var best_shot_intent := Intent.SHOOT
	var best_shot_target := enemy_goal

	for cand in candidate_shots:
		var eval_c := _score_strike_candidate(
			arena, ath, cand, team, opponents, team_id, own_goal, enemy_goal,
			attack_dir, ball_pos, ball_dist_to_own, ball_in_danger or ball_in_def_third,
			reserved_lanes, team_holds_item, direct_shot_blocked, enemy_shield_active, planned_trajectories
		)
		if not bool(eval_c["valid"]):
			continue
		var sc: float = float(eval_c["score"])
		var ev_intent: int = int(eval_c["intent"])
		var ev_target: Vector2 = eval_c["target"]

		# Subtle human-like persona preference on near-tied shots/banks (never overrides a real advantage!)
		if bool(eval_c["scored_clean"]):
			var corner_sign := 1.0 if (ev_target.y - PITCH_CENTER.y) >= 0.0 else -1.0
			sc += corner_sign * corner_pref * 18.0
		if ev_intent == Intent.BANK_SHOT:
			sc += bank_bias * 22.0

		if ev_intent in [Intent.SHOOT, Intent.BANK_SHOT] and sc > best_shot_score:
			best_shot_score = sc
			best_shot_vel = cand["vel"]
			best_shot_intent = ev_intent
			best_shot_target = ev_target

		if sc > best_score:
			best_score = sc
			best_vel = cand["vel"]
			best_intent = ev_intent
			best_target = ev_target
			best_ball_end = eval_c["ball_end_pos"]
			best_ball_init_vel = eval_c["ball_init_vel"]
			best_hit_time = float(eval_c["hit_time"])
			best_scored_clean = bool(eval_c["scored_clean"])
			best_collected_pickup = eval_c.get("collected_pickup", null)
			best_rebound_zone = eval_c.get("rebound_zone", Vector2.INF)
			var mate_v: Variant = cand.get("mate", null)
			best_pass_mate = (mate_v as StreetAthlete) if mate_v is StreetAthlete else null
			found_valid_strike = true

	# G. Micro-Angle & Speed Precision Refinement:
	# Always refine BOTH the best overall play AND the best scoring-shot candidate when no clean goal was found yet,
	# discovering razor-thin gaps past keepers, goalposts, and walls!
	if found_valid_strike and not best_scored_clean and foresight >= 0.70:
		var refine_seeds: Array[Dictionary] = []
		if best_score > 100.0:
			refine_seeds.append({"vel": best_vel, "intent": best_intent, "target": best_target, "mate": best_pass_mate})
		if best_shot_vel.length() > 40.0 and best_shot_vel.distance_to(best_vel) > 12.0 and best_shot_score > 80.0:
			refine_seeds.append({"vel": best_shot_vel, "intent": best_shot_intent, "target": best_shot_target, "mate": null})

		for seed in refine_seeds:
			var base_vel: Vector2 = seed["vel"]
			var seed_intent: int = int(seed["intent"])
			var seed_target: Vector2 = seed["target"]
			var seed_mate: StreetAthlete = seed["mate"]
			var ref_vels: Array[Vector2] = [
				base_vel.rotated(-0.018),
				base_vel.rotated(0.018),
				base_vel.rotated(-0.042),
				base_vel.rotated(0.042),
				base_vel.rotated(-0.078),
				base_vel.rotated(0.078),
			]
			if seed_intent in [Intent.SHOOT, Intent.BANK_SHOT, Intent.PASS]:
				ref_vels.append((base_vel * 1.14).limit_length(ath.max_launch_speed * speed_mult))
				ref_vels.append(base_vel * 0.85)
			for ref_vel in ref_vels:
				var ref_cand := {"vel": ref_vel, "intent": seed_intent, "target": seed_target, "is_user_pass": false, "mate": seed_mate}
				var eval_r := _score_strike_candidate(
					arena, ath, ref_cand, team, opponents, team_id, own_goal, enemy_goal,
					attack_dir, ball_pos, ball_dist_to_own, ball_in_danger or ball_in_def_third,
					reserved_lanes, team_holds_item, direct_shot_blocked, enemy_shield_active, planned_trajectories
				)
				if bool(eval_r["valid"]) and float(eval_r["score"]) > best_score:
					best_score = float(eval_r["score"])
					best_vel = ref_vel
					best_intent = int(eval_r["intent"])
					best_target = eval_r["target"]
					best_ball_end = eval_r["ball_end_pos"]
					best_ball_init_vel = eval_r["ball_init_vel"]
					best_hit_time = float(eval_r["hit_time"])
					best_scored_clean = bool(eval_r["scored_clean"])
					best_collected_pickup = eval_r.get("collected_pickup", null)
					best_rebound_zone = eval_r.get("rebound_zone", Vector2.INF)
					best_pass_mate = seed_mate

	if found_valid_strike and best_score > -110.0:
		return {
			"vel": best_vel,
			"score": best_score,
			"intent": best_intent,
			"target": best_target,
			"ball_end_pos": best_ball_end,
			"ball_init_vel": best_ball_init_vel,
			"hit_time": best_hit_time,
			"scored_clean": best_scored_clean,
			"collected_pickup": best_collected_pickup,
			"pass_mate": best_pass_mate,
			"rebound_zone": best_rebound_zone,
		}

	# No safe strike available (athlete is ahead of the ball / wrong side).
	# Circle cleanly AROUND the ball to get behind it on the attacking side without touching it!
	var side_y := -1.0 if ath.pos2d.y <= ball_pos.y else 1.0
	if ball_pos.y < PITCH_RECT.position.y + 118.0:
		side_y = 1.0
	elif ball_pos.y > PITCH_RECT.end.y - 118.0:
		side_y = -1.0
	var flank_pt := _clamp_to_pitch_margin(ball_pos + Vector2(-attack_dir * 112.0, side_y * 102.0), 68.0)
	var to_flank := flank_pt - ath.pos2d
	var flank_vel := to_flank.normalized() * _speed_for_distance(ath, to_flank.length(), 40.0, speed_mult) if to_flank.length() > 16.0 else Vector2.ZERO
	flank_vel = _ensure_safe_reposition(arena, ath, flank_vel, team, opponents, team_id, false, reserved_lanes, planned_trajectories)
	return {
		"vel": flank_vel,
		"score": -250.0 - ath.pos2d.distance_to(ball_pos) * 0.25,
		"intent": Intent.SUPPORT if flank_vel.length() > 35.0 else Intent.NONE,
		"target": flank_pt,
		"ball_end_pos": ball_pos,
		"ball_init_vel": Vector2.ZERO,
		"hit_time": 99.0,
		"scored_clean": false,
		"collected_pickup": null,
		"pass_mate": null,
		"rebound_zone": Vector2.INF,
	}


func _score_strike_candidate(
	arena: Node,
	ath: StreetAthlete,
	cand: Dictionary,
	team: Array[StreetAthlete],
	opponents: Array[StreetAthlete],
	team_id: int,
	own_goal: Vector2,
	enemy_goal: Vector2,
	attack_dir: float,
	ball_pos: Vector2,
	ball_dist_to_own: float,
	ball_in_danger: bool,
	reserved_lanes: Array[Dictionary],
	team_holds_item: bool = false,
	direct_shot_blocked: bool = false,
	enemy_shield_active: bool = false,
	planned_trajectories: Array[Dictionary] = []
) -> Dictionary:
	var cand_vel: Vector2 = cand["vel"]
	var intent: int = int(cand["intent"])
	var target_pt: Vector2 = cand["target"]
	var is_user_pass: bool = bool(cand.get("is_user_pass", false))
	var sim := simulate_strike(arena, ath, cand_vel, team, opponents, team_id)

	# HARD SAFETY GATES: must actually contact ball and NEVER threaten own goal!
	if not bool(sim["hit_ball"]):
		return {"valid": false}
	if bool(sim["scored_own_goal"]) or bool(sim["own_goal_danger"]):
		return {"valid": false}

	var b_end: Vector2 = sim["ball_end_pos"]
	var b_init: Vector2 = sim["ball_init_vel"]
	if b_init.length() < 95.0:
		return {"valid": false}

	# Never kick backward into own half when defending
	var progress_x := (b_end.x - ball_pos.x) * attack_dir
	if ball_dist_to_own < 395.0 and progress_x < -18.0:
		return {"valid": false}

	var score := 0.0
	var opp_clear: float = float(sim["min_opp_clearance"])
	var actual_intent := intent
	var actual_target := target_pt
	var scored_clean := false
	var rebound_zone := Vector2.INF

	if bool(sim["scored_enemy_goal"]):
		if bool(sim["ball_blocked_by_opp"]):
			# Real physical deflection off an opponent that STILL goes into the net!
			score += 1180.0 + minf(opp_clear, 120.0) * 1.4
		else:
			score += 1650.0 + minf(opp_clear, 160.0) * 2.8
			scored_clean = true
		if bool(sim["ball_bounced_wall"]):
			actual_intent = Intent.BANK_SHOT
			if Vector2(sim["ball_bounce_pos"]) != Vector2.INF:
				actual_target = sim["ball_bounce_pos"]
			# Reward clever bank shots around defenders when the direct lane is congested
			score += 145.0 if (direct_shot_blocked and not bool(sim["ball_blocked_by_opp"])) else 15.0
		else:
			actual_intent = Intent.SHOOT
	else:
		var dist_to_enemy: float = minf(b_end.distance_to(enemy_goal), float(sim["min_dist_to_enemy_goal"]))
		var blocked_opp: bool = bool(sim["ball_blocked_by_opp"])
		if blocked_opp and Vector2(sim["ball_block_pos"]) != Vector2.INF:
			var reb_p: Vector2 = sim.get("ball_rebound_pos", Vector2.INF)
			if reb_p != Vector2.INF and reb_p.distance_to(enemy_goal) < 420.0:
				var to_eg_r := (enemy_goal - reb_p).normalized()
				rebound_zone = _clamp_to_pitch_margin(reb_p - to_eg_r * 54.0, 72.0)

		if dist_to_enemy < 305.0 and (intent == Intent.SHOOT or intent == Intent.BANK_SHOT):
			if enemy_shield_active:
				# Don't smash the ball fruitlessly into an active enemy Goal Shield!
				score += 120.0
			elif blocked_opp:
				# Blocked shot — much lower than an open pass or clean bank shot!
				score += 240.0 + (305.0 - dist_to_enemy) * 0.65
			else:
				score += 540.0 + (305.0 - dist_to_enemy) * 1.50 + minf(opp_clear, 120.0) * 1.40
				if bool(sim["ball_bounced_wall"]):
					actual_intent = Intent.BANK_SHOT
					if Vector2(sim["ball_bounce_pos"]) != Vector2.INF:
						actual_target = sim["ball_bounce_pos"]
					if direct_shot_blocked:
						score += 115.0

		if intent == Intent.PASS:
			var pass_err := b_end.distance_to(target_pt)
			if pass_err < 175.0 and not blocked_opp:
				if is_user_pass:
					score += 710.0 - pass_err * 0.85
				else:
					var mate_ref: StreetAthlete = cand.get("mate", null)
					var mate_bonus := 0.0
					var receiver_open_goal := mate_ref != null and not _is_lane_blocked(target_pt, enemy_goal, opponents, 30.0)
					if receiver_open_goal:
						mate_bonus += 165.0
					if direct_shot_blocked:
						mate_bonus += 145.0 if receiver_open_goal else 85.0
					if enemy_shield_active:
						mate_bonus += 120.0 # Set up teammate for next turn after shield expires!
					# Extra reward if the receiving teammate has open space away from defenders
					var min_opp_to_recv := 999.0
					for opp in opponents:
						min_opp_to_recv = minf(min_opp_to_recv, opp.pos2d.distance_to(target_pt))
					mate_bonus += clampf(min_opp_to_recv - 55.0, 0.0, 150.0) * 0.60
					score += 510.0 + mate_bonus - pass_err * 0.85
			else:
				score -= 150.0
		elif intent == Intent.CLEAR:
			var gained_safety := b_end.distance_to(own_goal) - ball_dist_to_own
			var wide_dist := absf(b_end.y - PITCH_CENTER.y)
			var wide_bonus := 105.0 if wide_dist > 105.0 else (-75.0 if (wide_dist < 85.0 and b_end.distance_to(own_goal) < 330.0) else 0.0)
			if ball_in_danger:
				score += 515.0 + gained_safety * 1.25 + wide_bonus + minf(opp_clear, 100.0) * 1.20
				if blocked_opp:
					score -= 240.0
			else:
				score += 185.0 + gained_safety * 0.45 + wide_bonus * 0.4

		# General forward territorial gain
		score += progress_x * 0.42

	# Bonus when a valid strike also sweeps up a magical item on the way!
	var col_pickup: Variant = sim.get("collected_pickup", null)
	if col_pickup != null:
		score += 50.0 if team_holds_item else 145.0

	# Penalise collisions with teammates/opponents before ball, along ball path, or time-space trajectory conflicts
	if bool(sim["hit_teammate_first"]):
		score -= 620.0
	if bool(sim["hit_opponent_first"]):
		score -= 320.0
	if bool(sim["ball_blocked_by_mate"]):
		score -= 380.0
	if _ball_lanes_conflict(ath.pos2d, sim["ath_end_pos"], reserved_lanes, ath.body_radius * 1.85):
		score -= 360.0
	if _paths_collide_in_time(ath, cand_vel, planned_trajectories, 1.0):
		score -= 380.0

	# Prefer faster arrival time to win 50/50 contests
	var hit_t: float = float(sim["ball_hit_time"])
	score -= hit_t * 195.0
	score -= ath.pos2d.distance_to(ball_pos) * 0.12

	return {
		"valid": true,
		"score": score,
		"intent": actual_intent,
		"target": actual_target,
		"ball_end_pos": b_end,
		"ball_init_vel": b_init,
		"hit_time": hit_t,
		"scored_clean": scored_clean,
		"collected_pickup": col_pickup,
		"rebound_zone": rebound_zone,
	}


## Evaluates whether a pass-receiving teammate can execute a timed one-timer goal finish
## on a moving pass (sampling moving-ball waypoints + direct & wall-bank finishes)!
func _evaluate_one_timer_finish(
	arena: Node,
	ath: StreetAthlete,
	team: Array[StreetAthlete],
	opponents: Array[StreetAthlete],
	team_id: int,
	enemy_goal: Vector2,
	pred_ball_pos: Vector2,
	pred_ball_vel: Vector2,
	pass_strike_time: float,
	speed_mult: float,
	reserved_lanes: Array[Dictionary],
	open_slots: Array = [],
	ball_path: Array[Dictionary] = [],
	planned_trajectories: Array[Dictionary] = []
) -> Dictionary:
	var ball: StreetBall = arena.ball
	var contact_dist := ath.body_radius + ball.radius

	# Aim for the most open goalmouth slots (plus top/bottom wall-bank mirror if needed)
	var goal_targets: Array[Vector2] = []
	for s_idx in range(mini(2, open_slots.size())):
		var s_dict: Dictionary = open_slots[s_idx]
		goal_targets.append(Vector2(s_dict["pt"]))
	if goal_targets.is_empty():
		goal_targets.append(enemy_goal)
	var top_wall_y: float = PITCH_RECT.position.y + ball.radius
	var bot_wall_y: float = PITCH_RECT.end.y - ball.radius
	goal_targets.append(Vector2(enemy_goal.x, top_wall_y - (PITCH_CENTER.y - top_wall_y) / WALL_RESTITUTION_BALL))
	goal_targets.append(Vector2(enemy_goal.x, bot_wall_y + (bot_wall_y - PITCH_CENTER.y) / WALL_RESTITUTION_BALL))

	# Build candidate intercept positions along the moving pass trajectory + final resting spot
	var intercept_pts: Array[Vector2] = [pred_ball_pos]
	if not ball_path.is_empty():
		var sample_step := maxi(1, ball_path.size() / 4)
		for i in range(0, ball_path.size(), sample_step):
			var wp: Dictionary = ball_path[i]
			if float(wp["t"]) > pass_strike_time + 0.08:
				var wp_pos: Vector2 = wp["pos"]
				if ath.pos2d.distance_to(wp_pos) < 360.0:
					intercept_pts.append(wp_pos)

	var best_vel := Vector2.ZERO
	var best_score := -9999.0
	var best_target := enemy_goal
	var best_intent := Intent.SHOOT

	for b_pt in intercept_pts:
		for g_target in goal_targets:
			var to_goal := (g_target - b_pt).normalized()
			var strike_pt := _clamp_to_pitch_margin(b_pt - to_goal * contact_dist, ath.body_radius + 4.0)
			var to_strike := strike_pt - ath.pos2d
			var dist := to_strike.length()
			if dist < 20.0 or dist > 380.0 or to_strike.normalized().dot(to_goal) < 0.06:
				continue
			if _ball_lanes_conflict(ath.pos2d, strike_pt, reserved_lanes, ath.body_radius * 1.75):
				continue

			for spd_fac: float in [0.76, 0.90, 1.0]:
				var base_spd := _speed_for_distance(ath, dist, 340.0, speed_mult)
				var max_spd := ath.max_launch_speed * speed_mult
				var cand_vel := to_strike.normalized() * clampf(base_spd * spd_fac, minf(340.0, max_spd), max_spd)
				if _paths_collide_in_time(ath, cand_vel, planned_trajectories, 0.95):
					continue
				var sim := simulate_strike(arena, ath, cand_vel, team, opponents, team_id, pred_ball_vel, pass_strike_time)
				if not bool(sim["hit_ball"]) or bool(sim["scored_own_goal"]) or bool(sim["own_goal_danger"]) or bool(sim["hit_teammate_first"]):
					continue
				if float(sim["ball_hit_time"]) <= pass_strike_time + 0.06:
					continue # Must strike AFTER the pass arrives!
				if bool(sim["scored_enemy_goal"]) and not bool(sim["ball_blocked_by_opp"]):
					var sc := 1080.0 + float(sim["min_opp_clearance"]) - float(sim["ball_hit_time"]) * 90.0
					if sc > best_score:
						best_score = sc
						best_vel = cand_vel
						best_intent = Intent.BANK_SHOT if bool(sim["ball_bounced_wall"]) else Intent.SHOOT
						best_target = sim["ball_bounce_pos"] if (best_intent == Intent.BANK_SHOT and Vector2(sim["ball_bounce_pos"]) != Vector2.INF) else g_target

	if best_vel.length() > 40.0:
		return {"vel": best_vel, "intent": best_intent, "target": best_target, "score": best_score}
	return {}


# =============================================================================
# INTERCEPT / TACKLE / SHOT-LANE BLOCK EVALUATOR
# =============================================================================

func _evaluate_intercept_for_athlete(
	arena: Node,
	ath: StreetAthlete,
	team: Array[StreetAthlete],
	opponents: Array[StreetAthlete],
	team_id: int,
	own_goal: Vector2,
	attack_dir: float,
	board: Dictionary,
	speed_mult: float,
	foresight: float,
	reserved_targets: Array[Vector2],
	reserved_lanes: Array[Dictionary] = [],
	planned_trajectories: Array[Dictionary] = []
) -> Dictionary:
	var best_score := -99999.0
	var best_vel := Vector2.ZERO
	var ball_ref: StreetBall = arena.ball
	var best_target: Vector2 = ball_ref.pos2d
	var primary_threat: StreetAthlete = board["primary_threat"]
	var threat_urgency: float = float(board["threat_urgency"])
	if primary_threat == null or threat_urgency < 0.35:
		return {"vel": Vector2.ZERO, "score": -99999.0, "intent": Intent.NONE, "target": Vector2.ZERO}

	var ball_pos: Vector2 = arena.ball.pos2d
	var threat_shot_target: Vector2 = board["threat_shot_target"]
	var threat_scoring: bool = bool(board.get("threat_has_scoring_shot", false))
	var threat_hit_t: float = float(board.get("threat_hit_time", board["rival_fastest_time"]))
	var threat_ball_vel: Vector2 = board.get("threat_ball_vel", Vector2.ZERO)
	var threat_ball_spd := maxf(threat_ball_vel.length(), 780.0)
	var threat_strike_pt: Vector2 = board.get("threat_strike_pt", ball_pos)
	var threat_path: Array = board.get("threat_ball_path", [])

	var min_x := PITCH_RECT.position.x + 112.0 if attack_dir > 0.0 else PITCH_RECT.position.x + 115.0
	var max_x := PITCH_RECT.end.x - 115.0 if attack_dir > 0.0 else PITCH_RECT.end.x - 112.0

	# Option 1A: Exact Predicted Ball-Trajectory Interception (anticipates wall & corner bounces!)
	if not threat_path.is_empty():
		var wp_step := maxi(1, threat_path.size() / 6)
		for wi in range(0, threat_path.size(), wp_step):
			var wp: Dictionary = threat_path[wi]
			var wp_t: float = float(wp["t"])
			var wp_pos: Vector2 = wp["pos"]
			var wp_bounced: bool = bool(wp["bounced"])
			var block_pt := Vector2(
				clampf(wp_pos.x, min_x, max_x),
				clampf(wp_pos.y, PITCH_RECT.position.y + 62.0, PITCH_RECT.end.y - 62.0)
			)
			block_pt = _separate_from_reserved(block_pt, reserved_targets, 102.0)
			var to_block := block_pt - ath.pos2d
			var d_blk := to_block.length()
			if d_blk < 14.0 or d_blk > 490.0:
				continue
			# Pick physics-accurate speed to arrive just in time before the ball reaches this waypoint
			var desired_t := maxf(0.08, wp_t - 0.04)
			var k := maxf(ath.linear_drag, 0.1)
			var exp_denom := maxf(1.0 - exp(-k * desired_t), 0.12)
			var req_spd := clampf((d_blk * k) / exp_denom + 70.0, 240.0, ath.max_launch_speed * speed_mult)
			var v_blk := to_block.normalized() * req_spd
			v_blk = _ensure_safe_reposition(arena, ath, v_blk, team, opponents, team_id, false, reserved_lanes, planned_trajectories)
			if v_blk.length() > 40.0:
				var arrive_t := _estimate_arrival_time(ath, d_blk, v_blk.length())
				var on_time := arrive_t <= wp_t + 0.05
				var goal_side_bonus := 45.0 if block_pt.distance_to(own_goal) < ball_pos.distance_to(own_goal) else -20.0
				var timing_bonus := 175.0 if (on_time and arrive_t >= threat_hit_t - 0.16) else (105.0 if on_time else -115.0)
				var bounce_bonus := 60.0 if wp_bounced else 0.0
				var scoring_bonus := 165.0 if threat_scoring else 40.0
				var sc_blk := 490.0 * threat_urgency + timing_bonus + scoring_bonus + bounce_bonus + goal_side_bonus - d_blk * 0.38
				if sc_blk > best_score:
					best_score = sc_blk
					best_vel = v_blk
					best_target = block_pt

	# Option 1B: Multi-Point Shot-Lane Interception fallback along the opponent's direct shot line
	var lane_fracs: Array[float] = [0.36, 0.52]
	if threat_scoring:
		lane_fracs = [0.28, 0.44, 0.62]
	for lane_t in lane_fracs:
		var block_pt := ball_pos.lerp(threat_shot_target, lane_t)
		block_pt.x = clampf(block_pt.x, min_x, max_x)
		block_pt.y = clampf(block_pt.y, PITCH_RECT.position.y + 68.0, PITCH_RECT.end.y - 68.0)
		block_pt = _separate_from_reserved(block_pt, reserved_targets, 108.0)

		var to_block := block_pt - ath.pos2d
		var d_blk := to_block.length()
		if d_blk > 18.0 and d_blk < 470.0:
			var v_blk := to_block.normalized() * _speed_for_distance(ath, d_blk, 95.0, speed_mult)
			v_blk = _ensure_safe_reposition(arena, ath, v_blk, team, opponents, team_id, false, reserved_lanes, planned_trajectories)
			if v_blk.length() > 40.0:
				var arrive_t := _estimate_arrival_time(ath, d_blk, v_blk.length())
				var ball_arrive_t := threat_hit_t + ball_pos.distance_to(block_pt) / threat_ball_spd
				var timing_bonus := 135.0 if arrive_t <= ball_arrive_t + 0.06 else -95.0
				var scoring_bonus := 145.0 if threat_scoring else 0.0
				var sc_blk := 480.0 * threat_urgency + timing_bonus + scoring_bonus - d_blk * 0.40
				if sc_blk > best_score:
					best_score = sc_blk
					best_vel = v_blk
					best_target = block_pt

	# Option 2: Proactive Body-Check / Tackle on the threatening opponent along their approach path!
	if foresight >= 0.65:
		for t_frac: float in [0.35, 0.55]:
			var opp_mid := primary_threat.pos2d.lerp(threat_strike_pt, t_frac)
			var to_opp := opp_mid - ath.pos2d
			var d_opp := to_opp.length()
			if d_opp > 24.0 and d_opp < 390.0:
				var v_tkl := to_opp.normalized() * _speed_for_distance(ath, d_opp, 360.0, speed_mult)
				var sim := simulate_strike(arena, ath, v_tkl, team, opponents, team_id)
				var safe := not bool(sim["scored_own_goal"]) and not bool(sim["own_goal_danger"]) and not bool(sim["hit_teammate_first"])
				if safe and not _ball_lanes_conflict(ath.pos2d, sim["ath_end_pos"], reserved_lanes, ath.body_radius * 1.75) and not _paths_collide_in_time(ath, v_tkl, planned_trajectories, 0.95):
					if bool(sim["hit_opponent_first"]) and sim["hit_opponent_target"] == primary_threat:
						var sc_tkl := 590.0 * threat_urgency + (135.0 if threat_scoring else 0.0) - d_opp * 0.36
						if sc_tkl > best_score:
							best_score = sc_tkl
							best_vel = v_tkl
							best_target = opp_mid

	return {
		"vel": best_vel,
		"score": best_score,
		"intent": Intent.INTERCEPT if best_vel.length() > 35.0 else Intent.NONE,
		"target": best_target,
		"ball_end_pos": ball_pos,
		"hit_time": 99.0,
	}


# =============================================================================
# PRO TEAM PLAY: COORDINATED OFFENSIVE SCREEN & SPOILER DISRUPTION
# =============================================================================

## Evaluates whether a surplus teammate can execute a coordinated body-check or lane screen
## against a rival keeper, shot-lane blocker, striker spoiler, or magical-pickup contester
## so the rival cannot disturb our team's scoring play or item pickup!
func _evaluate_coordinated_screen_for_athlete(
	arena: Node,
	ath: StreetAthlete,
	team: Array[StreetAthlete],
	opponents: Array[StreetAthlete],
	team_id: int,
	_own_goal: Vector2,
	enemy_goal: Vector2,
	attack_dir: float,
	play_origin: Vector2,
	play_target: Vector2,
	play_hit_time: float,
	scoring_play_covered: bool,
	team_pickup_target: MagicalPickup,
	screened_opponents: Array[StreetAthlete],
	speed_mult: float,
	reserved_targets: Array[Vector2],
	reserved_lanes: Array[Dictionary],
	planned_trajectories: Array[Dictionary] = []
) -> Dictionary:
	var ball_pos: Vector2 = arena.ball.pos2d
	var cur_turn: int = int(arena.turn_number)
	var persona := _get_athlete_persona(ath, cur_turn)
	var press_bias: float = float(persona["press_bias"])

	# 1. Rank rival spoilers by how much they can disturb our current scoring play or item pickup
	var spoiler_ranks: Array[Dictionary] = []
	var lane_seg := play_target - play_origin
	var lane_len := lane_seg.length()
	var lane_dir := lane_seg / lane_len if lane_len > 1.0 else Vector2(attack_dir, 0.0)

	for opp in opponents:
		if screened_opponents.has(opp):
			continue
		var d_ath := ath.pos2d.distance_to(opp.pos2d)
		if d_ath > 460.0:
			continue

		var threat_val := 0.0
		var role_tag := 0 # 1 = goal/lane blocker, 2 = striker/ball spoiler, 3 = pickup contester

		# Type A: Rival goalkeeper / goalmouth blocker sitting near enemy goal or shot corridor
		var d_eg := opp.pos2d.distance_to(enemy_goal)
		if d_eg < 265.0:
			threat_val += clampf((265.0 - d_eg) / 265.0, 0.0, 1.0) * 185.0
			role_tag = 1
		if lane_len > 20.0:
			var rel_o := opp.pos2d - play_origin
			var proj_o := rel_o.dot(lane_dir)
			if proj_o > 10.0 and proj_o < lane_len + 24.0:
				var perp_o := absf(rel_o.cross(lane_dir))
				if perp_o < 125.0:
					threat_val += clampf((125.0 - perp_o) / 125.0, 0.0, 1.0) * 165.0
					role_tag = 1

		# Type B: Rival spoiler close to the ball / play origin who can tackle our striker or spoil the 50/50
		var d_ball := opp.pos2d.distance_to(ball_pos)
		if d_ball < 275.0:
			var sp_val := clampf((275.0 - d_ball) / 275.0, 0.0, 1.0) * 165.0
			if sp_val > threat_val:
				role_tag = 2
			threat_val += sp_val * 0.72

		# Type C: Rival contesting the magical pickup our collector is racing for
		if team_pickup_target != null and is_instance_valid(team_pickup_target):
			var d_pk := opp.pos2d.distance_to(team_pickup_target.pos2d)
			if d_pk < 245.0:
				var pk_val := clampf((245.0 - d_pk) / 245.0, 0.0, 1.0) * 150.0
				if pk_val > threat_val:
					role_tag = 3
				threat_val += pk_val * 0.70

		if threat_val > 55.0:
			spoiler_ranks.append({"opp": opp, "val": threat_val, "role": role_tag, "dist": d_ath})

	if spoiler_ranks.is_empty():
		return {"valid": false, "score": -9999.0}

	spoiler_ranks.sort_custom(func(a, b): return float(a["val"]) > float(b["val"]))

	var best_score := -9999.0
	var best_vel := Vector2.ZERO
	var best_target := Vector2.ZERO
	var best_opp: StreetAthlete = null

	# 2. Evaluate top 2 rival spoilers using physics-verified Body-Check AND Positional Lane-Screen
	for s_idx in range(mini(2, spoiler_ranks.size())):
		var entry: Dictionary = spoiler_ranks[s_idx]
		var opp: StreetAthlete = entry["opp"]
		var base_val: float = float(entry["val"])
		var role_tag: int = int(entry["role"])

		# Tactic A: Direct Body-Check / Bump-Clear (physically knocks the defender out of the lane!)
		var to_opp := opp.pos2d - ath.pos2d
		var d_opp := to_opp.length()
		if d_opp > 22.0 and d_opp < 410.0:
			var bump_dir := to_opp / d_opp
			# Also test slight side-offset impacts to knock a goalmouth keeper sideways off the shot line
			var bump_dirs: Array[Vector2] = [bump_dir]
			if role_tag == 1 and d_opp > 65.0:
				bump_dirs.append(bump_dir.rotated(0.08))
				bump_dirs.append(bump_dir.rotated(-0.08))

			for b_dir in bump_dirs:
				var bump_spd := _speed_for_distance(ath, d_opp, 420.0, speed_mult)
				var v_bump := b_dir * bump_spd
				if _paths_collide_in_time(ath, v_bump, planned_trajectories, 0.96):
					continue
				var sim := simulate_strike(arena, ath, v_bump, team, opponents, team_id)
				# Hard safety gates: never touch our ball, never hit a teammate, never cross ball shot lanes!
				if bool(sim["scored_own_goal"]) or bool(sim["own_goal_danger"]) or bool(sim["hit_teammate_first"]) or bool(sim["hit_ball"]):
					continue
				if _ball_lanes_conflict(ath.pos2d, sim["ath_end_pos"], reserved_lanes, ath.body_radius * 1.78):
					continue
				if bool(sim["hit_opponent_first"]) and sim["hit_opponent_target"] == opp:
					var arrive_t := _estimate_arrival_time(ath, maxf(0.0, d_opp - (ath.body_radius + opp.body_radius)), v_bump.length())
					var timing_bonus := 68.0 if arrive_t <= play_hit_time + 0.14 else 18.0
					var cover_bonus := 42.0 if scoring_play_covered else 0.0
					# Extra reward when knocking a goalmouth keeper sideways away from the goal centre
					var lateral_bonus := 0.0
					if role_tag == 1:
						var away_from_goal_y := signf(opp.pos2d.y - PITCH_CENTER.y)
						if away_from_goal_y == 0.0:
							away_from_goal_y = 1.0
						if b_dir.y * away_from_goal_y > 0.20:
							lateral_bonus = 34.0
					var sc_bump := base_val + 85.0 + timing_bonus + cover_bonus + lateral_bonus + press_bias * 26.0 - d_opp * 0.34
					if sc_bump > best_score:
						best_score = sc_bump
						best_vel = v_bump
						best_target = opp.pos2d
						best_opp = opp

		# Tactic B: Positional Lane-Screen (Pick & Roll) — plant body across rival's rush lane
		var anchor_pt := ball_pos
		if role_tag == 3 and team_pickup_target != null and is_instance_valid(team_pickup_target):
			anchor_pt = team_pickup_target.pos2d
		elif role_tag == 1:
			anchor_pt = play_origin.lerp(play_target, 0.72)

		var screen_pt := _clamp_to_pitch_margin(opp.pos2d.lerp(anchor_pt, 0.36), 68.0)
		screen_pt = _separate_from_reserved(screen_pt, reserved_targets, 108.0)
		var to_scr := screen_pt - ath.pos2d
		var d_scr := to_scr.length()
		if d_scr > 20.0 and d_scr < 360.0:
			var v_scr := to_scr.normalized() * _speed_for_distance(ath, d_scr, 90.0, speed_mult)
			v_scr = _ensure_safe_reposition(arena, ath, v_scr, team, opponents, team_id, false, reserved_lanes, planned_trajectories)
			if v_scr.length() > 40.0:
				var cover_bonus_b := 35.0 if scoring_play_covered else 0.0
				var sc_scr := base_val + 38.0 + cover_bonus_b + press_bias * 18.0 - d_scr * 0.38
				if sc_scr > best_score:
					best_score = sc_scr
					best_vel = v_scr
					best_target = screen_pt
					best_opp = opp

	if best_vel.length() > 35.0 and best_opp != null:
		return {
			"valid": true,
			"vel": best_vel,
			"score": best_score,
			"intent": Intent.SCREEN,
			"target": best_target,
			"screened_opp": best_opp,
		}
	return {"valid": false, "score": -9999.0}


# =============================================================================
# UNIFIED DYNAMIC DEFENCE & ATTACKING SUPPORT BRAINS (NO FIXED ROLES)
# =============================================================================

func _plan_defensive_action(
	arena: Node,
	ath: StreetAthlete,
	team: Array[StreetAthlete],
	opponents: Array[StreetAthlete],
	team_id: int,
	own_goal: Vector2,
	_enemy_goal: Vector2,
	attack_dir: float,
	focus_ball: Vector2,
	board: Dictionary,
	speed_mult: float,
	foresight: float,
	reserved_targets: Array[Vector2],
	reserved_lanes: Array[Dictionary],
	def_slot_idx: int,
	teammate_handling_ball: bool,
	allow_intercept: bool = true,
	planned_trajectories: Array[Dictionary] = []
) -> Dictionary:
	var ball_pos: Vector2 = arena.ball.pos2d
	var ball_dist_to_own := ball_pos.distance_to(own_goal)
	var ball_in_def_third: bool = bool(board.get("ball_in_def_third", ball_dist_to_own < 315.0))
	var threat_scoring: bool = bool(board.get("threat_has_scoring_shot", false))
	var threat_path: Array = board.get("threat_ball_path", [])
	var is_deepest_cover := (def_slot_idx == 0)

	# 1. If deepest defender and ball is dangerously close with nobody else handling it, clear WIDE or outlet pass!
	if is_deepest_cover and not teammate_handling_ball and (ball_dist_to_own < 265.0 or ball_in_def_third) and ath.pos2d.distance_to(ball_pos) < 255.0:
		var best_vel := Vector2.ZERO
		var best_score := -9999.0
		var best_intent := Intent.CLEAR
		var best_target := ball_pos

		var clear_targets: Array[Vector2] = [
			Vector2(own_goal.x + attack_dir * 420.0, PITCH_RECT.position.y + 58.0),
			Vector2(own_goal.x + attack_dir * 420.0, PITCH_RECT.end.y - 58.0),
			Vector2(own_goal.x + attack_dir * 265.0, PITCH_RECT.position.y + 48.0),
			Vector2(own_goal.x + attack_dir * 265.0, PITCH_RECT.end.y - 48.0),
			Vector2(own_goal.x + attack_dir * 455.0, PITCH_CENTER.y),
		]
		for ct in clear_targets:
			var v_c := _solve_direct_strike_vel(arena, ath, ct, 0.95 * speed_mult, 600.0 * speed_mult)
			if v_c.length() < 40.0:
				continue
			var sim := simulate_strike(arena, ath, v_c, team, opponents, team_id)
			if bool(sim["hit_ball"]) and not bool(sim["scored_own_goal"]) and not bool(sim["own_goal_danger"]) and not bool(sim["hit_teammate_first"]):
				var b_end: Vector2 = sim["ball_end_pos"]
				var gain := b_end.distance_to(own_goal) - ball_dist_to_own
				var wide_bonus := 95.0 if absf(b_end.y - PITCH_CENTER.y) > 105.0 else -35.0
				var clean_bonus := 80.0 if not bool(sim["ball_blocked_by_opp"]) else -160.0
				if bool(sim["ball_blocked_by_mate"]):
					clean_bonus -= 180.0
				var clear_sc := gain + wide_bonus + clean_bonus
				if gain > 65.0 and clear_sc > best_score:
					best_score = clear_sc
					best_vel = v_c
					best_intent = Intent.CLEAR
					best_target = ct

		# Wall-bank clearance fallback when direct clearances are obstructed
		if best_vel.length() < 40.0 and foresight >= 0.55:
			var up_clear := Vector2(own_goal.x + attack_dir * 380.0, PITCH_RECT.position.y + 64.0)
			var dn_clear := Vector2(own_goal.x + attack_dir * 380.0, PITCH_RECT.end.y - 64.0)
			for bank_top in [true, false]:
				var ct_b := up_clear if bank_top else dn_clear
				var v_ba := _solve_bank_approach_vel(arena, ath, ct_b, bank_top, 0.95 * speed_mult)
				if v_ba.length() < 40.0:
					continue
				var sim := simulate_strike(arena, ath, v_ba, team, opponents, team_id)
				if bool(sim["hit_ball"]) and not bool(sim["scored_own_goal"]) and not bool(sim["own_goal_danger"]) and not bool(sim["hit_teammate_first"]):
					var b_end: Vector2 = sim["ball_end_pos"]
					var gain := b_end.distance_to(own_goal) - ball_dist_to_own
					if gain > 70.0 and gain > best_score:
						best_score = gain
						best_vel = v_ba
						best_intent = Intent.CLEAR
						best_target = ct_b

		if foresight >= 0.65:
			for mate in team:
				if mate == ath:
					continue
				if (mate.pos2d.x - ball_pos.x) * attack_dir > 85.0:
					var lead := _clamp_to_pitch_margin(mate.pos2d + Vector2(attack_dir * 48.0, 0.0), 70.0)
					var v_p := _solve_direct_strike_vel(arena, ath, lead, 0.84 * speed_mult, 520.0 * speed_mult)
					if v_p.length() < 40.0:
						continue
					var sim := simulate_strike(arena, ath, v_p, team, opponents, team_id)
					if bool(sim["hit_ball"]) and not bool(sim["scored_own_goal"]) and not bool(sim["own_goal_danger"]) and not bool(sim["ball_blocked_by_opp"]) and not bool(sim["hit_teammate_first"]):
						var b_end: Vector2 = sim["ball_end_pos"]
						var gain := b_end.distance_to(own_goal) - ball_dist_to_own + 120.0
						if gain > best_score and b_end.distance_to(lead) < 155.0:
							best_score = gain
							best_vel = v_p
							best_intent = Intent.PASS
							best_target = lead

		if best_vel.length() > 40.0:
			return {"vel": best_vel, "intent": best_intent, "target": best_target}

	# 2. If a rival is threatening an imminent shot or has a clear lane, evaluate an active INTERCEPT!
	if allow_intercept and foresight >= 0.45 and (float(board["threat_urgency"]) > 0.52 or threat_scoring or ball_in_def_third):
		var int_res := _evaluate_intercept_for_athlete(
			arena, ath, team, opponents, team_id, own_goal, attack_dir, board, speed_mult, foresight, reserved_targets, reserved_lanes, planned_trajectories
		)
		if float(int_res["score"]) > 210.0 and Vector2(int_res["vel"]).length() > 35.0:
			return {"vel": int_res["vel"], "intent": Intent.INTERCEPT, "target": int_res["target"]}

	# 3. Dynamic goal-side defensive positioning (seal the exact incoming shot or bank-shot lane!)
	var ball_in_own_half := (focus_ball.x - PITCH_CENTER.x) * attack_dir < 55.0
	if is_deepest_cover:
		# Protect the goal corridor dynamically (active box guard in own half, stepping up when attacking)
		var ideal_x := own_goal.x + attack_dir * (94.0 if (ball_in_own_half or ball_in_def_third) else 172.0)
		var ideal_y := PITCH_CENTER.y
		var snapped_to_path := false
		# If opponent has a predicted scoring shot (including wall/corner banks!), snap directly onto that path at ideal_x!
		if threat_scoring and not threat_path.is_empty():
			var best_dx := 9999.0
			for wp in threat_path:
				var wp_pos: Vector2 = wp["pos"]
				var dx := absf(wp_pos.x - ideal_x)
				if dx < best_dx and wp_pos.y >= GOAL_Y_MIN - 28.0 and wp_pos.y <= GOAL_Y_MAX + 28.0:
					best_dx = dx
					ideal_y = clampf(wp_pos.y, GOAL_Y_MIN + 18.0, GOAL_Y_MAX - 18.0)
					snapped_to_path = true
		if not snapped_to_path:
			var anchor_pt: Vector2 = Vector2(board["threat_shot_target"]) if (float(board["threat_urgency"]) > 0.48 or threat_scoring) else own_goal
			var denom := focus_ball.x - anchor_pt.x
			var line_t := clampf((ideal_x - anchor_pt.x) / denom if absf(denom) > 20.0 else 0.25, 0.0, 1.0)
			var projected_y := lerpf(anchor_pt.y, focus_ball.y, clampf(line_t * 1.12, 0.0, 0.78))
			ideal_y = clampf(projected_y, GOAL_Y_MIN + 20.0, GOAL_Y_MAX - 20.0)
		var target := _separate_from_reserved(Vector2(ideal_x, ideal_y), reserved_targets, 108.0)
		var diff := target - ath.pos2d
		if diff.length() < 16.0:
			return {"vel": Vector2.ZERO, "intent": Intent.NONE, "target": target}
		var vel := diff.normalized() * _speed_for_distance(ath, diff.length(), 45.0, speed_mult)
		return {"vel": vel, "intent": Intent.DEFEND, "target": target}

	# Slot 2 (3-4 player heavy-threat collapse): seal the opposite goal window / mark secondary attacker
	if def_slot_idx >= 2:
		var sec_y: float = float(board.get("own_second_window_y", PITCH_CENTER.y))
		var sec_threat: StreetAthlete = board.get("secondary_threat", null)
		var collapse_pt := Vector2(own_goal.x + attack_dir * 136.0, clampf(sec_y, GOAL_Y_MIN + 22.0, GOAL_Y_MAX - 22.0))
		if sec_threat != null and sec_threat.pos2d.distance_to(own_goal) < 420.0:
			# Step goal-side between secondary attacker and our open second goal window
			var mark_pt := sec_threat.pos2d.lerp(Vector2(own_goal.x, sec_y), 0.45)
			collapse_pt = collapse_pt.lerp(mark_pt, 0.58)
		collapse_pt = _clamp_to_pitch_margin(collapse_pt, 74.0)
		collapse_pt = _separate_from_reserved(collapse_pt, reserved_targets, 118.0)
		var diff_c := collapse_pt - ath.pos2d
		if diff_c.length() < 20.0:
			return {"vel": Vector2.ZERO, "intent": Intent.NONE, "target": collapse_pt}
		var vel_c := diff_c.normalized() * _speed_for_distance(ath, diff_c.length(), 50.0, speed_mult)
		return {"vel": vel_c, "intent": Intent.DEFEND, "target": collapse_pt}

	# Mid-corridor defensive screen when under pressure
	var screen_pt: Vector2
	if ball_in_own_half or ball_in_def_third:
		screen_pt = own_goal.lerp(focus_ball, 0.46)
	else:
		screen_pt = Vector2(PITCH_CENTER.x - attack_dir * 95.0, lerpf(PITCH_CENTER.y, focus_ball.y, 0.46))

	var nearest_opp_y := focus_ball.y
	var min_d := 9999.0
	for opp in opponents:
		var d := opp.pos2d.distance_to(own_goal)
		if d < min_d:
			min_d = d
			nearest_opp_y = opp.pos2d.y

	var min_x := PITCH_RECT.position.x + 155.0 if attack_dir > 0.0 else PITCH_RECT.position.x + 128.0
	var max_x := PITCH_RECT.end.x - 128.0 if attack_dir > 0.0 else PITCH_RECT.end.x - 155.0
	screen_pt.x = clampf(screen_pt.x, min_x, max_x)
	screen_pt.y = clampf(lerpf(screen_pt.y, nearest_opp_y, 0.30), PITCH_RECT.position.y + 74.0, PITCH_RECT.end.y - 74.0)
	screen_pt = _separate_from_reserved(screen_pt, reserved_targets, 142.0)

	var diff_m := screen_pt - ath.pos2d
	if diff_m.length() < 22.0:
		return {"vel": Vector2.ZERO, "intent": Intent.NONE, "target": screen_pt}
	var vel_m := diff_m.normalized() * _speed_for_distance(ath, diff_m.length(), 45.0, speed_mult)
	return {"vel": vel_m, "intent": Intent.DEFEND, "target": screen_pt}


## Fluid off-ball counter-attack lane coverage: positions a teammate goal-side of a lurking
## rival counter-attacker and across the counter-pass lane when the squad pushes forward.
func _plan_counter_cover_action(
	arena: Node,
	ath: StreetAthlete,
	team: Array[StreetAthlete],
	opponents: Array[StreetAthlete],
	team_id: int,
	own_goal: Vector2,
	attack_dir: float,
	focus_ball: Vector2,
	counter_threats: Array[StreetAthlete],
	speed_mult: float,
	reserved_targets: Array[Vector2],
	reserved_lanes: Array[Dictionary],
	planned_trajectories: Array[Dictionary] = []
) -> Dictionary:
	if counter_threats.is_empty():
		return {"valid": false}
	var key_opp: StreetAthlete = counter_threats[0]
	# Anchor on the counter-pass lane between the ball/play and the lurking rival, biased goal-side
	var goal_side_mark := key_opp.pos2d.lerp(own_goal, 0.34)
	var lane_cut := focus_ball.lerp(key_opp.pos2d, 0.56)
	var cover_pt := goal_side_mark.lerp(lane_cut, 0.45)
	# Keep a balanced pivot depth in our half / midfield so we cut off rebounds and counter outlets
	var pivot_limit_x := PITCH_CENTER.x + attack_dir * 45.0
	if attack_dir > 0.0:
		cover_pt.x = clampf(cover_pt.x, PITCH_RECT.position.x + 150.0, pivot_limit_x)
	else:
		cover_pt.x = clampf(cover_pt.x, pivot_limit_x, PITCH_RECT.end.x - 150.0)
	cover_pt.y = clampf(cover_pt.y, PITCH_RECT.position.y + 76.0, PITCH_RECT.end.y - 76.0)
	cover_pt = _separate_from_reserved(cover_pt, reserved_targets, 146.0)

	var diff := cover_pt - ath.pos2d
	if diff.length() < 24.0:
		return {"valid": true, "vel": Vector2.ZERO, "intent": Intent.NONE, "target": cover_pt}
	var raw_vel := diff.normalized() * _speed_for_distance(ath, diff.length(), 42.0, speed_mult)
	var safe_vel := _ensure_safe_reposition(arena, ath, raw_vel, team, opponents, team_id, false, reserved_lanes, planned_trajectories)
	return {
		"valid": true,
		"vel": safe_vel,
		"intent": Intent.DEFEND if safe_vel.length() > 35.0 else Intent.NONE,
		"target": cover_pt,
	}


func _plan_support_run(
	arena: Node,
	ath: StreetAthlete,
	team: Array[StreetAthlete],
	opponents: Array[StreetAthlete],
	own_goal: Vector2,
	enemy_goal: Vector2,
	attack_dir: float,
	focus_ball: Vector2,
	team_shooting: bool,
	is_pass_receiver: bool,
	has_rebound_zone: bool,
	rebound_zone: Vector2,
	reserved_targets: Array[Vector2],
	runner_idx: int,
	speed_mult: float,
	scoring_play_covered: bool = false,
	play_side_y: float = PITCH_CENTER.y,
	open_slots: Array = [],
	situation: String = "open_attack"
) -> Dictionary:
	var cur_turn: int = int(arena.turn_number) if arena != null else 0
	var persona := _get_athlete_persona(ath, cur_turn)
	var organic_off: Vector2 = persona["organic_offset"]
	var wing_pref: float = float(persona["wing_pref"])
	var finisher_bias: float = float(persona["finisher_bias"])

	# 1. Pass-and-Go Receiver Setup: align behind the predicted pass arrival point directly on the line
	# to the most open enemy goal window so the next turn is a clean, straight-line finish!
	if is_pass_receiver:
		var aim_goal_pt: Vector2 = enemy_goal
		if not open_slots.is_empty():
			var top_slot_v: Variant = open_slots[0]
			if top_slot_v is Dictionary and (top_slot_v as Dictionary).has("pt"):
				aim_goal_pt = Vector2((top_slot_v as Dictionary)["pt"])
		var to_eg := (aim_goal_pt - focus_ball).normalized()
		var recv_pt := _clamp_to_pitch_margin(focus_ball - to_eg * 68.0 + organic_off * 0.30, 70.0)
		recv_pt = _separate_from_reserved(recv_pt, reserved_targets, 118.0)
		var d_r := recv_pt - ath.pos2d
		if d_r.length() < 22.0:
			return {"vel": Vector2.ZERO, "intent": Intent.NONE, "target": recv_pt}
		var v_r := d_r.normalized() * _speed_for_distance(ath, d_r.length(), 45.0, speed_mult)
		return {"vel": v_r, "intent": Intent.SUPPORT, "target": recv_pt}

	# 2. Evaluate situation-aware open passing-lane, back-post tap-in, decoy weak-side cut,
	#    contested midfield triangle, counter-spring outlet, and rebound pockets
	var lead_x := 182.0 if team_shooting else 154.0
	var fwd_x := clampf(focus_ball.x + attack_dir * lead_x, PITCH_RECT.position.x + 150.0, PITCH_RECT.end.x - 130.0)
	var mid_x := clampf(focus_ball.x + attack_dir * 78.0, PITCH_RECT.position.x + 150.0, PITCH_RECT.end.x - 130.0)
	var back_post_x := clampf(enemy_goal.x - attack_dir * 146.0, PITCH_RECT.position.x + 155.0, PITCH_RECT.end.x - 155.0)

	var top_lane := PITCH_RECT.position.y + 88.0
	var bot_lane := PITCH_RECT.end.y - 88.0
	var opp_wing := top_lane if play_side_y > PITCH_CENTER.y else bot_lane
	var same_wing := bot_lane if play_side_y > PITCH_CENTER.y else top_lane
	var opp_post_y := (GOAL_Y_MIN + 22.0) if play_side_y > PITCH_CENTER.y else (GOAL_Y_MAX - 22.0)
	var near_post_y := (GOAL_Y_MAX - 26.0) if play_side_y > PITCH_CENTER.y else (GOAL_Y_MIN + 26.0)
	var decoy_cut_pt := Vector2(clampf(enemy_goal.x - attack_dir * 134.0, PITCH_RECT.position.x + 155.0, PITCH_RECT.end.x - 155.0), opp_wing)
	var triangle_outlet_pt := Vector2(clampf(focus_ball.x + attack_dir * 104.0, PITCH_RECT.position.x + 145.0, PITCH_RECT.end.x - 140.0), lerpf(opp_wing, PITCH_CENTER.y, 0.35))
	var counter_outlet_pt := Vector2(clampf(own_goal.x + attack_dir * (PITCH_RECT.size.x * 0.48), PITCH_RECT.position.x + 160.0, PITCH_RECT.end.x - 160.0), opp_wing)

	var candidates: Array[Vector2] = [
		Vector2(fwd_x, opp_wing),
		Vector2(fwd_x, lerpf(opp_wing, enemy_goal.y, 0.42)),
		Vector2(back_post_x, opp_post_y),
		Vector2(back_post_x, near_post_y),
		Vector2(mid_x, same_wing),
		Vector2(clampf(enemy_goal.x - attack_dir * 190.0, PITCH_RECT.position.x + 155.0, PITCH_RECT.end.x - 155.0), PITCH_CENTER.y + (84.0 if runner_idx % 2 == 0 else -84.0)),
	]
	if scoring_play_covered or team_shooting or situation == "clean_breakaway" or situation == "packed_box":
		candidates.append(decoy_cut_pt)
	if situation == "contested_midfield":
		candidates.append(triangle_outlet_pt)
	if situation == "siege_collapse" or situation == "defensive_press":
		candidates.append(counter_outlet_pt)
	if has_rebound_zone:
		candidates.append(rebound_zone)

	# Compute team vertical centre-of-mass across already-reserved teammates to reward natural pitch width!
	var team_avg_y := PITCH_CENTER.y
	if not reserved_targets.is_empty():
		var sum_y := 0.0
		for rt in reserved_targets:
			sum_y += rt.y
		team_avg_y = sum_y / float(reserved_targets.size())

	var best_spot: Vector2 = candidates[0]
	var best_score := -999999.0
	for cand in candidates:
		var raw_c := _clamp_to_pitch_margin(cand + organic_off, 72.0)
		var c := _separate_from_reserved(raw_c, reserved_targets, 172.0)
		var score := 0.0
		if has_rebound_zone and cand == rebound_zone:
			score += 195.0 + finisher_bias * 28.0 # Strong priority for attacking a predicted rebound or clearance landing zone!
		if (scoring_play_covered or team_shooting or situation == "clean_breakaway" or situation == "packed_box") and cand == decoy_cut_pt:
			score += 132.0 + finisher_bias * 22.0 # Weak-side decoy / far-post cut to stretch defenders & clean up deflections!
		if situation == "contested_midfield" and cand == triangle_outlet_pt:
			score += 118.0 # Angled pass-and-go / second-ball triangle outlet in contested midfield
		if (situation == "siege_collapse" or situation == "defensive_press") and cand == counter_outlet_pt:
			score += 145.0 # Counter-spring outlet ready to launch a breakaway off a clearance
		if (team_shooting or situation == "packed_box") and cand.distance_to(Vector2(back_post_x, opp_post_y)) < 14.0:
			score += 86.0 + finisher_bias * 24.0 # Back-post tap-in / rebound follow-up when teammate shoots or box is packed
		if not _is_lane_blocked(focus_ball, c, opponents, 32.0):
			score += 135.0
		if not _is_lane_blocked(c, enemy_goal, opponents, 30.0):
			score += 110.0 # True one-timer triangle: open to both ball AND enemy goal!
		if not _is_lane_blocked_excluding(focus_ball, c, team, ath, null, 28.0):
			score += 65.0
		# Natural pitch-width balance: reward spreading away from teammates' vertical cluster
		var width_sep := absf(c.y - team_avg_y)
		score += minf(width_sep, 180.0) * 0.42
		# Subtle individual wing personality so teammates don't mirror each other robotically
		var lane_sign := (c.y - PITCH_CENTER.y) / maxf(PITCH_RECT.size.y * 0.5, 1.0)
		score += lane_sign * wing_pref * 32.0
		var nearest_opp := 999.0
		for opp in opponents:
			nearest_opp = minf(nearest_opp, c.distance_to(opp.pos2d))
		score += minf(nearest_opp, 220.0) * 0.65
		var nearest_res := 999.0
		for rt in reserved_targets:
			nearest_res = minf(nearest_res, c.distance_to(rt))
		score += minf(nearest_res, 275.0) * 1.05
		if nearest_res < 145.0:
			score -= (145.0 - nearest_res) * 2.6
		score -= ath.pos2d.distance_to(c) * 0.22
		if score > best_score:
			best_score = score
			best_spot = c

	var diff := best_spot - ath.pos2d
	if diff.length() < 24.0:
		return {"vel": Vector2.ZERO, "intent": Intent.NONE, "target": best_spot}
	var vel := diff.normalized() * _speed_for_distance(ath, diff.length(), 45.0, speed_mult)
	return {"vel": vel, "intent": Intent.SUPPORT, "target": best_spot}


# =============================================================================
# GEOMETRY, STRIKE SOLVERS & OBSTACLE-SAFE REPOSITIONING HELPERS
# =============================================================================

## Drag-aware launch speed solver so TURBO_BOOST, FROST_TRAP, and normal turns hit exact distances.
func _speed_for_distance(ath: StreetAthlete, dist: float, residual_spd: float = 0.0, speed_mult: float = 1.0) -> float:
	var raw := residual_spd + dist * (ath.linear_drag + 0.56) + ath.stop_decel * 0.48
	return clampf(raw, minf(195.0, ath.max_launch_speed * speed_mult), ath.max_launch_speed * speed_mult)


func _solve_direct_strike_vel(arena: Node, ath: StreetAthlete, target_pt: Vector2, power_mult: float, min_spd: float) -> Vector2:
	if arena == null or arena.ball == null or ath == null:
		return Vector2.ZERO
	var ball: StreetBall = arena.ball
	var to_target := target_pt - ball.pos2d
	if to_target.length_squared() < 16.0:
		return Vector2.ZERO
	var orig_dir := to_target.normalized()
	var ball_to_target := orig_dir
	var contact_dist := ath.body_radius + ball.radius
	var wall_margin := ath.body_radius + 4.0
	var raw_strike := ball.pos2d - ball_to_target * contact_dist
	var strike_pt := _clamp_to_pitch_margin(raw_strike, wall_margin)

	if strike_pt.distance_to(raw_strike) > 6.0:
		var adj_vec := ball.pos2d - strike_pt
		if adj_vec.length_squared() < 4.0:
			return Vector2.ZERO
		var adj_dir := adj_vec.normalized()
		# Never flip shot direction backwards (e.g. toward own goal) when ball sits flush on a wall/corner!
		if adj_dir.dot(orig_dir) <= 0.25:
			return Vector2.ZERO
		ball_to_target = adj_dir
		strike_pt = _clamp_to_pitch_margin(ball.pos2d - ball_to_target * contact_dist, wall_margin)

	var to_strike := strike_pt - ath.pos2d
	var dist := to_strike.length()
	var safe_min_spd := minf(min_spd, ath.max_launch_speed)
	if dist < 18.0:
		return ball_to_target * clampf(ath.max_launch_speed * power_mult, safe_min_spd, ath.max_launch_speed)

	var approach_dot := to_strike.normalized().dot(ball_to_target)
	if approach_dot < 0.02:
		return Vector2.ZERO

	var angle_boost := lerpf(1.26, 1.0, clampf((approach_dot - 0.02) / 0.98, 0.0, 1.0))
	var base_spd := _speed_for_distance(ath, dist, 490.0 * power_mult, 1.0)
	var launch_spd := clampf(base_spd * angle_boost, safe_min_spd, ath.max_launch_speed)
	return to_strike.normalized() * launch_spd


## Generates angled glancing-cut deflection strikes when an athlete sits oblique to the ball-to-goal line.
func _solve_angled_deflection_vels(arena: Node, ath: StreetAthlete, target_pt: Vector2, speed_mult: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if arena == null or arena.ball == null or ath == null:
		return out
	var ball: StreetBall = arena.ball
	var to_target := target_pt - ball.pos2d
	if to_target.length_squared() < 16.0:
		return out
	var ball_to_target := to_target.normalized()
	var ath_to_ball := ball.pos2d - ath.pos2d
	var dist_b := ath_to_ball.length()
	if dist_b < 22.0 or dist_b > 420.0:
		return out
	var align := (ath_to_ball / dist_b).dot(ball_to_target)
	# Only needed for oblique/glancing angles where straight-behind strike is tight or slightly off-axis
	if align < -0.15 or align > 0.72:
		return out
	var contact_dist := ath.body_radius + ball.radius
	var wall_margin := ath.body_radius + 4.0
	for ang_off: float in [-0.22, 0.22]:
		var cut_dir := ball_to_target.rotated(ang_off)
		var strike_pt := _clamp_to_pitch_margin(ball.pos2d - cut_dir * contact_dist, wall_margin)
		var to_s := strike_pt - ath.pos2d
		var d_s := to_s.length()
		if d_s > 18.0 and (to_s / d_s).dot(cut_dir) > 0.05:
			var spd := _speed_for_distance(ath, d_s, 540.0, speed_mult)
			out.append((to_s / d_s) * spd)
	return out


func _solve_bank_approach_vel(arena: Node, ath: StreetAthlete, target_pt: Vector2, bank_top: bool, power_mult: float) -> Vector2:
	if arena == null or arena.ball == null or ath == null:
		return Vector2.ZERO
	var ball: StreetBall = arena.ball
	var to_target := target_pt - ball.pos2d
	if to_target.length_squared() < 16.0:
		return Vector2.ZERO
	var ball_to_target := to_target.normalized()
	var contact_dist := ath.body_radius + ball.radius
	var wall_margin := ath.body_radius + 4.0
	var strike_pt := _clamp_to_pitch_margin(ball.pos2d - ball_to_target * contact_dist, wall_margin)
	var wall_y := (PITCH_RECT.position.y + ath.body_radius) if bank_top else (PITCH_RECT.end.y - ath.body_radius)
	var mirrored_y := (wall_y - (strike_pt.y - wall_y) / WALL_RESTITUTION_DISC) if bank_top else (wall_y + (wall_y - strike_pt.y) / WALL_RESTITUTION_DISC)
	var mirrored_strike := Vector2(strike_pt.x, mirrored_y)
	var to_mirrored := mirrored_strike - ath.pos2d
	var dist := to_mirrored.length()
	if dist < 24.0 or dist > 920.0:
		return Vector2.ZERO
	var spd := clampf(_speed_for_distance(ath, dist, 460.0 * power_mult, 1.0), minf(600.0, ath.max_launch_speed), ath.max_launch_speed)
	return to_mirrored.normalized() * spd


func _clamp_to_pitch_margin(pt: Vector2, margin: float) -> Vector2:
	var out := Vector2(
		clampf(pt.x, PITCH_RECT.position.x + margin, PITCH_RECT.end.x - margin),
		clampf(pt.y, PITCH_RECT.position.y + margin, PITCH_RECT.end.y - margin)
	)
	# Keep targets clear of the 4 diagonal spring corner bumpers so AI never gets trapped or bounced out of corners
	var corner_min := CORNER_BUMPER_DEPTH + maxf(margin, 36.0)
	for ci in range(4):
		var cv: Vector2 = _CORNER_VERTS[ci]
		var cn: Vector2 = _CORNER_NORMALS[ci]
		var dist_c := (out - cv).dot(cn)
		if dist_c < corner_min:
			out += cn * (corner_min - dist_c)
	out.x = clampf(out.x, PITCH_RECT.position.x + margin, PITCH_RECT.end.x - margin)
	out.y = clampf(out.y, PITCH_RECT.position.y + margin, PITCH_RECT.end.y - margin)
	return out


func _estimate_end_pos(ath: StreetAthlete, vel: Vector2) -> Vector2:
	if vel.length_squared() < 900.0 or not vel.is_finite():
		return ath.pos2d
	var r := ath.body_radius
	var left := PITCH_RECT.position.x + r
	var right := PITCH_RECT.end.x - r
	var top := PITCH_RECT.position.y + r
	var bottom := PITCH_RECT.end.y - r
	var corner_min := CORNER_BUMPER_DEPTH + r
	var pos := ath.pos2d
	var v := vel
	var dt := 0.05
	for _i in range(16):
		if v.length_squared() < 400.0:
			break
		pos += v * dt
		v = StreetAthlete.apply_friction_vel(v, ath.linear_drag, ath.stop_decel, dt)
		if pos.x < left:
			pos.x = left
			if v.x < 0.0:
				v.x = absf(v.x) * WALL_RESTITUTION_DISC
		elif pos.x > right:
			pos.x = right
			if v.x > 0.0:
				v.x = -absf(v.x) * WALL_RESTITUTION_DISC
		if pos.y < top:
			pos.y = top
			if v.y < 0.0:
				v.y = absf(v.y) * WALL_RESTITUTION_DISC
		elif pos.y > bottom:
			pos.y = bottom
			if v.y > 0.0:
				v.y = -absf(v.y) * WALL_RESTITUTION_DISC
		if pos.x < PITCH_RECT.position.x + 150.0 or pos.x > PITCH_RECT.end.x - 150.0:
			if pos.y < PITCH_RECT.position.y + 150.0 or pos.y > PITCH_RECT.end.y - 150.0:
				for ci in range(4):
					var cv: Vector2 = _CORNER_VERTS[ci]
					var cn: Vector2 = _CORNER_NORMALS[ci]
					var dist_c := (pos - cv).dot(cn)
					if dist_c < corner_min:
						pos += cn * (corner_min - dist_c)
						var vn := v.dot(cn)
						if vn < -5.0:
							var out_n := maxf(absf(vn) * CORNER_BUMPER_RESTITUTION_DISC + CORNER_BOOST_ADD, CORNER_MIN_POP_DISC)
							v = ((v - cn * vn) * CORNER_TANGENT_KEEP + cn * out_n).limit_length(ath.max_launch_speed * 1.18)
						break
	return _clamp_to_pitch_margin(pos, 60.0)


func _separate_from_reserved(pt: Vector2, reserved: Array[Vector2], min_sep: float = 140.0) -> Vector2:
	var out := _clamp_to_pitch_margin(pt, 72.0)
	for _iter in range(3):
		for r_pt in reserved:
			var delta_v := out - r_pt
			var d := delta_v.length()
			if d < min_sep:
				var push_dir: Vector2
				if d > 1.0:
					push_dir = delta_v / d
				else:
					# Push away from nearest wall / toward pitch interior to avoid stacking on touchlines
					var to_center := PITCH_CENTER - out
					push_dir = to_center.normalized() if to_center.length_squared() > 1.0 else Vector2(0.0, 1.0)
				out += push_dir * (min_sep - d)
				out = _clamp_to_pitch_margin(out, 72.0)
				# If clamping pinned us back onto r_pt along a wall, step tangentially toward pitch center
				if out.distance_to(r_pt) < min_sep * 0.72:
					var inward := PITCH_CENTER - r_pt
					if inward.length_squared() > 1.0:
						out = _clamp_to_pitch_margin(r_pt + inward.normalized() * min_sep, 72.0)
	out.x = clampf(out.x, PITCH_RECT.position.x + 80.0, PITCH_RECT.end.x - 80.0)
	out.y = clampf(out.y, PITCH_RECT.position.y + 72.0, PITCH_RECT.end.y - 72.0)
	return out


func _ensure_safe_reposition(
	arena: Node,
	ath: StreetAthlete,
	vel: Vector2,
	team: Array[StreetAthlete],
	opponents: Array[StreetAthlete],
	team_id: int,
	allow_ball_contact: bool,
	reserved_lanes: Array[Dictionary] = [],
	planned_trajectories: Array[Dictionary] = []
) -> Vector2:
	var v := _steer_around_obstacles(arena, ath, vel, team, allow_ball_contact)
	if v.length() < 35.0:
		return v
	var sim := simulate_strike(arena, ath, v, team, opponents, team_id)
	var lane_bad := _ball_lanes_conflict(ath.pos2d, sim["ath_end_pos"], reserved_lanes, ath.body_radius * 1.85) or _paths_collide_in_time(ath, v, planned_trajectories, 1.0)
	var bad_contact := (bool(sim["scored_own_goal"]) or bool(sim["own_goal_danger"])) or bool(sim["hit_teammate_first"]) or (not allow_ball_contact and bool(sim["hit_ball"])) or lane_bad
	if not bad_contact:
		return v

	var angles: Array[float] = [0.42, -0.42, 0.82, -0.82, 1.22, -1.22]
	for ang in angles:
		var cand := v.rotated(ang).limit_length(minf(v.length(), 540.0))
		var csim := simulate_strike(arena, ath, cand, team, opponents, team_id)
		var c_lane_bad := _ball_lanes_conflict(ath.pos2d, csim["ath_end_pos"], reserved_lanes, ath.body_radius * 1.75) or _paths_collide_in_time(ath, cand, planned_trajectories, 0.96)
		var c_bad := (bool(csim["scored_own_goal"]) or bool(csim["own_goal_danger"])) or bool(csim["hit_teammate_first"]) or (not allow_ball_contact and bool(csim["hit_ball"])) or c_lane_bad
		if not c_bad:
			return cand
	# Last-resort shorter step in the desired direction if full-length travel crossed a lane
	var short_v := v * 0.62
	if short_v.length() > 80.0:
		var ssim := simulate_strike(arena, ath, short_v, team, opponents, team_id)
		var s_lane_bad := _ball_lanes_conflict(ath.pos2d, ssim["ath_end_pos"], reserved_lanes, ath.body_radius * 1.75) or _paths_collide_in_time(ath, short_v, planned_trajectories, 0.96)
		var s_bad := (bool(ssim["scored_own_goal"]) or bool(ssim["own_goal_danger"])) or bool(ssim["hit_teammate_first"]) or (not allow_ball_contact and bool(ssim["hit_ball"])) or s_lane_bad
		if not s_bad:
			return short_v
	return Vector2.ZERO


func _steer_around_obstacles(arena: Node, ath: StreetAthlete, vel: Vector2, team: Array[StreetAthlete], allow_ball_contact: bool) -> Vector2:
	var spd := vel.length()
	if spd < 40.0:
		return vel
	var dir := vel / spd
	var check_len := minf(spd * 0.38, 280.0)

	var ball_ref: StreetBall = arena.ball
	if not allow_ball_contact and ball_ref != null:
		var rel_ball: Vector2 = ball_ref.pos2d - ath.pos2d
		var proj_b: float = rel_ball.dot(dir)
		if proj_b > 6.0 and proj_b < check_len:
			var perp_b: float = absf(rel_ball.cross(dir))
			var ball_pad: float = ath.body_radius + ball_ref.radius + 18.0
			if perp_b < ball_pad:
				var side_b := -1.0 if rel_ball.cross(dir) >= 0.0 else 1.0
				vel = vel.rotated(side_b * 0.56).limit_length(minf(spd, 540.0))
				dir = vel.normalized()

	var safe_pad := ath.body_radius * 1.92
	var blocked_by: StreetAthlete = null
	var closest_proj := check_len
	for mate in team:
		if mate == ath:
			continue
		var rel := mate.pos2d - ath.pos2d
		var proj := rel.dot(dir)
		if proj > 8.0 and proj < closest_proj:
			var perp := absf(rel.cross(dir))
			if perp < safe_pad:
				closest_proj = proj
				blocked_by = mate
	if blocked_by == null:
		return vel
	var rel_b := blocked_by.pos2d - ath.pos2d
	var side_sign := -1.0 if rel_b.cross(dir) >= 0.0 else 1.0
	return vel.rotated(side_sign * 0.44).limit_length(minf(spd, 540.0))


## Checks static corridor conflicts strictly against reserved BALL shot lanes (`ath == null`).
func _ball_lanes_conflict(start_a: Vector2, end_a: Vector2, reserved_lanes: Array[Dictionary], min_dist: float) -> bool:
	if reserved_lanes.is_empty():
		return false
	var min_d_sq := min_dist * min_dist
	for lane in reserved_lanes:
		if lane.get("ath", null) != null:
			continue
		var s_b: Vector2 = lane["start"]
		var e_b: Vector2 = lane["end"]
		if _seg_to_seg_dist_sq(start_a, end_a, s_b, e_b) < min_d_sq:
			return true
	return false


## Time-parameterized collision check between athlete `ath` launching at `vel` and already-planned
## teammates' trajectories, preventing mid-flight crashes while allowing clean runs into vacated space!
func _paths_collide_in_time(ath: StreetAthlete, vel: Vector2, planned_trajectories: Array[Dictionary], pad_scale: float = 1.0) -> bool:
	if planned_trajectories.is_empty() or vel.length_squared() < 400.0:
		return false
	var k_a := maxf(ath.linear_drag, 0.1)
	var r_a := ath.body_radius
	var start_a := ath.pos2d
	var sample_times: Array[float] = [0.06, 0.13, 0.21, 0.30, 0.42, 0.56, 0.72]
	for traj in planned_trajectories:
		var other: Variant = traj.get("ath", null)
		if other == null or other == ath or not (other is StreetAthlete):
			continue
		var other_ath: StreetAthlete = other as StreetAthlete
		var start_b: Vector2 = traj["start"]
		var vel_b: Vector2 = traj["vel"]
		var k_b := maxf(other_ath.linear_drag, 0.1)
		var min_d := (r_a + other_ath.body_radius + 8.0) * pad_scale
		var min_d_sq := min_d * min_d
		for t in sample_times:
			var pa := _clamp_to_pitch_margin(start_a + vel * ((1.0 - exp(-k_a * t)) / k_a), r_a)
			var pb := _clamp_to_pitch_margin(start_b + vel_b * ((1.0 - exp(-k_b * t)) / k_b), other_ath.body_radius)
			if pa.distance_squared_to(pb) < min_d_sq:
				return true
	return false


func _lanes_conflict(start_a: Vector2, end_a: Vector2, reserved_lanes: Array[Dictionary], self_ath: StreetAthlete, min_dist: float) -> bool:
	if reserved_lanes.is_empty():
		return false
	var min_d_sq := min_dist * min_dist
	for lane in reserved_lanes:
		if lane.get("ath", null) == self_ath:
			continue
		var s_b: Vector2 = lane["start"]
		var e_b: Vector2 = lane["end"]
		if _seg_to_seg_dist_sq(start_a, end_a, s_b, e_b) < min_d_sq:
			return true
	return false


func _seg_to_seg_dist_sq(a1: Vector2, a2: Vector2, b1: Vector2, b2: Vector2) -> float:
	# Check endpoint-to-segment distances plus segment intersection (fast & exact in 2D)
	var inter: Variant = Geometry2D.segment_intersects_segment(a1, a2, b1, b2)
	if inter != null:
		return 0.0
	var d1 := Geometry2D.get_closest_point_to_segment(a1, b1, b2).distance_squared_to(a1)
	var d2 := Geometry2D.get_closest_point_to_segment(a2, b1, b2).distance_squared_to(a2)
	var d3 := Geometry2D.get_closest_point_to_segment(b1, a1, a2).distance_squared_to(b1)
	var d4 := Geometry2D.get_closest_point_to_segment(b2, a1, a2).distance_squared_to(b2)
	return minf(minf(d1, d2), minf(d3, d4))


func _is_lane_blocked(from_pt: Vector2, to_pt: Vector2, blockers: Array[StreetAthlete], pad: float = 42.0) -> bool:
	return _is_lane_blocked_excluding(from_pt, to_pt, blockers, null, null, pad)


func _is_lane_blocked_excluding(
	from_pt: Vector2,
	to_pt: Vector2,
	blockers: Array[StreetAthlete],
	exclude_a: StreetAthlete,
	exclude_b: StreetAthlete,
	pad: float = 42.0
) -> bool:
	var seg := to_pt - from_pt
	var seg_len := seg.length()
	if seg_len < 1.0:
		return false
	var dir := seg / seg_len
	for blk in blockers:
		if blk == exclude_a or blk == exclude_b:
			continue
		var rel := blk.pos2d - from_pt
		var proj := rel.dot(dir)
		if proj > 14.0 and proj < seg_len - 14.0:
			var perp_d := absf(rel.cross(dir))
			if perp_d < blk.body_radius + pad:
				return true
	return false
