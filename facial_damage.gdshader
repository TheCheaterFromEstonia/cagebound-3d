shader_type spatial;
uniform vec4 tone : source_color;
uniform vec4 hair : source_color;
uniform float beard;
uniform vec3 shape;
uniform vec2 injury;
uniform float blink;
varying vec3 rest;
float g(float x,float w){return exp(-x*x/(w*w));}
float spot(vec2 p,vec2 size){vec2 d=p/size;return exp(-dot(d,d));}
float edge(float d,float aa){return 1.-smoothstep(-aa,aa,d);}

void vertex(){
	// Millimetres in bind space. Keep the hairline and neck socket fixed.
	rest=VERTEX*1000.;
	float x=abs(rest.x);
	float y=rest.y;
	float front=smoothstep(32.,74.,-rest.z);
	float jaw=g(y+83.,30.);
	VERTEX.x*=1.+.093*shape.x*jaw+.12*shape.y*g(x,23.)*g(y+40.,16.)*front;
	VERTEX.z-=.004*front*(shape.y*g(x,14.)*g(y+35.,19.)+shape.z*g(x-46.,17.)*g(y+27.,15.));
	VERTEX.y+=.005*shape.z*smoothstep(65.,119.,-y);
	float damage=mix(injury.x,injury.y,smoothstep(-12.,12.,rest.x));
	VERTEX+=NORMAL*(.008*front*g(x-38.,24.)*g(y+25.,12.)*smoothstep(.15,.95,damage));
}

void fragment(){
	float x=abs(rest.x);
	float y=rest.y;
	float z=-rest.z;
	float aa=clamp(.55*length(fwidth(rest)),.38,4.);
	float front=smoothstep(30.,65.,z);
	float damage=mix(injury.x,injury.y,smoothstep(-12.,12.,rest.x));
	vec3 skin=tone.rgb;
	vec3 dark=skin*vec3(.17,.115,.105);
	vec3 base=skin;
	float gloss=.19;
	if(UV.x>.5){
		float hollow=spot(vec2(z-2.,y+23.),vec2(7.,13.));
		base*=mix(vec3(1.,.92,.88),vec3(.48,.31,.26),hollow);
		base*=1.-.55*spot(vec2(z-5.,y+24.),vec2(2.4,4.));
	}else{
		vec2 orbit=vec2(x-32.,y+9.);
		base*=1.-.23*front*spot(orbit,vec2(23.,12.));
		base*=1.-.18*g(y+100.,25.)*(1.-smoothstep(-10.,48.,z));
		base*=mix(vec3(1.),vec3(1.02,.96,.93),front*spot(vec2(x-43.,y+33.),vec2(24.,17.)));
		vec3 root=mix(hair.rgb*.58,skin*.04,.35);
		// Blend sideburns and moustache into the cheek instead of a separate shell.
		float grain=fract(sin(dot(floor(rest*1.35),vec3(12.71,78.22,43.6)))*4375.5);
		float noise=(grain-.5)*(1.-smoothstep(.5,2.,aa));
		float lip=y+67.5+2.4*pow(x/28.,2.)-.5*g(x-7.,4.);
		if(beard>0.){
			float border=-78.+.59*x+24.*smoothstep(56.,77.,x)+7.*g(x-33.,9.);
			float jaw=edge(y-border+noise*4.,6.)*smoothstep(-17.,4.,z);
			float chin=g(x,12.)*g(y+81.,6.)*front;
			float mou=edge(abs(lip-8.+.005*x*x)-4.+1.8*g(x,3.),2.)*edge(x-29.,4.)*front;
			float fuzz=max(mou,max(chin,jaw))*smoothstep(4.,8.,abs(lip)+max(0.,x-21.));
			base=mix(base,root,clamp(fuzz*(beard+noise*.10),0.,.97));
		}
		if(front>0.){
			float u=(x-32.)/15.6;
			float t=y+9.-(.6+.65*shape.y)*u;
			float arch=max(0.,1.-u*u);
			float brow=3.5+3.4*sin(clamp((x-14.)/44.,0.,1.)*2.52)-.12*max(0.,x-46.)+shape.z*1.6;
			float width=(4.1-.052*(x-15.))*smoothstep(9.,19.,x)*edge(x-54.,7.);
			float brows=edge(abs(y-brow)-width+noise*.86,aa+.42)*smoothstep(9.,14.,x)*edge(x-57.,3.);
			base=mix(base,root,brows*front*.85);
			// Single curved lid opening clips both iris and sclera.
			float open_eye=(1.-blink)*(1.-.37*damage);
			float upper=-1.+(5.5+.52*shape.x)*arch*open_eye;
			float lower=-1.-3.2*arch*open_eye;
			float aperture=edge(max(t-upper,lower-t),aa)*arch/max(.10,arch)*open_eye;
			float area=edge(abs(x-32.)-15.6,aa)*front;
			base*=1.-area*(.24*g(t-upper-2.7,1.1)+.14*g(t-lower+3.,1.4));
			float r=length(vec2(x-31.,t-1.));
			vec3 sclera=vec3(.58,.50,.44)*(.47+.44*smoothstep(0.,5.,upper-t));
			vec3 iris=mix(vec3(.091,.042,.016),vec3(.009,.005,.004),smoothstep(4.,5.8,r));
			iris*=.28+.72*smoothstep(2.,3.,r);
			vec3 eye=mix(sclera,iris,edge(r-5.85,aa));
			eye+=vec3(.68)*g(x-31.+sign(rest.x)*1.8,1.)*g(t-2.,1.);
			base=mix(base,eye,area*aperture);
			base=mix(base,dark*.36,area*edge(abs(t-upper)-.82,aa+.19)*.94);
			base=mix(base,dark,area*edge(abs(t-lower)-.37,aa+.22)*.42);
			float nose=y+46.1-.18*(x-9.);
			base=mix(base,dark*.38,front*spot(vec2(x-9.,nose),vec2(4.5,1.85)));
			float span=max(0.,1.-pow(x/27.,2.));
			float thick=span*(5.6+.95*g(x-7.,4.)-1.2*g(x,4.));
			float mouth=front*edge(x-28.,2.);
			base=mix(base,skin*vec3(.72,.57,.55),mouth*edge(abs(lip+.7)-thick,2.1)*.86);
			base=mix(base,dark,mouth*edge(abs(lip)-.68,aa+.34)*.94);
			float bruise=spot(vec2(x-38.,y+21.),vec2(28.,17.));
			base=mix(base,vec3(.118,.027,.049),.83*front*bruise*smoothstep(.03,.85,damage));
			float cut=spot(vec2(x-45.,y-12.-.16*(x-38.)-.8*sin(.64*x)),vec2(14.,1.9));
			base=mix(base,vec3(.17,.003,.002),cut*front*smoothstep(.38,.72,damage));
		}
	}
	ALBEDO=base;
	ROUGHNESS=.79;
	SPECULAR=gloss;
}
