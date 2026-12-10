import * as THREE from 'three';

// The scene for the picture of your truck on the map: the truck seen from above at
// an angle, with soft light from the top and a cyan light from the side, like the
// glow of the ring it stands on. No background, so the map shows around it.
export function mapTruckScene(truckModel: THREE.Object3D) {
  const scene = new THREE.Scene();
  scene.add(new THREE.HemisphereLight(0xffffff, 0x445577, 2.0));
  const sun = new THREE.DirectionalLight(0xfff2e0, 2.6);
  sun.position.set(-4, 7, -5);
  scene.add(sun);
  const rim = new THREE.DirectionalLight(0x66e8ff, 1.2);
  rim.position.set(5, 3, 6);
  scene.add(rim);
  scene.add(truckModel);

  // Looking at the middle of the truck from the front left, high up and far away
  // (so it hardly looks distorted).
  const center = new THREE.Vector3(0, 1.4, -1.1);
  const camera = new THREE.PerspectiveCamera(22, 1, 0.1, 200);
  camera.position.copy(center).addScaledVector(new THREE.Vector3(-0.5, 0.95, -1).normalize(), 16.5);
  camera.lookAt(center);
  return { scene, camera };
}
