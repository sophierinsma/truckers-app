import * as THREE from 'three';

// The garage around the truck is a picture (assets/garage-background.jpg) behind the
// 3D view. Here we only add the lights and a soft shadow, and set up the camera so
// the truck stands exactly on the round platform in the picture.

// Facts about the picture, measured in its pixels.
const PHOTO = {
  width: 1672,
  height: 941,
  // How strongly the camera that "took" the picture zooms in (its focal length in
  // pixels). Worked out from the shape of the cyan ring on the platform.
  focal: 1450,
  // The camera was held level, at this height above the platform and this far away,
  // both measured in "platform radiuses".
  cameraHeight: 0.39,
  cameraDistance: 2.99,
};

// How big the platform is in the 3D world (the truck is about 8 long).
const PLATFORM_RADIUS = 6.5;

// The truck is drawn this much bigger than its model file, so it fills the platform.
export const TRUCK_SCALE = 1.15;

export function buildGarage(scene: THREE.Scene) {
  // Light: soft from all sides, warm from above (like the lamps in the picture)
  // and cyan from behind for a neon edge.
  scene.add(new THREE.HemisphereLight(0xdde6ff, 0x1a2238, 1.5));
  const top = new THREE.DirectionalLight(0xffe2b8, 2.4);
  top.position.set(-3, 10, -6);
  scene.add(top);
  const rim = new THREE.DirectionalLight(0x33e3fc, 1.2);
  rim.position.set(6, 4, 8);
  scene.add(rim);
}

// A soft dark patch under the truck, so it stands on the platform instead of
// floating in front of the picture. Add it to the turntable so it turns along.
export function truckShadow(): THREE.Mesh {
  const shadow = new THREE.Mesh(
    new THREE.PlaneGeometry(4.2, 10),
    new THREE.ShaderMaterial({
      transparent: true,
      depthWrite: false,
      vertexShader: `
        varying vec2 vUv;
        void main() {
          vUv = uv;
          gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
        }`,
      // Darkest in the middle, fading out towards the edges of a rounded rectangle.
      fragmentShader: `
        varying vec2 vUv;
        void main() {
          vec2 p = abs(vUv - 0.5) * 2.0;
          vec2 d = max(p - vec2(0.45, 0.75), 0.0) / vec2(0.55, 0.25);
          float a = 1.0 - smoothstep(0.0, 1.0, length(d));
          gl_FragColor = vec4(0.0, 0.0, 0.0, a * 0.55);
        }`,
    }),
  );
  shadow.rotation.x = -Math.PI / 2;
  // Just above the platform, so the phone doesn't mix it up with the truck's tyres.
  shadow.position.y = 0.02;
  return shadow;
}

// Where the picture goes in a view of this size: as small as possible while still
// covering the whole view, in the middle. Used for the picture itself and the camera.
export function photoCover(width: number, height: number) {
  const scale = Math.max(width / PHOTO.width, height / PHOTO.height);
  const fullWidth = PHOTO.width * scale;
  const fullHeight = PHOTO.height * scale;
  return {
    width: fullWidth,
    height: fullHeight,
    left: (width - fullWidth) / 2,
    top: (height - fullHeight) / 2,
  };
}

// The camera, placed where the picture's camera was. `width` and `height` are the
// size of the 3D view. The picture covers that view (see photoCover), so parts of
// it fall off the sides. We tell the camera about that same cut-out with setViewOffset.
export function garageCamera(width: number, height: number): THREE.PerspectiveCamera {
  const { width: fullWidth, height: fullHeight } = photoCover(width, height);

  const fov = THREE.MathUtils.radToDeg(2 * Math.atan(PHOTO.height / 2 / PHOTO.focal));
  const camera = new THREE.PerspectiveCamera(fov, fullWidth / fullHeight, 0.5, 60);
  camera.setViewOffset(
    fullWidth,
    fullHeight,
    (fullWidth - width) / 2,
    (fullHeight - height) / 2,
    width,
    height,
  );

  // In front of the truck (it faces -z), level, looking at the platform.
  const eye = PHOTO.cameraHeight * PLATFORM_RADIUS;
  camera.position.set(0, eye, -PHOTO.cameraDistance * PLATFORM_RADIUS);
  camera.lookAt(0, eye, 0);
  return camera;
}
