// Street models are straight. This lays them along the curved road: x stays the distance from the centre line, -z the distance along it.
uniform sampler2D curve : filter_nearest, repeat_disable; // x, z, yaw, height every 4 m, starting 40 m before the first stage

void bend(inout vec3 p, inout vec3 n) {
	float f = clamp((-p.z + 40.0) / 4.0, 0.0, float(textureSize(curve, 0).x) - 1.01);
	int i = int(f);
	vec4 c = mix(texelFetch(curve, ivec2(i, 0), 0), texelFetch(curve, ivec2(i + 1, 0), 0), f - float(i));
	float co = cos(c.z);
	float si = sin(c.z);
	p = vec3(c.x + co * p.x, p.y + c.w, c.y - si * p.x);
	n = vec3(co * n.x + si * n.z, n.y, -si * n.x + co * n.z);
}
