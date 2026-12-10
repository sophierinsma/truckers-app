import * as THREE from 'three';
import { garageReflections } from './garageReflections';

// The wheels: rims (the metal part) and tires (the rubber part), chosen in the garage.
//
// Measured from the model (assets/models/trucky-tractor.glb): the wheels turn around
// axles at height y = 0.64, at z = -1.83 (front), 1.38 and 2.92 (the two rear axles).
// A tire is 0.64 from the axle to the road, and the rim reaches to 0.38.
// There's also a spare wheel lying flat behind the cab; it gets the same rim and
// tire color, but no pattern on its side.

export type Rim = 'steel' | 'chrome' | 'black' | 'gold' | 'paint';
export type Tire = 'standard' | 'whitewall' | 'redLine' | 'neon';

export const RIMS: Rim[] = ['steel', 'chrome', 'black', 'gold', 'paint'];
export const TIRES: Tire[] = ['standard', 'whitewall', 'redLine', 'neon'];

// The colors of the rims and of the line on the tires, also used for the garage tiles.
export const RIM_COLORS: Record<Exclude<Rim, 'paint'>, string> = {
  steel: '#b8c0c8',
  chrome: '#e8edf3',
  black: '#1b1e24',
  gold: '#d9a93a',
};
export const TIRE_LINE_COLORS: Record<Tire, string> = {
  standard: '#141414',
  whitewall: '#eef0f2',
  redLine: '#e02a3c',
  neon: '#33e3fc',
};

// How the side of the tire is decorated: [style number for the shader, inner radius, outer radius].
const TIRE_RINGS: Record<Tire, [number, number, number]> = {
  standard: [0, 0, 0],
  whitewall: [1, 0.46, 0.55], // a wide white band
  redLine: [2, 0.53, 0.57], // a thin red line
  neon: [3, 0.52, 0.57], // a thin line that glows
};

export type Wheels = {
  setRims: (rim: Rim, paint: string) => void;
  setTires: (tire: Tire) => void;
};

export function addWheels(model: THREE.Object3D): Wheels {
  const rims = model.getObjectByName('wheels') as THREE.Mesh | undefined;
  const tires = model.getObjectByName('tyres') as THREE.Mesh | undefined;

  // ----- Rims -----
  // Steel, black and the cab color: the model's own material in another color.
  const plainRim = rims?.material as THREE.MeshStandardMaterial | undefined;
  // Chrome and gold mirror the garage, like the metallic paint.
  const shinyRim = new THREE.MeshPhongMaterial({
    shininess: 90,
    envMap: garageReflections(),
    combine: THREE.AddOperation,
    reflectivity: 0.75,
    flatShading: plainRim?.flatShading ?? false,
  });

  // ----- Tires -----
  const tireMaterial = tires?.material as THREE.MeshStandardMaterial | undefined;
  const ring = {
    tireStyle: { value: 0 },
    tireRing: { value: new THREE.Vector2(0, 0) },
    tireLineColor: { value: new THREE.Color(1, 1, 1) },
  };
  if (tireMaterial) {
    tireMaterial.onBeforeCompile = (shader) => {
      Object.assign(shader.uniforms, ring);
      // Pass each dot's place on the truck to the fragment shader.
      shader.vertexShader =
        'varying vec3 vTirePos;\n' +
        shader.vertexShader.replace(
          '#include <begin_vertex>',
          '#include <begin_vertex>\nvTirePos = position;',
        );
      shader.fragmentShader =
        `uniform float tireStyle;
        uniform vec2 tireRing;
        uniform vec3 tireLineColor;
        varying vec3 vTirePos;

        // 1 on the ring on the side of the tire, 0 elsewhere.
        float tireRingMask(vec3 p) {
          if (p.y > 1.3) return 0.0; // the spare wheel
          vec2 fromAxle = vec2(p.y - 0.64, 0.0);
          float front = abs(p.z + 1.83);
          float middle = abs(p.z - 1.38);
          float back = abs(p.z - 2.92);
          fromAxle.y = min(front, min(middle, back));
          float r = length(fromAxle);
          return smoothstep(tireRing.x - 0.01, tireRing.x + 0.01, r)
            * (1.0 - smoothstep(tireRing.y - 0.01, tireRing.y + 0.01, r));
        }
        ` +
        shader.fragmentShader
          .replace(
            '#include <color_fragment>',
            `#include <color_fragment>
            float tireLine = tireStyle > 0.5 ? tireRingMask(vTirePos) : 0.0;
            diffuseColor.rgb = mix(diffuseColor.rgb, tireLineColor, tireLine);`,
          )
          .replace(
            '#include <emissivemap_fragment>',
            // The neon line glows by itself, also in the dark.
            `#include <emissivemap_fragment>
            totalEmissiveRadiance += tireLineColor * tireLine * step(2.5, tireStyle) * 1.5;`,
          );
    };
    tireMaterial.customProgramCacheKey = () => 'tire-ring';
  }

  return {
    setRims: (rim, paint) => {
      if (!rims || !plainRim) return;
      if (rim === 'chrome' || rim === 'gold') {
        const color = new THREE.Color(RIM_COLORS[rim]);
        shinyRim.color.copy(color).multiplyScalar(rim === 'gold' ? 0.5 : 0.4);
        shinyRim.specular.copy(color);
        rims.material = shinyRim;
        return;
      }
      plainRim.color.set(rim === 'paint' ? paint : RIM_COLORS[rim]);
      plainRim.metalness = rim === 'black' ? 0.2 : 0.4;
      plainRim.roughness = rim === 'black' ? 0.35 : 0.45;
      rims.material = plainRim;
    },
    setTires: (tire) => {
      const [style, inner, outer] = TIRE_RINGS[tire];
      ring.tireStyle.value = style;
      ring.tireRing.value.set(inner, outer);
      ring.tireLineColor.value.set(TIRE_LINE_COLORS[tire]);
    },
  };
}
