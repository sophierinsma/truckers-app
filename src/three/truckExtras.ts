import * as THREE from 'three';
import { garageReflections } from './garageReflections';

// Extra parts we add to the truck model ourselves: stripes (livery), accessories
// (on the roof, behind the cab and in front of it), and headlights with light beams.
//
// The positions are measured from the model (assets/models/trucky-tractor.glb): the
// front of the truck points to -z, the cab's sides are at x = +-1.31, its roof at
// about y = 3.5, and the headlights low in the bumper at z = -3.7.

export type Livery = 'none' | 'side' | 'double';
export type Accessory =
  | 'horns'
  | 'beacon'
  | 'lightBar'
  | 'sunVisor'
  | 'exhausts'
  | 'bullBar'
  | 'spoiler';

export type TruckExtras = {
  setLivery: (livery: Livery, color: string) => void;
  setAccessories: (accessories: Accessory[]) => void;
  // null = lights off
  setLights: (color: string | null) => void;
  // Called every frame, for things that move (the beacon light pulses).
  animate: (time: number) => void;
};

// Where the stripes go on both sides of the cab: how far out (x), how high (y),
// and from front to back (z1 to z2).
const STRIPES = { x: 1.33, y: 1.95, z1: -2.85, z2: -1.15 };

// Accessories stand on the roof.
const ROOF = 3.5;

const HEADLIGHTS = [
  new THREE.Vector3(1.0, 0.82, -3.72),
  new THREE.Vector3(-1.0, 0.82, -3.72),
];

// The beams of light: a cone that is brightest at the lamp and fades out towards the end.
function beamMaterial(strength: number) {
  return new THREE.ShaderMaterial({
    uniforms: { color: { value: new THREE.Color(0xffffff) } },
    vertexShader: `
      varying float vFade;
      void main() {
        vFade = uv.y;
        gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
      }`,
    fragmentShader: `
      uniform vec3 color;
      varying float vFade;
      void main() {
        gl_FragColor = vec4(color, ${strength.toFixed(2)} * vFade * vFade);
      }`,
    transparent: true,
    blending: THREE.AdditiveBlending,
    depthWrite: false,
    side: THREE.DoubleSide,
  });
}

// A cone of light from `from`, `length` long, opening forward (-z). A negative `tilt` aims it down.
function beam(material: THREE.Material, from: THREE.Vector3, radius: number, length: number, tilt: number) {
  const cone = new THREE.Mesh(new THREE.ConeGeometry(radius, length, 32, 1, true), material);
  cone.rotation.x = Math.PI / 2; // point of the cone backwards, at the lamp
  cone.position.z = -length / 2;
  const holder = new THREE.Group();
  holder.position.copy(from);
  holder.rotation.x = tilt;
  holder.add(cone);
  return holder;
}

