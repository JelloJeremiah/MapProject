// Opens up walls, roofs and trees that stand between the eye and a fight, in the tactics view.
// scripts/combat/cutaway.gd fills in these numbers and works out the same thing for mouse clicks: change both together.
// A shader that can discard is a quarter slower everywhere, so all of this is behind CUTAWAY, which is only defined during a fight.
// Outside a fight fight_count is 0 and fight_roof.w is 0, and nothing happens.

global uniform vec4 fight_roof; // Under a roof: height left standing in front, height left at the back, how far around, half the depth.
global uniform vec4 fight_middle; // Its middle (x, z), and which way is away from the eye (x, z).
global uniform int fight_count;
global uniform vec4 fighter_0; // The middle of somebody's body, and how wide a hole they need.
global uniform vec4 fighter_1;
global uniform vec4 fighter_2;
global uniform vec4 fighter_3;
global uniform vec4 fighter_4;
global uniform vec4 fighter_5;
global uniform vec4 fighter_6;
global uniform vec4 fighter_7;

// 1 where something hides this fighter, melting to 0 around the edge.
float hides(vec4 fighter, vec3 place, vec3 from) {
	vec3 toward = fighter.xyz - from;
	float away = length(toward);
	toward /= away;
	float along = dot(place - from, toward);
	if (fighter.w <= 0.0 || along > away - fighter.w * 0.8 || place.y < fighter.y) {
		return 0.0;
	}
	float beside = length(place - from - toward * along);
	return 1.0 - smoothstep(fighter.w * 0.75, fighter.w * 1.25, beside);
}

bool is_cut_away(vec3 place, vec3 from, vec2 pixel, bool is_ground) {
	if (fight_roof.w > 0.0) {
		vec2 from_middle = place.xz - fight_middle.xy;
		float back = smoothstep(0.3, 0.95, dot(from_middle, fight_middle.zw) / fight_roof.w);
		if (place.y > mix(fight_roof.x, fight_roof.y, back) && dot(from_middle, from_middle) < fight_roof.z * fight_roof.z) {
			return true;
		}
	}
	if (fight_count == 0 || is_ground) {
		return false;
	}
	float open = max(max(max(hides(fighter_0, place, from), hides(fighter_1, place, from)), max(hides(fighter_2, place, from), hides(fighter_3, place, from))),
			max(max(hides(fighter_4, place, from), hides(fighter_5, place, from)), max(hides(fighter_6, place, from), hides(fighter_7, place, from))));
	return open > fract(52.9829 * fract(dot(pixel, vec2(0.0671, 0.00584)))) * 0.98 + 0.01;
}
