shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, skip_vertex_transform;

uniform vec4 arc_color : source_color = vec4(1.0);
uniform float ribbon_width = 0.1;
uniform float fade : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	vec3 view_position = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 view_tangent = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 view_direction = vec3(0.0, 0.0, 1.0);
	if (PROJECTION_MATRIX[3][3] != 1.0 && dot(view_position, view_position) > 0.000001) {
		view_direction = normalize(-view_position);
	}
	vec3 side = cross(view_tangent, view_direction);
	if (dot(side, side) < 0.000001) {
		vec3 axis = abs(view_direction.x) < 0.9 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0);
		side = cross(view_direction, axis);
	}
	VERTEX = view_position + normalize(side) * (UV.y - 0.5) * ribbon_width;
}

void fragment() {
	float distance_from_center = UV.y * 2.0 - 1.0;
	float edge_value = exp(-4.0);
	float opacity = (exp(-4.0 * distance_from_center * distance_from_center) - edge_value) / (1.0 - edge_value);
	ALBEDO = arc_color.rgb;
	EMISSION = arc_color.rgb * 1.5 * fade;
	ALPHA = opacity * fade;
}
