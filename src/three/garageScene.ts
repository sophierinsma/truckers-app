import * as THREE from 'three';
import { colors } from '../theme';

// The 3D garage the truck stands in: a dark room with a shiny floor,
// light panels on the ceiling and neon strips on the walls.
//
// Everything is made of simple shapes (no images), so it stays light for older phones.

const ROOM_SIZE = 40;
const ROOM_HEIGHT = 8;

export function buildGarage(scene: THREE.Scene) {
  scene.background = new THREE.Color(colors.background);
  // Fog makes things far away fade into the background color, which gives depth.
  scene.fog = new THREE.Fog(colors.background, 18, 40);

  // Light: soft from all sides, warm from the front, cyan from behind for a neon edge.
  scene.add(new THREE.HemisphereLight(0xdde6ff, 0x1a2238, 1.6));
  const front = new THREE.DirectionalLight(0xfff2e0, 2.4);
  front.position.set(-4, 8, -5);
  scene.add(front);
  const rim = new THREE.DirectionalLight(0x33e3fc, 1.0);
  rim.position.set(6, 5, 7);
  scene.add(rim);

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
  room.position.y = ROOM_HEIGHT / 2;
  scene.add(room);

  // Light panels on the ceiling: long bright strips, like in a workshop.
  const panelMaterial = new THREE.MeshBasicMaterial({ color: 0xe8f4ff });
  for (let i = -4; i <= 4; i++) {
    const panel = new THREE.Mesh(new THREE.BoxGeometry(0.3, 0.05, 6), panelMaterial);
    panel.position.set(i * 3, ROOM_HEIGHT - 0.05, i * -0.5);
    panel.rotation.y = Math.PI / 4;
    scene.add(panel);
  }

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

  // A glowing cyan ring on the floor around the truck.
  const ring = new THREE.Mesh(
    new THREE.RingGeometry(4.6, 4.85, 96),
    new THREE.MeshBasicMaterial({ color: colors.cyan, side: THREE.DoubleSide }),
  );
  ring.rotation.x = -Math.PI / 2;
  ring.position.y = 0.01;
  scene.add(ring);
}

// The camera: in front of the truck, a bit to the side, at about eye height,
// so you also see the light panels on the ceiling.
export function garageCamera(aspect: number): THREE.PerspectiveCamera {
  const camera = new THREE.PerspectiveCamera(42, aspect, 0.1, 100);
  camera.position.set(-10, 3.2, -10);
  camera.lookAt(0, 2.4, 0);
  return camera;
}
