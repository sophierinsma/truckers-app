import * as THREE from 'three';

// What metallic paint reflects: a made-up garage around the truck, painted pixel by
// pixel (no pictures to load), with warm lamps, sunset windows and a dark floor.
// Like the garage picture, roughly.
//
// It's a "cube map": six small square pictures, one for each side of a cube
// around the truck. A shiny surface shows the part of the cube it "looks at".

const SIZE = 64;

// The color you'd see looking in direction (x, y, z), as r, g, b from 0 to 1.
// The camera stands level with the truck, so its sides mostly reflect what's just
// above and below eye height. Tall lamp panels show up there as bright stripes that
// slide over the paint as the truck turns, like in a car showroom. Everything has
// soft edges: on the truck's curved panels, sharp edges would break up into patches.
function garageColor(x: number, y: number, z: number): [number, number, number] {
  const horizontal = Math.hypot(x, z);
  // How high you look: -90 (floor) to 90 (ceiling) degrees.
  const elevation = Math.atan2(y, horizontal) * (180 / Math.PI);
  // Which way around you look: 0 to 360 degrees.
  const around = (Math.atan2(z, x) * (180 / Math.PI) + 360) % 360;

  // The walls and floor: a soft light band around eye height, darker up and down.
  const band = Math.exp(-(((elevation - 4) / 18) ** 2));
  let r = 0.04 + 0.22 * band;
  let g = 0.05 + 0.24 * band;
  let b = 0.09 + 0.3 * band;

  // Six tall warm lamp panels all around, brightest in the middle, soft at the edges.
  const fromPanel = Math.abs((around % 60) - 30) / 30; // 0 in a panel's middle, 1 between panels
  const panel = smooth(0.55, 0.2, fromPanel) * smooth(45, 25, Math.abs(elevation - 10));
  r += 0.85 * panel;
  g += 0.78 * panel;
  b += 0.65 * panel;

  // Sunset windows on one side: orange low, pink higher up.
  const sunset = smooth(30, 18, Math.abs(around - 225)) * smooth(16, 6, Math.abs(elevation - 10));
  r += 0.9 * sunset;
  g += (0.45 - 0.01 * elevation) * sunset;
  b += (0.2 + 0.02 * elevation) * sunset;

  return [Math.min(1, r), Math.min(1, g), Math.min(1, b)];
}

// 0 at `from`, 1 at `to`, smoothly in between (works both ways round).
function smooth(from: number, to: number, value: number): number {
  const t = Math.min(1, Math.max(0, (value - from) / (to - from)));
  return t * t * (3 - 2 * t);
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
