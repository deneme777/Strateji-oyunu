shader_type canvas_item;

uniform sampler2D id_map : filter_nearest, repeat_disable;
uniform sampler2D palette : filter_nearest, repeat_disable;
uniform sampler2D state_map : filter_nearest, repeat_disable;
uniform sampler2D terr_palette : filter_nearest, repeat_disable;
uniform sampler2D occ_map : filter_nearest, repeat_disable;
uniform sampler2D relief_map : filter_linear_mipmap, repeat_disable;

uniform vec2 map_size = vec2(3492.0, 2870.0);
uniform float pal_w = 512.0;
uniform float zoom = 0.4;
uniform float sel_prov = 0.0;
uniform float sel_state = -1.0;
uniform float terrain_mix = 0.0;
uniform float prov_border = 0.0;
uniform float state_a = 1.0;
uniform float relief_strength = 0.85;
uniform float political_sat = 0.58;
uniform vec4 sea_color = vec4(0.18, 0.30, 0.40, 1.0);

float get_id(vec2 uv) {
	vec4 c = texture(id_map, uv);
	return floor(c.r * 255.0 + 0.5) + floor(c.g * 255.0 + 0.5) * 256.0;
}

vec4 pal(sampler2D t, float id) {
	int i = int(id + 0.5);
	return texelFetch(t, ivec2(i % 1024, i / 1024), 0);
}

float state_of(float id) {
	vec4 s = pal(state_map, id);
	return floor(s.r * 255.0 + 0.5) + floor(s.g * 255.0 + 0.5) * 256.0;
}

void check_edge(float id, float sid, vec2 uv, inout float pb, inout float sb, inout float cb) {
	float nid = get_id(uv);
	if (nid != id) {
		if (nid < 0.5) {
			sb = 1.0;
			cb = 1.0;
		} else {
			pb = 1.0;
			if (abs(pal(state_map, nid).b - pal(state_map, id).b) > 0.001) {
				cb = 1.0;
			}
			if (state_of(nid) != sid) {
				sb = 1.0;
			}
		}
	}
}

vec3 desaturate(vec3 c, float sat) {
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	return mix(vec3(l), c, sat);
}

void fragment() {
	float id = get_id(UV);
	vec2 px = 1.0 / map_size;
	vec4 rel = texture(relief_map, UV);

	if (id < 0.5) {
		// HOI4 tarzi derin okyanus + kiylarda sig turkuaz raf
		float bathy = rel.r;
		vec3 deep_sea = vec3(0.13, 0.22, 0.31);
		vec3 mid_sea = vec3(0.19, 0.31, 0.42);
		vec3 shelf_sea = vec3(0.31, 0.47, 0.56);
		vec3 sc = mix(deep_sea, mid_sea, smoothstep(0.05, 0.48, bathy));
		sc = mix(sc, shelf_sea, smoothstep(0.45, 0.92, bathy));
		// Kiyi kopugu (sadece sig kiyi piksellerinde komsu kontrolu - mobil GPU optimizasyonu)
		if (bathy > 0.58) {
			float w = max(1.0, 1.3 / max(zoom, 0.12));
			float land_nb = step(0.5, get_id(UV + vec2(w, 0.0) * px))
				+ step(0.5, get_id(UV + vec2(-w, 0.0) * px))
				+ step(0.5, get_id(UV + vec2(0.0, w) * px))
				+ step(0.5, get_id(UV + vec2(0.0, -w) * px));
			if (land_nb > 0.0) {
				sc = mix(sc, vec3(0.46, 0.61, 0.68), 0.35);
			}
		}
		COLOR = vec4(sc, 1.0);
	} else {
		vec3 base = pal(palette, id).rgb;
		vec3 tcol = pal(terr_palette, id).rgb;
		vec4 occ = pal(occ_map, id);

		// Uzaktan soluk HOI4 siyasi renkleri
		vec3 pcol = desaturate(base, political_sat);
		// Cok parlak tonlari hafif yumusat
		pcol = mix(pcol, vec3(0.34, 0.35, 0.33), 0.10);

		vec3 mtcol = desaturate(tcol, 0.72);
		vec3 col = mix(pcol, mtcol, terrain_mix);

		// Isgal bolgeleri: daha da soluk renk + klasik HOI4 capraz isgal cizgileri
		if (occ.a > 0.5) {
			col = desaturate(col, 0.46);
			col = mix(col, vec3(0.42, 0.42, 0.40), 0.18);
			vec2 mpos = UV * map_size;
			float stride = clamp(11.0 / max(zoom, 0.25), 10.0, 28.0);
			float stripe = step(0.56, fract((mpos.x + mpos.y) / stride));
			vec3 orig_col = desaturate(occ.rgb, 0.52) * 0.78;
			col = mix(col, orig_col, stripe * 0.52);
		}

		// 3D Kabartma / Normal Harita Isiklandirmasi
		float h = rel.r;
		vec2 nxy = (rel.gb * 2.0 - 1.0) * relief_strength;
		float nz = sqrt(max(0.05, 1.0 - min(0.95, dot(nxy, nxy))));
		vec3 nrm = normalize(vec3(nxy.x, nxy.y, nz));
		vec3 ldir = normalize(vec3(-0.56, -0.52, 0.65));
		float diff = clamp(dot(nrm, ldir), 0.0, 1.0);
		float ao = rel.a;
		float shade = mix(1.0, (0.52 + 0.70 * diff) * mix(1.0, ao, 0.85), clamp(relief_strength * 0.9, 0.0, 1.0));
		col *= shade;

		// Yuksek dag siralarinda hafif kayalik / sirt vurgusu (yakinlastirinca belirgin)
		float mtn_rock = smoothstep(0.62, 0.92, h) * clamp((zoom - 0.28) / 0.55, 0.25, 0.75) * 0.28;
		vec3 rock_col = vec3(0.62, 0.60, 0.56) * (0.60 + 0.58 * diff);
		col = mix(col, rock_col, mtn_rock);

		// Sinir cizgileri
		float w = max(1.0, 1.1 / max(zoom, 0.12));
		float sid = state_of(id);
		float pb = 0.0;
		float sb = 0.0;
		float cb = 0.0;
		check_edge(id, sid, UV + vec2(w, 0.0) * px, pb, sb, cb);
		check_edge(id, sid, UV + vec2(-w, 0.0) * px, pb, sb, cb);
		check_edge(id, sid, UV + vec2(0.0, w) * px, pb, sb, cb);
		check_edge(id, sid, UV + vec2(0.0, -w) * px, pb, sb, cb);

		col = mix(col, vec3(0.10, 0.10, 0.12), pb * prov_border * 0.48);
		col = mix(col, vec3(0.05, 0.05, 0.06), sb * mix(state_a, 1.0, cb) * 0.82);
		// Kiyi ic kenarina ince koyu kabartma cizgisi
		col = mix(col, vec3(0.08, 0.09, 0.10), cb * 0.35);

		// Secim vurgusu
		if (abs(id - sel_prov) < 0.5) {
			col = mix(col, vec3(1.0, 0.94, 0.52), 0.38);
		} else if (sel_state >= 0.0 && abs(sid - sel_state) < 0.5) {
			col = mix(col, vec3(1.0, 0.98, 0.90), 0.12);
		}

		COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
	}
}
