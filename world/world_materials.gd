class_name WorldMaterials
extends RefCounted
## 월드에서 같이 쓰는 절차적 텍스처와 재질. 텍스처는 한 번만 만들고 재질은 이름으로 캐시해서 공유한다.
## 외부 에셋 없이 노이즈와 셰이더만 쓴다.

const TEXTURE_SIZE: int = 256

## 땅. 월드 좌표(xz)로 찍어서 1m 타일 사이에 이음매가 없다. 큰 얼룩으로 풀밭과 흙을 섞는다.
const GROUND_SHADER_CODE: String = """
shader_type spatial;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 grass_dark : source_color = vec3(0.13, 0.17, 0.08);
uniform vec3 grass_light : source_color = vec3(0.33, 0.36, 0.17);
uniform vec3 dirt_dark : source_color = vec3(0.21, 0.17, 0.12);
uniform vec3 dirt_light : source_color = vec3(0.33, 0.27, 0.20);
uniform float detail_scale = 0.27;
uniform float patch_scale = 0.021;
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = wpos.xz;
	float fine = texture(noise_tex, p * detail_scale).r;
	float mid = texture(noise_tex, vec2(p.y, -p.x) * detail_scale * 0.23 + vec2(0.37, 0.11)).r;
	float patch = texture(noise_tex, p * patch_scale + vec2(0.63, 0.29)).r;
	float speck = texture(noise_tex, p * detail_scale * 4.7).r;
	vec3 grass = mix(grass_dark, grass_light, clamp(fine * 0.6 + mid * 0.7 - 0.15, 0.0, 1.0));
	vec3 dirt = mix(dirt_dark, dirt_light, clamp(fine * 0.5 + speck * 0.6 - 0.05, 0.0, 1.0));
	float k = smoothstep(0.50, 0.66, patch + (fine - 0.5) * 0.22 + (mid - 0.5) * 0.12);
	vec3 c = mix(grass, dirt, k);
	c *= 0.82 + 0.36 * speck;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
"""

## 벽, 천장, 도로, 마룻바닥. 면 방향에 맞춰 월드 좌표로 찍는다(상자 전용 3면 매핑).
## 벽에는 세로로 흘러내린 얼룩과 바닥 근처의 때가 생긴다.
const SURFACE_SHADER_CODE: String = """
shader_type spatial;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 base_color : source_color = vec3(0.6);
uniform vec3 stain_color : source_color = vec3(0.2);
uniform float tex_scale = 0.2;
uniform float streak_amount = 0.5;
uniform float grime_height = 1.0;
uniform float plank_width = 0.0;
uniform float surface_roughness = 0.95;
varying vec3 wpos;
varying vec3 wnrm;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec3 w = abs(wnrm);
	vec2 uv = w.y > 0.5 ? wpos.xz : (w.x > 0.5 ? wpos.zy : wpos.xy);
	float n = texture(noise_tex, uv * tex_scale).r;
	float fine = texture(noise_tex, uv * tex_scale * 5.3 + vec2(0.17, 0.59)).r;
	float big = texture(noise_tex, uv * tex_scale * 0.17 + vec2(0.31, 0.73)).r;
	vec3 c = base_color * (0.72 + 0.34 * n + 0.22 * fine);
	float stain = smoothstep(0.48, 0.8, big) * 0.4;
	if (w.y < 0.5) {
		float streak = texture(noise_tex, uv * vec2(tex_scale * 1.9, tex_scale * 0.09)).r;
		stain += smoothstep(0.58, 0.95, streak * 0.75 + big * 0.35) * streak_amount;
		stain += smoothstep(grime_height, 0.0, wpos.y) * (0.25 + 0.5 * n);
	}
	if (plank_width > 0.0) {
		float plank = wpos.x / plank_width;
		float id = fract(sin(floor(plank) * 12.9898) * 43758.5453);
		float f = fract(plank);
		float grain = texture(noise_tex, wpos.xz * vec2(2.6, 0.13) + vec2(id * 7.0, id * 3.0)).r;
		c *= 0.78 + 0.3 * id;
		c *= 0.8 + 0.4 * grain;
		c *= 0.45 + 0.55 * smoothstep(0.0, 0.03, f) * smoothstep(1.0, 0.97, f);
	}
	ALBEDO = mix(c, stain_color, clamp(stain, 0.0, 0.85));
	ROUGHNESS = surface_roughness;
	SPECULAR = 0.2;
}
"""

static var _noise_texture: NoiseTexture2D
static var _shade_texture: NoiseTexture2D
static var _ground_shader: Shader
static var _surface_shader: Shader
static var _cache: Dictionary[String, Material] = {}


