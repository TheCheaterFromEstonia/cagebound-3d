shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment() {
	vec2 p = UV * vec2(3.482,1.62) * 13.0;
	vec2 d = vec2(p.x+p.y, p.x-p.y);
	vec2 w = max(fwidth(d)*0.55,vec2(0.001));
	vec2 edge = abs(fract(d+0.5)-0.5);
	vec2 wire = 1.0-smoothstep(vec2(0.037)-w,vec2(0.037)+w,edge);
	ALBEDO=vec3(0.002,0.003,0.005);
	ALPHA = max(wire.x,wire.y)*0.84;
}
