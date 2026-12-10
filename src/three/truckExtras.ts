import * as THREE from 'three';

// Extra parts we add to the truck model ourselves: stripes (livery), accessories
// on the roof, and headlights with light beams.
//
// The positions are measured from the model (assets/models/trucky-tractor.glb): the
// front of the truck points to -z, the cab's sides are at x = +-1.31, its roof at
// about y = 3.5, and the headlights low in the bumper at z = -3.7.

export type Livery = 'none' | 'side' | 'double';
export type Accessory = 'horns' | 'beacon' | 'lightBar';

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

export function addExtras(root: THREE.Object3D, model: THREE.Object3D): TruckExtras {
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

  // ----- Accessories on the roof -----
  const chrome = new THREE.MeshStandardMaterial({ color: 0xdfe6ee, metalness: 0.9, roughness: 0.2 });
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
  base.position.set(0, ROOF + 0.04, -1.7);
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
  dome.position.set(0, ROOF + 0.08, -1.7);
  const beaconLight = new THREE.PointLight(0xff9a1a, 0, 6);
  beaconLight.position.set(0, ROOF + 0.25, -1.7);
  beacon.add(base, dome, beaconLight);

  // Light bar: a dark bar with a row of lamps, on the front of the roof.
  const lightBar = new THREE.Group();
  const bar = new THREE.Mesh(new THREE.BoxGeometry(1.7, 0.12, 0.16), darkPart);
  bar.position.set(0, ROOF + 0.08, -3.1);
  lightBar.add(bar);
  const barLampMaterial = new THREE.MeshStandardMaterial({ color: 0xffffff, emissive: 0xffffff });
  for (let i = 0; i < 6; i++) {
    const lamp = new THREE.Mesh(new THREE.BoxGeometry(0.2, 0.08, 0.02), barLampMaterial);
    lamp.position.set(-0.7 + i * 0.28, ROOF + 0.08, -3.19);
    lightBar.add(lamp);
  }

  const accessories = { horns, beacon, lightBar };
  for (const group of Object.values(accessories)) root.add(group);

  // ----- Headlights with light beams -----
  const headlightMaterial = (model.getObjectByName('light_emit') as THREE.Mesh | undefined)
    ?.material as THREE.MeshStandardMaterial | undefined;

  const beamMaterial = new THREE.ShaderMaterial({
    uniforms: { color: { value: new THREE.Color(0xffffff) } },
    // The beam is brightest at the lamp and fades out towards the end.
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
        gl_FragColor = vec4(color, 0.35 * vFade * vFade);
      }`,
    transparent: true,
    blending: THREE.AdditiveBlending,
    depthWrite: false,
    side: THREE.DoubleSide,
  });

  const beams = new THREE.Group();
  const BEAM_LENGTH = 6;
  for (const lamp of HEADLIGHTS) {
    // A cone with its point at the lamp, opening forward and slightly down.
    const cone = new THREE.Mesh(
      new THREE.ConeGeometry(1.1, BEAM_LENGTH, 32, 1, true),
      beamMaterial,
    );
    const holder = new THREE.Group();
    holder.position.copy(lamp);
    holder.rotation.x = 0.12; // aim a little bit down
    cone.rotation.x = Math.PI / 2; // point of the cone backwards, at the lamp
    cone.position.z = -BEAM_LENGTH / 2;
    holder.add(cone);
    beams.add(holder);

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
      beamMaterial.uniforms.color.value.set(lampColor);
      beams.traverse((child) => {
        if (child instanceof THREE.SpotLight) child.color.set(lampColor);
      });
      barLampMaterial.emissive.set(lampColor);
      barLampMaterial.emissiveIntensity = color ? 1.5 : 0.2;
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
