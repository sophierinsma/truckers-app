import * as THREE from 'three';

// The livery: a pattern painted into the cab's paint, in a second color.
//
// The pattern is not a picture. The phone works it out for every dot of the cab,
// from where that dot is on the truck (x across, y up, z from front to back; the
// front of the cab is at z = -3.75, its sides at x = +-1.31). So it follows the
// shape of the cab, and also covers parts in the cab's color, like the roof spoiler.

export type Livery = 'none' | 'stripes' | 'flames' | 'blotches';

// The number the shader uses for each pattern.
const PATTERN_NUMBER: Record<Livery, number> = { none: 0, stripes: 1, flames: 2, blotches: 3 };

export function patternNumber(livery: Livery): number {
  return PATTERN_NUMBER[livery] ?? 0;
}

// The uniforms (values we can change without rebuilding the shader) of one paint.
export type LiveryUniforms = {
  liveryPattern: { value: number };
  liveryColor: { value: THREE.Color };
};

export function liveryUniforms(): LiveryUniforms {
  return {
    liveryPattern: { value: 0 },
    liveryColor: { value: new THREE.Color(1, 1, 1) },
  };
}

// Shader code: returns how much of the livery color a dot gets (0 = paint, 1 = livery).
const PATTERNS = /* glsl */ `
uniform float liveryPattern;
uniform vec3 liveryColor;
varying vec3 vLiveryPos;

// Smooth random-looking values, for the blotches.
float liveryHash(vec3 p) {
  p = fract(p * 0.3183099 + 0.1);
  p *= 17.0;
  return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float liveryNoise(vec3 x) {
  vec3 i = floor(x);
  vec3 f = fract(x);
  f = f * f * (3.0 - 2.0 * f);
  return mix(
    mix(mix(liveryHash(i), liveryHash(i + vec3(1.0, 0.0, 0.0)), f.x),
        mix(liveryHash(i + vec3(0.0, 1.0, 0.0)), liveryHash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
    mix(mix(liveryHash(i + vec3(0.0, 0.0, 1.0)), liveryHash(i + vec3(1.0, 0.0, 1.0)), f.x),
        mix(liveryHash(i + vec3(0.0, 1.0, 1.0)), liveryHash(i + vec3(1.0, 1.0, 1.0)), f.x), f.y),
    f.z);
}

// 1 between a and b, 0 outside, with slightly soft edges.
float liveryBand(float v, float a, float b) {
  return smoothstep(a - 0.015, a + 0.015, v) * (1.0 - smoothstep(b - 0.015, b + 0.015, v));
}

float liveryMask(vec3 p) {
  float fromFront = p.z + 3.75;

  // Stripes: two racing stripes over the front and the roof, and a sweep along
  // each side that rises towards the back, with a thin line above it.
  if (liveryPattern < 1.5) {
    float ax = abs(p.x);
    float racing = liveryBand(ax, 0.16, 0.4) * step(ax, 1.0);
    float sweep = p.y - 0.3 * fromFront;
    float side = (liveryBand(sweep, 1.0, 1.4) + liveryBand(sweep, 1.52, 1.6)) * step(1.05, ax);
    return max(racing, side);
  }

  // Flames: tongues of fire licking back from the front of the cab.
  if (liveryPattern < 2.5) {
    // Rows of tongues, one above the other. They rise and curl as they go back.
    float t = (p.y - 0.32 * fromFront) * 1.25 + 0.12 * sin(fromFront * 3.2);
    float row = floor(t);
    // How far from the middle of its tongue this dot is (0 = middle, 1 = edge).
    float edge = abs(fract(t) - 0.5) * 2.0;
    // Every tongue has its own length, and narrows to a sharp, curved point.
    float reach = 1.3 + 1.3 * liveryHash(vec3(row, 3.0, 7.0));
    float tongueLength = reach * pow(1.0 - edge, 1.6);
    float flame = 1.0 - smoothstep(tongueLength - 0.03, tongueLength + 0.03, fromFront);
    // Only on the body, not on the roof.
    return flame * (1.0 - smoothstep(2.7, 2.9, p.y));
  }

  // Blotches: big and small round patches, like camouflage.
  float n = liveryNoise(p * 1.2) * 0.65 + liveryNoise(p * 3.0 + 5.0) * 0.35;
  return smoothstep(0.53, 0.56, n);
}
`;

type Shader = Parameters<THREE.Material['onBeforeCompile']>[0];

// Add the livery to a paint material's shader. `extra` lets the caller add more of
// its own changes to the same shader (the metallic paint does).
export function addLivery(
  material: THREE.Material,
  uniforms: LiveryUniforms,
  extra?: (shader: Shader) => void,
) {
  material.onBeforeCompile = (shader) => {
    Object.assign(shader.uniforms, uniforms);
    // Pass each dot's place on the truck from the vertex shader to the fragment shader.
    shader.vertexShader =
      'varying vec3 vLiveryPos;\n' +
      shader.vertexShader.replace(
        '#include <begin_vertex>',
        '#include <begin_vertex>\nvLiveryPos = position;',
      );
    // Mix the livery color into the paint color, where the pattern says so.
    shader.fragmentShader =
      PATTERNS +
      shader.fragmentShader.replace(
        '#include <color_fragment>',
        `#include <color_fragment>
        float liveryAmount = liveryPattern > 0.5 ? liveryMask(vLiveryPos) : 0.0;
        diffuseColor.rgb = mix(diffuseColor.rgb, liveryColor, liveryAmount);`,
      );
    extra?.(shader);
  };
  // Tells three.js this shader is different from the same material without livery.
  material.customProgramCacheKey = () => (extra ? 'livery-metal' : 'livery');
}
