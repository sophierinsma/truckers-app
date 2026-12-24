#include <metal_stdlib>
#include <RealityKit/RealityKit.h>
using namespace metal;

// The lighting of three.js 0.162 (MeshStandardMaterial and MeshPhongMaterial), with the
// lights of the garage and of the map picture. RealityKit's own lighting is not used.
//
// The numbers that change per picture come in a small texture, "frame" (see FrameData):
//   0: lamp color, headlights on    1: light bar on, beacon, camera (0 garage, 1 map), dome glow
//   2: axle z (3), axle y           3: front z, spare wheel above y, ring outside from x, turntable z
//   4, 5: the headlights            6: the light bar     7: the beacon
//   8: the ring's radii             9: side stripes fade, flames

constant float RECIPROCAL_PI = 0.3183098861837907;

static float pow2(float x) { return x * x; }
static float3 fromHex(uint h) {
  float3 c = float3((h >> 16) & 255, (h >> 8) & 255, h & 255) / 255.0;
  return select(pow((c + 0.055) / 1.055, 2.4), c / 12.92, c <= 0.04045);
}
static float3 toLinear(float3 c) { return select(pow((c + 0.055) / 1.055, 2.4), c / 12.92, c <= 0.04045); }
static float3 toSRGB(float3 c) {
  c = saturate(c);
  return select(1.055 * pow(c, 1.0 / 2.4) - 0.055, c * 12.92, c <= 0.0031308);
}

struct Material {
  float3 diffuse;
  float3 specular;
  float roughness;   // standard only
  float shininess;   // phong only
  bool phong;
};

struct Point {
  float3 onTruck;    // in truck space: from the middle of the truck, also on a part that hangs on a mount
  float3x3 turn;     // truck to world, without the move: the turntable's turn and size
  float3 position;   // world
  float3 normal;     // world
  float3 view;       // world, towards the camera
  float4x4 toWorld;  // truck to world
  float4 lamp, state, axles, body;
  float3 headlights[2];
  float3 barLight, beaconLight;
  float2 sideFade;   // where the side stripes fade in, from the front
  float flameFront;  // the flames cover everything up to this far behind the front
};

static float3 schlick(float3 f0, float dotVH) {
  float f = exp2((-5.55473 * dotVH - 6.98316) * dotVH);
  return f0 * (1.0 - f) + f;
}

static float3 lit(thread const Material &m, thread const Point &p, float3 direction, float3 color) {
  float dotNL = saturate(dot(p.normal, direction));
  float3 halfway = normalize(direction + p.view);
  float dotNH = saturate(dot(p.normal, halfway));
  float dotVH = saturate(dot(p.view, halfway));
  float3 f = schlick(m.specular, dotVH);
  float3 specular;
  if (m.phong) {
    specular = f * 0.25 * RECIPROCAL_PI * (m.shininess * 0.5 + 1.0) * pow(dotNH, m.shininess);
  } else {
    float dotNV = saturate(dot(p.normal, p.view));
    float a2 = pow2(pow2(m.roughness));
    float gv = dotNL * sqrt(a2 + (1.0 - a2) * pow2(dotNV));
    float gl = dotNV * sqrt(a2 + (1.0 - a2) * pow2(dotNL));
    float v = 0.5 / max(gv + gl, 1e-6);
    float d = RECIPROCAL_PI * a2 / pow2(pow2(dotNH) * (a2 - 1.0) + 1.0);
    specular = f * v * d;
  }
  return dotNL * color * (m.diffuse * RECIPROCAL_PI + specular);
}

static float fallOff(float distance, float cutoff, float decay) {
  float w = saturate(1.0 - pow2(pow2(distance / cutoff)));
  return w * w / max(pow(distance, decay), 0.01);
}

static float3 spot(thread const Material &m, thread const Point &p, float3 at, float3 target,
                   float3 color, float cutoff, float angle, float penumbra, float decay) {
  float3 from = (p.toWorld * float4(at, 1)).xyz;
  float3 axis = normalize(from - (p.toWorld * float4(target, 1)).xyz);
  float3 to = from - p.position;
  float3 direction = normalize(to);
  float cone = smoothstep(cos(angle), cos(angle * (1.0 - penumbra)), dot(direction, axis));
  if (cone <= 0.0) return 0;
  return lit(m, p, direction, color * cone * fallOff(length(to), cutoff, decay));
}

