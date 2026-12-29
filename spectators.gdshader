shader_type spatial;
render_mode world_vertex_coords, diffuse_burley, specular_schlick_ggx;

uniform float show_time = 0.0;
uniform float reaction_time = 10.0;
uniform float intensity = 0.0;

// Instance data shared by every piece of one spectator: seat, shoulders, seed, part.
void vertex() {
    float angle = TAU * INSTANCE_CUSTOM.x;
    float shoulder = INSTANCE_CUSTOM.y * 5.0;
    float seed = INSTANCE_CUSTOM.z;
    float phase = seed * TAU;
    float part = floor(8.0 * INSTANCE_CUSTOM.w + 0.5);
    vec3 up = vec3(0.0, 1.0, 0.0);
    vec3 front = -vec3(cos(angle), 0.0, sin(angle));
    vec3 right = vec3(sin(angle), 0.0, -cos(angle));
    float tempo = 0.77 + 0.52 * fract(seed * 19.09);
    float t = show_time * tempo;
    float delay = 0.08 + 0.19 * seed + 0.08 * sin(angle * 4.0) + shoulder * 0.05;
    float age = reaction_time - delay;
    float response = intensity * smoothstep(0.0, 0.28, age)
        * (1.0 - smoothstep(0.52, 1.6 + intensity * 2.8 + seed, age));
    // Neighbours share a reaction threshold. Only a finish reaches every section.
    float section = floor(INSTANCE_CUSTOM.x * 22.0) + 23.0 * floor(shoulder);
    float threshold = fract(sin(section * 7.813 + floor((show_time-reaction_time)*3.0)) * 1743.2);
    response *= smoothstep(threshold * 0.84, threshold * 0.84 + 0.15, intensity);
    float restless = sin(t * 0.93 + phase) * 0.6 + sin(t * 2.17 + phase * 7.0) * 0.4;
    float gesture = smoothstep(0.54, 0.93, sin(phase * 11.0 + t * 0.82));
    float applause = step(0.39, fract(seed * 7.1));
    float clap = applause * max(gesture, response);
    float cheer = (1.0 - applause) * max(gesture * 0.83, response);
    float weight = smoothstep(shoulder - 0.54, shoulder + 0.13, VERTEX.y);
    if (part > 1.5) {
        weight = 1.0;
        float side = mod(part, 2.0) * 2.0 - 1.0;
        float lower = step(3.5, part);
        float pump = 0.5 + 0.5 * sin(t * 7.4 + phase + side);
        float lift = cheer * (side < 0.0 || seed > 0.6 ? 1.0 : 0.43);
        float arm = 0.26 + 0.18 * restless + 0.54 * clap + (1.98 + 0.41 * pump) * lift;
        float fore = 1.24 + 0.32 * sin(t * 2.6 + phase + side) + 1.04 * clap + 1.57 * lift;
        float close_hands = (0.32 + 0.32 * sin(t * 16.8 + phase)) * clap;
        vec3 upper_dir = front * sin(arm) - up * cos(arm);
        vec3 lower_dir = (front * sin(fore) - up * cos(fore)) * cos(close_hands)
            - side * right * sin(close_hands);
        vec3 dir = mix(upper_dir, lower_dir, lower);
        float depth = shoulder - VERTEX.y;
        // Transport the capsule cross section with its axis, including its normals.
        vec3 turn = cross(-up, dir);
        float denom = max(0.001, 1.0 - dir.y);
        vec3 offset = (VERTEX - MODEL_MATRIX[3].xyz) * vec3(1.0, 0.0, 1.0);
        VERTEX += up * depth + lower * 0.22 * upper_dir + (depth - lower * 0.22) * dir
            + cross(turn, offset) + cross(turn, cross(turn, offset)) / denom;
        NORMAL = normalize(NORMAL + cross(turn, NORMAL) + cross(turn, cross(turn, NORMAL)) / denom);
    }
    float rise = response * (0.13 + 0.12 * seed + 0.045 * sin(t * 8.7 + phase));
    VERTEX += weight * (up * (rise + 0.024 * sin(t * 3.9 + phase) + gesture * 0.055)
        + right * 0.062 * restless + front * (0.045 * sin(t * 1.85 + phase) + 0.06 * response));
}

void fragment() {
    ALBEDO = COLOR.rgb;
    ROUGHNESS = 0.88;
    EMISSION = COLOR.rgb * vec3(0.045, 0.055, 0.075);
}
