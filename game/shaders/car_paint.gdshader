shader_type spatial;

uniform sampler2D base : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 paint : source_color;

void fragment() {
	vec3 original = texture(base,UV).rgb;
	// Conservar cristales, neumáticos y cromados de la única textura de Tripo.
	float lacquer = smoothstep(.48,.83,min(min(original.r,original.g),original.b));
	ALBEDO = original * mix(vec3(1.),paint,lacquer);
	ROUGHNESS = mix(.51,.29,lacquer);
	METALLIC = .17*lacquer;
}