static float3 allLights(thread const Material &m, thread const Point &p) {
  bool map = p.state.z > 0.5;
  float up = 0.5 * p.normal.y + 0.5;
  float3 sky = map ? mix(fromHex(0x445577), float3(1), up) * 2.0
                   : mix(fromHex(0x1a2238), fromHex(0xdde6ff), up) * 1.5;
  float3 sum = sky * m.diffuse * RECIPROCAL_PI;
  if (map) {
    sum += lit(m, p, normalize(float3(-4, 7, -5)), fromHex(0xfff2e0) * 2.6);
    sum += lit(m, p, normalize(float3(5, 3, 6)), fromHex(0x66e8ff) * 1.2);
  } else {
    sum += lit(m, p, normalize(float3(-3, 10, -6)), fromHex(0xffe2b8) * 2.4);
    sum += lit(m, p, normalize(float3(6, 4, 8)), fromHex(0x33e3fc) * 1.2);
  }
  if (p.lamp.w > 0.5) {
    for (int i = 0; i < 2; i++) {
      float3 at = p.headlights[i];
      sum += spot(m, p, at, float3(at.x, 0, at.z - 6), p.lamp.rgb * 40, 14, 0.45, 0.7, 1.5);
    }
  }
  if (p.state.x > 0.5) {
    sum += spot(m, p, p.barLight, float3(0, 0, -8), p.lamp.rgb * 60, 16, 0.6, 0.6, 1.5);
  }
  if (p.state.y > 0.0) {
    float3 to = (p.toWorld * float4(p.beaconLight, 1)).xyz - p.position;
    sum += lit(m, p, normalize(to), fromHex(0xff9a1a) * p.state.y * fallOff(length(to), 6, 2));
  }
  return sum;
}

// ----- What metallic paint and chrome reflect (garageReflections.ts) -----

static float smoothTo(float from, float to, float value) {
  float t = saturate((value - from) / (to - from));
  return t * t * (3.0 - 2.0 * t);
}

static float3 garageColor(float3 d) {
  float elevation = atan2(d.y, length(d.xz)) * (180.0 / M_PI_F);
  float around = fmod(atan2(d.z, d.x) * (180.0 / M_PI_F) + 360.0, 360.0);
  float band = exp(-pow2((elevation - 4.0) / 18.0));
  float3 c = float3(0.04, 0.05, 0.09) + float3(0.22, 0.24, 0.3) * band;
  float fromPanel = abs(fmod(around, 60.0) - 30.0) / 30.0;
  float panel = smoothTo(0.55, 0.2, fromPanel) * smoothTo(45, 25, abs(elevation - 10.0));
  c += float3(0.85, 0.78, 0.65) * panel;
  float sunset = smoothTo(30, 18, abs(around - 225.0)) * smoothTo(16, 6, abs(elevation - 10.0));
  c += float3(0.9, 0.45 - 0.01 * elevation, 0.2 + 0.02 * elevation) * sunset;
  return toLinear(min(c, 1.0));
}

static float3 reflection(thread const Point &p) {
  float3 r = reflect(-p.view, p.normal);
  return garageColor(normalize(float3(-r.x, r.yz)));  // three.js mirrors x for cube textures
}

// On an edge only a few pixels wide the normal jumps from pixel to pixel, and with it the
// mirror image and the highlight: the edge looks dotted. Where the surface bends that
// much, take the average over what the pixel covers.
static void mirrored(thread const Material &m, thread const Point &p, thread float3 &light, thread float3 &mirror) {
  float3 dx = dfdx(p.normal), dy = dfdy(p.normal);
  if (max(length_squared(dx), length_squared(dy)) < pow2(0.02)) {
    light = allLights(m, p);
    mirror = reflection(p);
    return;
  }
  const int n = 4;
  light = 0;
  mirror = 0;
  for (int i = 0; i < n; i++) {
    for (int j = 0; j < n; j++) {
      Point q = p;
      q.normal = normalize(p.normal + (dx * ((i + 0.5) / n - 0.5) + dy * ((j + 0.5) / n - 0.5)) * 1.5);
      light += allLights(m, q) / (n * n);
      mirror += reflection(q) / (n * n);
    }
  }
}

// ----- The patterns (livery.ts) -----


