shader_type spatial;
render_mode cull_disabled;
uniform vec4 tone : source_color;
uniform vec2 injury;
varying vec3 rest_pos;
float patch_weight(vec2 coord, vec2 radius) {
    vec2 p = coord/radius;
    return exp(-dot(p,p));
}
void vertex() {
    rest_pos=VERTEX;
    float amount=mix(injury.x,injury.y,smoothstep(-.012,.012,VERTEX.x));
    vec2 cheek=vec2(abs(VERTEX.x)-.038,VERTEX.y+.022);
    float swelling=patch_weight(cheek,vec2(.024,.014))*smoothstep(.035,.076,-VERTEX.z);
    VERTEX+=NORMAL*(.010*swelling*smoothstep(.15,.95,amount));
}
void fragment() {
    float amount=mix(injury.x,injury.y,smoothstep(-.012,.012,rest_pos.x));
    vec2 q=vec2(abs(rest_pos.x)-.038,rest_pos.y);
    float front=smoothstep(.032,.070,-rest_pos.z);
    float bruise=patch_weight(q+vec2(.0,.021),vec2(.029,.020));
    float brow=patch_weight(q-vec2(.009,.009),vec2(.018,.012));
    float line=q.y-.011-.16*q.x-.0008*sin(640.0*q.x);
    float cut=patch_weight(vec2(q.x-.007,line),vec2(.014,.0019));
    vec3 base=mix(tone.rgb,vec3(.118,.027,.049),.83*front*bruise*smoothstep(.03,.85,amount));
    base=mix(base,vec3(.25,.023,.011),brow*amount*front);
    ALBEDO=mix(base,vec3(.17,.003,.002),cut*front*smoothstep(.38,.72,amount));
    ROUGHNESS=.62-.16*brow*amount;
}
