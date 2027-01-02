shader_type spatial;
render_mode cull_disabled;
uniform vec4 kit : source_color;
uniform int sponsor;
const vec3 ink=vec3(.006,.007,.012);
const vec3 white=vec3(.90,.92,.97);

// Distances in the unposed garment's millimetres. UVs follow the cloth bones.
float line_at(float d,float w,float aa){
	return 1.0-smoothstep(w-aa,w+aa,abs(d));
}
float logo(vec2 pt,int index,float aa){
	vec2 p=pt;
	p.x=abs(p.x);
	if(index==0){ // wave
		return line_at(abs(pt.y-4.*sin(pt.x*.21))-4.6,2.,aa);
	}
	if(index==1){ // twin peaks
		return line_at(p.y+abs(p.x-8.)*1.65-6.,2.8,aa);
	}
	if(index==2){ // orbital
		return max(line_at(length(p)-10.,2.4,aa),line_at(pt.y-.38*pt.x,1.9,aa));
	}
	return line_at(abs(pt.x-pt.y*.45)-5.,3.,aa);
}
void fragment(){
	vec2 p=UV*1000.;
	float x=abs(p.x);
	float y=p.y;
	float aa=clamp(length(fwidth(p))*.38,.48,4.);
	float edge=x+.15*y;
	float cut=abs(y+30.)*.21;
	float diagonal=y-.6*x;
	vec3 cloth=kit.rgb;
	// Tonal jacquard and angular side insets.
	cloth*=.85+.15*smoothstep(-.2,.2,sin(diagonal*.16+floor(x/37.)));
	cloth=mix(cloth,ink,.53*smoothstep(134.+cut,139.+cut,edge));
	cloth=mix(cloth,ink,line_at(edge-cut-127.,2.4,aa));
	for (int j=0;j<3;j++){
		float u=float(j);
		float slash=line_at(diagonal+74.+u*14.,3.1,aa);
		slash*=smoothstep(100.+u*9.,107.+u*9.,x)*(1.-smoothstep(174.,181.,x));
		cloth=mix(cloth,white,slash);
	}
	if(y>78.-12.*(1.-smoothstep(40.,58.,x))){
		cloth=ink;
		cloth=mix(cloth,white,line_at(y-114.,1.4,aa));
		vec2 local=vec2(p.x,y-90.);
		if(x<18. && abs(local.y)<13.) cloth=mix(cloth,white,logo(local,sponsor,aa));
		if(x>28. && x<63.) cloth=mix(cloth,white,line_at(y-90.,1.5,aa));
	}
	cloth=mix(cloth,ink,smoothstep(158.,164.,-y));
	cloth=mix(cloth,white,line_at(y+168.,2.,aa));
	vec2 badge=vec2(x-98.,y+114.);
	if(length(badge)<31.){
		cloth=mix(cloth,ink,1.-smoothstep(25.,28.,length(badge)));
		cloth=mix(cloth,white,line_at(length(badge)-24.,1.4,aa));
		if(abs(badge.x)<16. && abs(badge.y)<13.) cloth=mix(cloth,white,logo(badge,p.x<0.?sponsor:(sponsor+1)%4,aa));
	}
	ALBEDO=cloth;
	ROUGHNESS=.88;
}