// The original calculates these random-looking numbers here. Rounding decides whether some
// become 0 or 1, so they differ between graphics chips. They come from a table instead,
// made in liveryTable (TruckMaterials.swift).
static float liveryHash(texture2d<half> table, float3 p) {
  int3 i = clamp(int3(p) + int3(3, 0, 8), int3(0), int3(15, 23, 15));
  return table.read(uint2(i.x + 16 * i.z, i.y)).r;
}
static float liveryNoise(texture2d<half> table, float3 x) {
  float3 i = floor(x);
  float3 f = fract(x);
  f = f * f * (3.0 - 2.0 * f);
  return mix(mix(mix(liveryHash(table, i), liveryHash(table, i + float3(1, 0, 0)), f.x),
                 mix(liveryHash(table, i + float3(0, 1, 0)), liveryHash(table, i + float3(1, 1, 0)), f.x), f.y),
             mix(mix(liveryHash(table, i + float3(0, 0, 1)), liveryHash(table, i + float3(1, 0, 1)), f.x),
                 mix(liveryHash(table, i + float3(0, 1, 1)), liveryHash(table, i + float3(1, 1, 1)), f.x), f.y), f.z);
}
static float liveryBand(float v, float a, float b) {
  return smoothstep(a - 0.015, a + 0.015, v) * (1.0 - smoothstep(b - 0.015, b + 0.015, v));
}
static float liveryMask(texture2d<half> table, float3 p, float pattern, float frontZ, float2 sideFade,
                        float flameFront) {
  if (pattern < 0.5) return 0.0;
  float fromFront = p.z - frontZ;
  if (pattern < 1.5) {
    float ax = abs(p.x);
    float racing = liveryBand(ax, 0.16, 0.4) * step(ax, 1.0);
    float sweep = p.y - 0.3 * fromFront;
    float side = (liveryBand(sweep, 1.0, 1.4) + liveryBand(sweep, 1.52, 1.6)) * step(1.05, ax)
        * smoothstep(sideFade.x, sideFade.y, fromFront);
    return max(racing, side);
  }
  if (pattern < 2.5) {
    float t = (p.y - 0.32 * fromFront) * 1.25 + 0.12 * sin(fromFront * 3.2);
    float row = floor(t);
    float edge = abs(fract(t) - 0.5) * 2.0;
    float reach = 1.3 + 1.3 * liveryHash(table, float3(row, 3.0, 7.0));
    // Between two rows a tongue is as short as nothing, which on a flat front shows as a line.
    float tongue = max(reach * pow(1.0 - edge, 1.6), flameFront);
    float flame = 1.0 - smoothstep(tongue - 0.03, tongue + 0.03, fromFront);
    return flame * (1.0 - smoothstep(2.7, 2.9, p.y));
  }
  float n = liveryNoise(table, p * 1.2) * 0.65 + liveryNoise(table, p * 3.0 + 5.0) * 0.35;
  return smoothstep(0.53, 0.56, n);
}

// ----- The materials -----

static Point pointOf(realitykit::surface_parameters params) {
  Point p;
  texture2d<half> frame = params.textures().custom();
  p.lamp = float4(frame.read(uint2(0, 0)));
  p.state = float4(frame.read(uint2(1, 0)));
  p.axles = float4(frame.read(uint2(2, 0)));
  p.body = float4(frame.read(uint2(3, 0)));
  p.headlights[0] = float3(frame.read(uint2(4, 0)).xyz);
  p.headlights[1] = float3(frame.read(uint2(5, 0)).xyz);
  p.barLight = float3(frame.read(uint2(6, 0)).xyz);
  p.beaconLight = float3(frame.read(uint2(7, 0)).xyz);
  p.sideFade = float2(frame.read(uint2(9, 0)).xy);
  p.flameFront = float(frame.read(uint2(9, 0)).z);
  p.position = params.geometry().world_position();
  p.normal = normalize(params.geometry().normal());
  p.view = normalize(params.geometry().view_direction());
  // Parts are only moved within the truck, never turned or scaled. So what turns and
  // scales them is the turntable, and the rest of their move is their place on the truck.
  float4x4 m = params.uniforms().model_to_world();
  p.turn = float3x3(m[0].xyz, m[1].xyz, m[2].xyz);
  float3 table = float3(0, 0, p.body.w);
  float3 place = (m[3].xyz - table) * p.turn / length_squared(m[0].xyz);
  p.onTruck = params.geometry().model_position() + place;
  p.toWorld = float4x4(m[0], m[1], m[2], float4(table, 1));
  return p;
}

// three.js makes surfaces rougher where the normal changes quickly from pixel to pixel.
static float roughnessOf(realitykit::surface_parameters params, thread const Point &p) {
  float4x4 w = p.toWorld, v = params.uniforms().model_to_view();
  float3 inModel = normalize(p.normal * float3x3(w[0].xyz, w[1].xyz, w[2].xyz));
  float3 n = normalize(float3x3(v[0].xyz, v[1].xyz, v[2].xyz) * inModel);
  float3 change = max(abs(dfdx(n)), abs(dfdy(n)));
  float r = max(float(params.material_constants().roughness_scale()), 0.0525);
  return min(r + max(max(change.x, change.y), change.z), 1.0);
}

static Material standard(float3 color, float metalness, float roughness) {
  return { color * (1.0 - metalness), mix(float3(0.04), color, metalness), roughness, 0, false };
}

// The color of a part: its own color times its picture (white when there is none).
static float3 colorOf(realitykit::surface_parameters params) {
  constexpr sampler linear(filter::linear, mip_filter::linear, address::repeat);
  float2 uv = params.geometry().uv0();
  float3 picture = float3(params.textures().base_color().sample(linear, float2(uv.x, 1.0 - uv.y)).rgb);
  return float3(params.material_constants().base_color_tint()) * picture;
}

