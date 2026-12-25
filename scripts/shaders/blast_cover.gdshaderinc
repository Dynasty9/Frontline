// The cover round a blast (BlastFlipbooks.Blast.set_cover): how much of its
// cloud shows at a point, `at` in metres from the burst. Each wall hides only
// what lies behind its own width and height, so dust passes its ends and top.
uniform int face_count = 0;
uniform vec4 faces[8]; // horizontal normal, distance and tangent midpoint
uniform vec4 limits[8]; // half span, bottom and top relative to burst

float past_cover(vec3 at) {
	float shown = 1.0;
	for (int i = 0; i < face_count; i++) {
		vec4 face = faces[i];
		float along = dot(at.xz, face.xy);
		if (along <= face.z) continue;
		float across = dot(at.xz, vec2(-face.y, face.x)) * face.z / max(along, 0.0001);
		float edge = limits[i].x - abs(across - face.w);
		float h = max(at.y, 0.05);
		float blocked = smoothstep(-0.12, 0.12, edge) * smoothstep(0.0, 0.18, along - face.z)
			* smoothstep(limits[i].y - 0.12, limits[i].y, h)
			* (1.0 - smoothstep(limits[i].z - 0.12, limits[i].z + 0.22, h));
		shown *= 1.0 - blocked;
	}
	return shown;
}
