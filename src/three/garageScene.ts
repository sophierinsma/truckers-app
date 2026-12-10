import * as THREE from 'three';
import { colors } from '../theme';

// The 3D garage the truck stands in: a dark room with a shiny floor
// and neon strips on the walls.
//
// Everything is made of simple shapes (no images), so it stays light for older phones.

const ROOM_SIZE = 40;
const ROOM_HEIGHT = 8;

// With `photo`, there's a photo behind the 3D view: then we leave out the background,
// the walls and the floor, and only draw the lights, the ring and the truck.
export function buildGarage(scene: THREE.Scene, { photo = false } = {}) {
  if (!photo) {
    scene.background = new THREE.Color(colors.background);
    // Fog makes things far away fade into the background color, which gives depth.
    scene.fog = new THREE.Fog(colors.background, 18, 40);
  }

  // Light: soft from all sides, warm from the front, cyan from behind for a neon edge.
  scene.add(new THREE.HemisphereLight(0xdde6ff, 0x1a2238, 1.6));
  const front = new THREE.DirectionalLight(0xfff2e0, 2.4);
  front.position.set(-4, 8, -5);
  scene.add(front);
  const rim = new THREE.DirectionalLight(0x33e3fc, 1.0);
  rim.position.set(6, 5, 7);
  scene.add(rim);

  if (!photo) {
    // The floor: dark and a little shiny.
    const floor = new THREE.Mesh(
      new THREE.PlaneGeometry(ROOM_SIZE, ROOM_SIZE),
      new THREE.MeshStandardMaterial({ color: 0x10182b, roughness: 0.6, metalness: 0.1 }),
    );
    floor.rotation.x = -Math.PI / 2;
    scene.add(floor);

    // Walls and ceiling: a big box seen from the inside.
    const room = new THREE.Mesh(
      new THREE.BoxGeometry(ROOM_SIZE, ROOM_HEIGHT, ROOM_SIZE),
      new THREE.MeshStandardMaterial({ color: 0x0f1628, roughness: 0.9, side: THREE.BackSide }),
    );
    // Half a meter lower than the floor: if the bottom of the box were exactly at the
    // floor, the phone couldn't tell which is in front and you'd see dark blocks.
    room.position.y = ROOM_HEIGHT / 2 - 0.5;
    scene.add(room);

    // Neon strips low on the walls, in the app's cyan.
    const neon = new THREE.MeshBasicMaterial({ color: colors.cyan });
    const half = ROOM_SIZE / 2 - 0.05;
    for (const [x, z, rotation] of [
      [0, half, 0],
      [half, 0, Math.PI / 2],
    ] as const) {
      const strip = new THREE.Mesh(new THREE.BoxGeometry(ROOM_SIZE, 0.08, 0.05), neon);
      strip.position.set(x, 1.2, z);
      strip.rotation.y = rotation;
      scene.add(strip);
    }
  }

  // With a photo there's no 3D floor, so add a soft shadow under the truck,
  // otherwise it looks like it's floating.
  if (photo) {
    const shadow = new THREE.Mesh(
      new THREE.CircleGeometry(1, 48),
      new THREE.MeshBasicMaterial({ color: 0x000000, transparent: true, opacity: 0.45 }),
    );
    shadow.rotation.x = -Math.PI / 2;
    shadow.scale.set(1.8, 4.6, 1); // stretched along the truck's length
    shadow.position.set(0, 0.02, 0.7);
    scene.add(shadow);
  }

  // A glowing cyan ring on the floor around the truck.
  const ring = new THREE.Mesh(
    new THREE.RingGeometry(4.6, 4.85, 96),
    new THREE.MeshBasicMaterial({ color: colors.cyan, side: THREE.DoubleSide }),
  );
  ring.rotation.x = -Math.PI / 2;
  // A bit above the floor: if it's too close, the phone can't tell which one is
  // in front and the ring looks broken up.
  ring.position.y = 0.05;
  scene.add(ring);
}

// The camera: in front of the truck, a bit to the side, at about eye height.
export function garageCamera(aspect: number): THREE.PerspectiveCamera {
  const camera = new THREE.PerspectiveCamera(42, aspect, 0.5, 60);
  camera.position.set(-10, 3.2, -10);
  camera.lookAt(0, 2.4, 0);
  return camera;
}
