import * as THREE from 'three';

// What metallic paint reflects: a made-up garage around the truck, painted pixel by
// pixel (no pictures to load), with warm lamps, a cyan neon strip, sunset windows
// and a dark floor. Like the garage picture, roughly.
//
// It's a "cube map": six small square pictures, one for each side of a cube
// around the truck. A shiny surface shows the part of the cube it "looks at".

const SIZE = 64;

// The color you'd see looking in direction (x, y, z), as r, g, b from 0 to 1.
// The camera stands level with the truck, so its sides mostly reflect what's just
// above and below eye height. Tall, thin lamp panels show up there as bright
// stripes that slide over the paint as the truck turns, like in a car showroom.
function garageColor(x: number, y: number, z: number): [number, number, number] {
  const horizontal = Math.hypot(x, z);
  // How high you look: -90 (floor) to 90 (ceiling) degrees.
  const elevation = Math.atan2(y, horizontal) * (180 / Math.PI);
  // Which way around you look: 0 to 360 degrees.
  const around = (Math.atan2(z, x) * (180 / Math.PI) + 360) % 360;
  const panel = around % 45 < 10;

  // The floor: lighter near the walls (it's a bit shiny, so the lamps show
  // in it faintly) and dark further down.
  if (elevation < 0) {
    const t = Math.min(1, -elevation / 25);
    if (panel && elevation > -10) return [0.45, 0.42, 0.38];
    return [0.18 - 0.15 * t, 0.2 - 0.16 * t, 0.26 - 0.2 * t];
  }

  // A thin cyan neon strip all around, just above the floor.
  if (elevation < 1) return [0.15, 0.55, 0.7];

  if (elevation < 40) {
    // Sunset windows on one side: orange at the bottom, pink at the top.
    if (around > 200 && around < 240 && elevation < 20) {
      const t = elevation / 20;
      return [1.0, 0.6 - 0.3 * t, 0.25 + 0.35 * t];
    }
    // Tall warm lamp panels, with the wall in between getting darker upwards.
    if (panel) return [1.0, 0.93, 0.82];
    const t = elevation / 40;
    return [0.2 - 0.14 * t, 0.22 - 0.15 * t, 0.3 - 0.2 * t];
  }

  // The ceiling, with a ring of warm lamps.
  if (Math.abs(elevation - 55) < 7 && around % 45 < 28) return [1.0, 0.88, 0.65];
  return [0.04, 0.05, 0.09];
}

// The direction of a pixel on one side of the cube (the standard order and
// orientation that graphics chips expect: +x, -x, +y, -y, +z, -z).
function direction(side: number, u: number, v: number): [number, number, number] {
  switch (side) {
    case 0:
      return [1, -v, -u];
    case 1:
      return [-1, -v, u];
    case 2:
      return [u, 1, v];
    case 3:
      return [u, -1, -v];
    case 4:
      return [u, -v, 1];
    default:
      return [-u, -v, -1];
  }
}

let cached: THREE.CubeTexture | null = null;

export function garageReflections(): THREE.CubeTexture {
  if (cached) return cached;
  const sides: THREE.DataTexture[] = [];
  for (let side = 0; side < 6; side++) {
    const data = new Uint8Array(SIZE * SIZE * 4);
    for (let row = 0; row < SIZE; row++) {
      for (let column = 0; column < SIZE; column++) {
        const u = ((column + 0.5) / SIZE) * 2 - 1;
        const v = ((row + 0.5) / SIZE) * 2 - 1;
        const [x, y, z] = direction(side, u, v);
        const length = Math.hypot(x, y, z);
        const [r, g, b] = garageColor(x / length, y / length, z / length);
        const i = (row * SIZE + column) * 4;
        data[i] = Math.round(r * 255);
        data[i + 1] = Math.round(g * 255);
        data[i + 2] = Math.round(b * 255);
        data[i + 3] = 255;
      }
    }
    sides.push(new THREE.DataTexture(data, SIZE, SIZE));
  }
  const cube = new THREE.CubeTexture(sides as unknown as HTMLImageElement[]);
  cube.colorSpace = THREE.SRGBColorSpace;
  cube.generateMipmaps = false;
  cube.minFilter = THREE.LinearFilter;
  cube.magFilter = THREE.LinearFilter;
  cube.needsUpdate = true;
  cached = cube;
  return cube;
}
