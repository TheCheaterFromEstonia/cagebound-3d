shader_type canvas_item;
render_mode unshaded;
uniform sampler2D frame : hint_screen_texture, repeat_disable, filter_linear;
uniform float amount : hint_range(0.,1.) = 0.;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = SCREEN_PIXEL_SIZE * (1.65 * amount);
	vec3 rgb = texture(frame, uv).rgb * 0.32;
	rgb += (texture(frame, uv + vec2(d.x, 0.)).rgb + texture(frame, uv - vec2(d.x, 0.)).rgb
		+ texture(frame, uv + vec2(0., d.y)).rgb + texture(frame, uv - vec2(0., d.y)).rgb) * .11;
	rgb += (texture(frame, uv + d).rgb + texture(frame, uv - d).rgb
		+ texture(frame, uv + vec2(d.x,-d.y)).rgb + texture(frame, uv - vec2(d.x,-d.y)).rgb) * .06;
	float gray = dot(rgb, vec3(.2126, .7152, .0722));
	COLOR = vec4(mix(rgb, vec3(gray), .46 * amount), 1.);
}
