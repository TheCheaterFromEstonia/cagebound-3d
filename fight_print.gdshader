shader_type canvas_item;
render_mode unshaded;
uniform vec4 low : source_color;
uniform vec4 high : source_color;
uniform float angle = 0.26;
uniform float seed = 0.0;
uniform float scale = 1.0;
float hash(vec2 p) {
	return fract(52.982 * fract(dot(p,vec2(.06711,.005837))));
}
void fragment() {
	vec2 p=UV;
	float x=p.x+angle*(p.y-.5);
	float wave=sin(p.y*8.0+seed)*.025;
	float ramp=smoothstep(.04,1.05,x+wave);
	vec3 rgb=mix(low.rgb,high.rgb,ramp);
	float fleck=hash(floor(FRAGCOORD.xy*.65));
	float stripe=fract(x*3.1+seed+.027*fleck);
	float dry=hash(floor(vec2(x*260.,p.y*72.)));
	float rip=step(.73+dry*.12,stripe);
	rgb*=1.-rip*.16;
	rgb+=step(.39,fract(x*8.2+seed)) * step(.39,1.-fract(x*8.2+seed))*.055;
	vec2 dots=fract(FRAGCOORD.xy/(6.0*scale))-.5;
	float radius=smoothstep(.1,1.,ramp)*.36;
	rgb*=1.-.33*(1.-smoothstep(radius,radius+.09,length(dots)));
	rgb+=(fleck-.5)*.043;
	COLOR=vec4(rgb,1.);
}