static void show(realitykit::surface_parameters params, float3 linear) {
  params.surface().set_emissive_color(half3(toSRGB(linear)));
}

[[visible]] void truckStandard(realitykit::surface_parameters params) {
  Point p = pointOf(params);
  auto c = params.material_constants();
  Material m = standard(colorOf(params), c.metallic_scale(), roughnessOf(params, p));
  show(params, allLights(m, p) + float3(c.emissive_color()) * params.uniforms().custom_parameter().x);
}

[[visible]] void truckPaint(realitykit::surface_parameters params) {
  Point p = pointOf(params);
  auto c = params.material_constants();
  float4 livery = params.uniforms().custom_parameter();
  float amount = liveryMask(params.textures().base_color(), p.onTruck, livery.w, p.body.x, p.sideFade,
                            p.flameFront);
  float3 color = mix(float3(c.base_color_tint()), livery.rgb, amount);
  Material m = standard(color, 0.1, roughnessOf(params, p));
  show(params, allLights(m, p));
}

[[visible]] void truckMetallicPaint(realitykit::surface_parameters params) {
  Point p = pointOf(params);
  float3 paint = float3(params.material_constants().base_color_tint());
  float4 livery = params.uniforms().custom_parameter();
  float amount = liveryMask(params.textures().base_color(), p.onTruck, livery.w, p.body.x, p.sideFade,
                            p.flameFront);
  Material m = { mix(paint, livery.rgb, amount) * 0.45, mix(paint, float3(1), 0.35), 0, 70, true };
  float3 tint = mix(mix(paint, float3(1), 0.15), mix(livery.rgb, float3(1), 0.15), amount);
  float3 light, mirror;
  mirrored(m, p, light, mirror);
  show(params, light + mirror * tint * 0.8);
}

// Chrome and gold. The emissive color is used as the color of the highlights.
[[visible]] void truckChrome(realitykit::surface_parameters params) {
  Point p = pointOf(params);
  auto c = params.material_constants();
  Material m = { float3(c.base_color_tint()), float3(c.emissive_color()), 0, 90, true };
  float3 light, mirror;
  mirrored(m, p, light, mirror);
  show(params, light + mirror * 0.75);
}

// The tires, with a ring on the side. custom_parameter: line color, style.
[[visible]] void truckTire(realitykit::surface_parameters params) {
  Point p = pointOf(params);
  auto c = params.material_constants();
  float4 line = params.uniforms().custom_parameter();
  float3 at = p.onTruck;
  float2 ring = float2(params.textures().custom().read(uint2(8, 0)).xy);
  float3 toAxles = abs(at.z - p.axles.xyz);
  float r = length(float2(at.y - p.axles.w, min(toAxles.x, min(toAxles.y, toAxles.z))));
  float mask = smoothstep(ring.x - 0.01, ring.x + 0.01, r) * (1.0 - smoothstep(ring.y - 0.01, ring.y + 0.01, r));
  if (line.w < 0.5 || at.y > p.body.y) mask = 0.0;
  // On a truck with twin tires only the outer side of the outer one has a ring.
  float outwards = (p.normal * p.turn).x * sign(at.x);
  if (p.body.z > 0.0 && (abs(at.x) < p.body.z || outwards <= 0.0)) mask = 0.0;
  Material m = standard(mix(colorOf(params), line.rgb, mask), c.metallic_scale(), roughnessOf(params, p));
  show(params, allLights(m, p) + line.rgb * mask * step(2.5, line.w) * 1.5);
}

// One plain color, without light.
[[visible]] void truckFlat(realitykit::surface_parameters params) {
  show(params, float3(params.material_constants().base_color_tint()));
}

// The soft dark patch under the truck (truckShadow in garageScene.ts).
[[visible]] void truckShadow(realitykit::surface_parameters params) {
  float2 p = abs(params.geometry().uv0() - 0.5) * 2.0;
  float2 d = max(p - float2(0.45, 0.75), 0.0) / float2(0.55, 0.25);
  params.surface().set_emissive_color(half3(0));
  params.surface().set_opacity(half((1.0 - smoothstep(0.0, 1.0, length(d))) * 0.55));
}

// The amber dome of the beacon: a bit see-through, and it pulses.
[[visible]] void truckDome(realitykit::surface_parameters params) {
  Point p = pointOf(params);
  auto c = params.material_constants();
  Material m = standard(float3(c.base_color_tint()), 0, roughnessOf(params, p));
  show(params, allLights(m, p) + float3(c.emissive_color()) * p.state.w);
  params.surface().set_opacity(half(0.9));
}