// `paint` is the cab's paint, for parts that get the same color as the cab (the spoiler).
export function addExtras(
  root: THREE.Object3D,
  model: THREE.Object3D,
  paint: THREE.Material | null,
): TruckExtras {
  // ----- Livery: stripes on both sides of the cab -----
  const stripeMaterial = new THREE.MeshStandardMaterial({ roughness: 0.4, metalness: 0.2 });
  const stripes = { side: new THREE.Group(), double: new THREE.Group() };
  const length = STRIPES.z2 - STRIPES.z1;
  const z = (STRIPES.z1 + STRIPES.z2) / 2;
  for (const side of [1, -1]) {
    // One wide stripe...
    const wide = new THREE.Mesh(new THREE.BoxGeometry(0.02, 0.32, length), stripeMaterial);
    wide.position.set(side * STRIPES.x, STRIPES.y, z);
    stripes.side.add(wide);
    // ...or two thin ones.
    for (const y of [STRIPES.y - 0.15, STRIPES.y + 0.15]) {
      const thin = new THREE.Mesh(new THREE.BoxGeometry(0.02, 0.13, length), stripeMaterial);
      thin.position.set(side * STRIPES.x, y, z);
      stripes.double.add(thin);
    }
  }
  root.add(stripes.side, stripes.double);

  // ----- Accessories -----
  // Chrome mirrors the garage around it (the same reflections as the metallic paint).
  const chrome = new THREE.MeshPhongMaterial({
    color: 0x6b727c,
    specular: 0xffffff,
    shininess: 90,
    envMap: garageReflections(),
    combine: THREE.AddOperation,
    reflectivity: 0.75,
  });
  const darkPart = new THREE.MeshStandardMaterial({ color: 0x1c2333, roughness: 0.6 });

  // Air horns: two chrome trumpets, pointing forward.
  const horns = new THREE.Group();
  for (const x of [0.32, -0.32]) {
    const tube = new THREE.Mesh(new THREE.CylinderGeometry(0.07, 0.07, 0.6, 16), chrome);
    tube.rotation.x = Math.PI / 2;
    tube.position.set(x, ROOF + 0.13, -2.4);
    const bell = new THREE.Mesh(new THREE.CylinderGeometry(0.07, 0.17, 0.26, 16, 1, true), chrome);
    bell.rotation.x = -Math.PI / 2;
    bell.position.set(x, ROOF + 0.13, -2.82);
    horns.add(tube, bell);
  }

  // Beacon light: an amber dome that pulses.
  const beacon = new THREE.Group();
  const base = new THREE.Mesh(new THREE.CylinderGeometry(0.16, 0.18, 0.08, 20), darkPart);
  base.position.set(0, ROOF + 0.04, -1.95);
  const domeMaterial = new THREE.MeshStandardMaterial({
    color: 0xffa62b,
    emissive: 0xff9a1a,
    emissiveIntensity: 1,
    transparent: true,
    opacity: 0.9,
  });
  const dome = new THREE.Mesh(
    new THREE.SphereGeometry(0.15, 20, 12, 0, Math.PI * 2, 0, Math.PI / 2),
    domeMaterial,
  );
  dome.position.set(0, ROOF + 0.08, -1.95);
  const beaconLight = new THREE.PointLight(0xff9a1a, 0, 6);
  beaconLight.position.set(0, ROOF + 0.25, -1.95);
  beacon.add(base, dome, beaconLight);

  // Light bar: a dark bar with a row of lamps on the front of the roof. It shines
  // forward, in the color of the headlights (white when the headlights are off).
  const lightBar = new THREE.Group();
  const bar = new THREE.Mesh(new THREE.BoxGeometry(1.7, 0.12, 0.16), darkPart);
  bar.position.set(0, ROOF + 0.08, -3.1);
  lightBar.add(bar);
  const barLampMaterial = new THREE.MeshBasicMaterial({ color: 0xffffff });
  // A soft glow around each lamp, so you can see it's on.
  const glowMaterial = beamMaterial(0.9);
  for (let i = 0; i < 6; i++) {
    const lamp = new THREE.Mesh(new THREE.BoxGeometry(0.2, 0.08, 0.02), barLampMaterial);
    lamp.position.set(-0.7 + i * 0.28, ROOF + 0.08, -3.19);
    const glow = beam(glowMaterial, new THREE.Vector3(lamp.position.x, ROOF + 0.08, -3.2), 0.22, 0.35, 0);
    lightBar.add(lamp, glow);
  }
  const barBeamMaterial = beamMaterial(0.18);
  const barStart = new THREE.Vector3(0, ROOF + 0.08, -3.22);
  // One wide beam for the whole bar, aimed down at the floor in front of the truck.
  lightBar.add(beam(barBeamMaterial, barStart, 1.4, 7, -0.32));
  const barSpot = new THREE.SpotLight(0xffffff, 60, 16, 0.6, 0.6, 1.5);
  barSpot.position.copy(barStart);
  barSpot.target.position.set(0, 0, -8);
  lightBar.add(barSpot, barSpot.target);

  // Sun visor: a dark shade over the windscreen.
  const sunVisor = new THREE.Group();
  const glossBlack = new THREE.MeshStandardMaterial({ color: 0x0d1016, metalness: 0.3, roughness: 0.3 });
  const visor = new THREE.Mesh(new THREE.BoxGeometry(2.5, 0.05, 0.5), glossBlack);
  visor.position.set(0, 3.33, -3.28);
  visor.rotation.x = -0.25; // the front edge a bit lower
  sunVisor.add(visor);

  // Exhaust stacks: two tall chrome pipes behind the cab.
  const exhausts = new THREE.Group();
  for (const side of [1, -1]) {
    const pipe = new THREE.Mesh(new THREE.CylinderGeometry(0.11, 0.11, 2.9, 16), chrome);
    pipe.position.set(side * 1.12, 2.45, -0.88);
    // A heat shield around the lower part, like on real trucks.
    const shield = new THREE.Mesh(new THREE.CylinderGeometry(0.15, 0.15, 1.0, 16), darkPart);
    shield.position.set(side * 1.12, 2.0, -0.88);
    // The top is cut at an angle, pointing backwards.
    const tip = new THREE.Mesh(new THREE.CylinderGeometry(0.11, 0.11, 0.3, 16, 1, true), chrome);
    tip.position.set(side * 1.12, 3.98, -0.83);
    tip.rotation.x = -0.4;
    exhausts.add(pipe, shield, tip);
  }

  // Bull bar: a chrome tube frame in front of the bumper.
  const bullBar = new THREE.Group();
  const tube = (length: number) => new THREE.Mesh(new THREE.CylinderGeometry(0.05, 0.05, length, 12), chrome);
  for (const y of [0.55, 1.3]) {
    const across = tube(2.3);
    across.rotation.z = Math.PI / 2;
    across.position.set(0, y, -3.95);
    bullBar.add(across);
  }
  for (const x of [-1.1, -0.4, 0.4, 1.1]) {
    const upright = tube(0.95);
    upright.position.set(x, 0.92, -3.95);
    bullBar.add(upright);
  }

  // Roof spoiler: a wind deflector on the back of the roof, in the cab's color.
  const spoiler = new THREE.Group();
  const spoilerShape = new THREE.Shape();
  // The side view of the spoiler (z backwards, y up): low at the front, high at the back.
  spoilerShape.moveTo(-2.35, 0);
  spoilerShape.lineTo(-1.15, 0);
  spoilerShape.lineTo(-1.15, 0.62);
  spoilerShape.quadraticCurveTo(-1.6, 0.6, -2.35, 0);
  const spoilerGeometry = new THREE.ExtrudeGeometry(spoilerShape, { depth: 2.2, bevelEnabled: false });
  // The shape is drawn in x/y and pushed out along z. Turn it a quarter, so the shape
  // runs along the truck (x becomes z) and its width goes across the roof.
  spoilerGeometry.rotateY(-Math.PI / 2);
  spoilerGeometry.translate(1.1, ROOF - 0.1, 0);
  const spoilerMesh = new THREE.Mesh(
    spoilerGeometry,
    paint ?? new THREE.MeshStandardMaterial({ color: 0x888888 }),
  );
  spoiler.add(spoilerMesh);

  const accessories = { horns, beacon, lightBar, sunVisor, exhausts, bullBar, spoiler };
  for (const group of Object.values(accessories)) root.add(group);

  // ----- Headlights with light beams -----
  const headlightMaterial = (model.getObjectByName('light_emit') as THREE.Mesh | undefined)
    ?.material as THREE.MeshStandardMaterial | undefined;

  const headBeamMaterial = beamMaterial(0.35);
  const beams = new THREE.Group();
  for (const lamp of HEADLIGHTS) {
    beams.add(beam(headBeamMaterial, lamp, 1.1, 6, -0.12));

    // A real light, so the floor in front of the truck gets lit in the same color.
    const spot = new THREE.SpotLight(0xffffff, 40, 14, 0.45, 0.7, 1.5);
    spot.position.copy(lamp);
    spot.target.position.set(lamp.x, 0, lamp.z - 6);
    beams.add(spot, spot.target);
  }
  root.add(beams);

  return {
    setLivery: (livery, color) => {
      stripeMaterial.color.set(color);
      stripes.side.visible = livery === 'side';
      stripes.double.visible = livery === 'double';
    },
    setAccessories: (chosen) => {
      for (const [name, group] of Object.entries(accessories)) {
        group.visible = chosen.includes(name as Accessory);
      }
    },
    setLights: (color) => {
      beams.visible = color !== null;
      const lampColor = color ?? '#ffffff';
      headBeamMaterial.uniforms.color.value.set(lampColor);
      beams.traverse((child) => {
        if (child instanceof THREE.SpotLight) child.color.set(lampColor);
      });
      // The light bar is always on, in the same color as the headlights.
      for (const material of [glowMaterial, barBeamMaterial]) material.uniforms.color.value.set(lampColor);
      barLampMaterial.color.set(lampColor);
      barSpot.color.set(lampColor);
      if (headlightMaterial) {
        headlightMaterial.emissive.set(lampColor);
        headlightMaterial.emissiveIntensity = color ? 2 : 0;
      }
    },
    animate: (time) => {
      // Pulse about once per second.
      const pulse = (Math.sin(time * 6) + 1) / 2;
      domeMaterial.emissiveIntensity = 0.4 + pulse * 1.6;
      beaconLight.intensity = pulse * 4;
    },
  };
}