## 0~1 회색 노이즈. 셰이더가 여러 배율로 다시 읽어서 쓴다.
static func get_noise_texture() -> NoiseTexture2D:
	if _noise_texture == null:
		_noise_texture = _make_noise_texture(7, null)
	return _noise_texture


## 밝은 회색~흰색 노이즈. StandardMaterial3D의 색에 곱해서 얼룩을 넣는 데 쓴다.
static func get_shade_texture() -> NoiseTexture2D:
	if _shade_texture == null:
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.74, 0.74, 0.74))
		ramp.set_color(1, Color(1.0, 1.0, 1.0))
		_shade_texture = _make_noise_texture(23, ramp)
	return _shade_texture


static func ground() -> Material:
	if _cache.has("ground"):
		return _cache["ground"]
	if _ground_shader == null:
		_ground_shader = Shader.new()
		_ground_shader.code = GROUND_SHADER_CODE
	var material := ShaderMaterial.new()
	material.shader = _ground_shader
	material.set_shader_parameter(&"noise_tex", get_noise_texture())
	_cache["ground"] = material
	return material


static func wall() -> Material:
	return _surface("wall", Color(0.60, 0.58, 0.52), Color(0.20, 0.18, 0.14), 0.21, 0.45, 0.8)


static func ceiling() -> Material:
	return _surface("ceiling", Color(0.30, 0.28, 0.26), Color(0.10, 0.09, 0.08), 0.25, 0.0, 0.0)


static func road() -> Material:
	return _surface("road", Color(0.21, 0.21, 0.215), Color(0.30, 0.28, 0.24), 0.35, 0.0, 0.0)


static func wood_floor() -> Material:
	return _surface(
		"wood_floor", Color(0.36, 0.25, 0.16), Color(0.12, 0.09, 0.06), 0.3, 0.0, 0.0, 0.22
	)


## 가구와 소품용. 색에 노이즈를 곱한 StandardMaterial3D. grain으로 축마다 무늬를 늘린다(나뭇결).
## 움직이는 물체(문)에도 무늬가 붙어 다니도록 로컬 좌표 3면 매핑을 쓴다.
static func solid(
	key: String,
	color: Color,
	roughness: float = 0.85,
	metallic: float = 0.0,
	grain: Vector3 = Vector3(1.5, 1.5, 1.5),
	use_vertex_color: bool = false
) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.albedo_texture = get_shade_texture()
	material.uv1_triplanar = true
	material.uv1_scale = grain
	material.roughness = roughness
	material.metallic = metallic
	material.vertex_color_use_as_albedo = use_vertex_color
	_cache[key] = material
	return material


## 나뭇결이 로컬 y축으로 흐르는 나무(문짝, 세로 판).
static func wood(key: String, color: Color) -> StandardMaterial3D:
	return solid(key, color, 0.8, 0.0, Vector3(5.0, 0.35, 5.0))


## 재질을 입힌 상자 메시 하나를 parent 아래에 붙인다. 장식용이라 충돌은 없다.
static func add_box(
	parent: Node3D, size: Vector3, at: Vector3, material: Material
) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	parent.add_child(instance)
	return instance


static func _surface(
	key: String,
	base: Color,
	stain: Color,
	tex_scale: float,
	streak: float,
	grime_height: float,
	plank_width: float = 0.0
) -> Material:
	if _cache.has(key):
		return _cache[key]
	if _surface_shader == null:
		_surface_shader = Shader.new()
		_surface_shader.code = SURFACE_SHADER_CODE
	var material := ShaderMaterial.new()
	material.shader = _surface_shader
	material.set_shader_parameter(&"noise_tex", get_noise_texture())
	material.set_shader_parameter(&"base_color", base)
	material.set_shader_parameter(&"stain_color", stain)
	material.set_shader_parameter(&"tex_scale", tex_scale)
	material.set_shader_parameter(&"streak_amount", streak)
	material.set_shader_parameter(&"grime_height", grime_height)
	material.set_shader_parameter(&"plank_width", plank_width)
	_cache[key] = material
	return material


static func _make_noise_texture(noise_seed: int, ramp: Gradient) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = noise_seed
	noise.frequency = 0.018
	noise.fractal_octaves = 5
	var texture := NoiseTexture2D.new()
	texture.width = TEXTURE_SIZE
	texture.height = TEXTURE_SIZE
	texture.seamless = true
	texture.generate_mipmaps = true
	texture.noise = noise
	texture.color_ramp = ramp
	return texture
