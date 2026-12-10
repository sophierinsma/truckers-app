import * as THREE from 'three';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';
import { garageReflections } from './garageReflections';
import { Accessory, addExtras, Livery, TruckExtras } from './truckExtras';
import { truckModelBase64 } from './truckModel';

// The parts of the truck whose color you can change.
// The truck with everything you can change in the garage.
export type PaintableTruck = TruckExtras & {
  model: THREE.Object3D;
  // `metallic`: shiny metallic paint (for rare colors) instead of normal paint.
  setCabPaint: (color: string, metallic: boolean) => void;
  setTrailerPaint: (color: string, metallic: boolean) => void;
};

// One paintable part of the truck (for example the cab), with two kinds of paint:
// - normal paint: the model's own material, a bit matte
// - metallic paint: a shiny material that reflects the garage around it
//   (see garageReflections.ts), so light slides over it as the truck turns
type PaintSlot = {
  normal: THREE.MeshStandardMaterial;
  metal: THREE.MeshPhongMaterial;
  tint: { value: THREE.Color };
  meshes: THREE.Mesh[];
};

function paintSlot(root: THREE.Object3D, normal: THREE.MeshStandardMaterial | null): PaintSlot | null {
  if (!normal) return null;
  // Every part of the model that uses this paint.
  const meshes: THREE.Mesh[] = [];
  root.traverse((object) => {
    if (object instanceof THREE.Mesh && object.material === normal) meshes.push(object);
  });

  const tint = { value: new THREE.Color(1, 1, 1) };
  const metal = new THREE.MeshPhongMaterial({
    shininess: 70,
    envMap: garageReflections(),
    combine: THREE.AddOperation,
    reflectivity: 0.8,
    // The model is made of flat blocks; same as its own material.
    flatShading: normal.flatShading,
  });
  // Real metallic paint colors its reflections: a gold truck reflects gold light.
  // We change one line of three.js's shader code to multiply them by `paintTint`.
  metal.onBeforeCompile = (shader) => {
    shader.uniforms.paintTint = tint;
    shader.fragmentShader =
      'uniform vec3 paintTint;\n' +
      shader.fragmentShader.replace(
        '#include <envmap_fragment>',
        THREE.ShaderChunk.envmap_fragment.replace(
          'outgoingLight += envColor.xyz',
          'outgoingLight += envColor.xyz * paintTint',
        ),
      );
  };
  return { normal, metal, tint, meshes };
}

// `shade` makes the paint darker (1 = the color itself).
function setPaint(slot: PaintSlot | null, color: string, metallic: boolean, shade = 1) {
  if (!slot) return;
  const paint = new THREE.Color(color).multiplyScalar(shade);
  if (metallic) {
    // A darker base color, colored highlights from the lamps, and tinted reflections.
    slot.metal.color.copy(paint).multiplyScalar(0.45);
    slot.metal.specular.copy(paint).lerp(new THREE.Color(1, 1, 1), 0.35);
    slot.tint.value.copy(paint).lerp(new THREE.Color(1, 1, 1), 0.15);
  } else {
    slot.normal.color.copy(paint);
    slot.normal.metalness = 0.1;
    slot.normal.roughness = 0.6;
  }
  for (const mesh of slot.meshes) mesh.material = metallic ? slot.metal : slot.normal;
}

// The 3D loader needs TextDecoder to read the model. Not every phone's JavaScript engine
// has it, so we add a simple version if it's missing.
function ensureTextDecoder() {
  if (typeof globalThis.TextDecoder !== 'undefined') return;
  class SimpleTextDecoder {
    decode(input?: ArrayBuffer | ArrayBufferView): string {
      if (!input) return '';
      const bytes =
        input instanceof ArrayBuffer
          ? new Uint8Array(input)
          : new Uint8Array(input.buffer, input.byteOffset, input.byteLength);
      let text = '';
      for (let i = 0; i < bytes.length; i++) text += String.fromCharCode(bytes[i]);
      // Turn the bytes (UTF-8) into proper text, including letters like é.
      try {
        return decodeURIComponent(escape(text));
      } catch {
        return text;
      }
    }
  }
  (globalThis as any).TextDecoder = SimpleTextDecoder;
}

// The 3D loader checks which web browser it runs in, by reading navigator.userAgent.
// In an app there is no browser, so that text is missing and the loader crashes.
// We fill in a name, so the check simply finds "not Safari, not Firefox".
function ensureUserAgent() {
  const nav = (globalThis as any).navigator;
  if (!nav || typeof nav.userAgent === 'string') return;
  try {
    nav.userAgent = 'ReactNative';
  } catch {
    // Some engines don't allow changing it this way; this one always works.
  }
  if (typeof nav.userAgent !== 'string') {
    Object.defineProperty(nav, 'userAgent', { value: 'ReactNative', configurable: true });
  }
}

// Turn base64 text back into the bytes of the model file.
function base64ToArrayBuffer(base64: string): ArrayBuffer {
  const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
  const lookup = new Uint8Array(256);
  for (let i = 0; i < alphabet.length; i++) lookup[alphabet.charCodeAt(i)] = i;

  const padding = base64.endsWith('==') ? 2 : base64.endsWith('=') ? 1 : 0;
  const bytes = new Uint8Array((base64.length * 3) / 4 - padding);
  let p = 0;
  for (let i = 0; i < base64.length; i += 4) {
    const a = lookup[base64.charCodeAt(i)];
    const b = lookup[base64.charCodeAt(i + 1)];
    const c = lookup[base64.charCodeAt(i + 2)];
    const d = lookup[base64.charCodeAt(i + 3)];
    if (p < bytes.length) bytes[p++] = (a << 2) | (b >> 4);
    if (p < bytes.length) bytes[p++] = ((b & 15) << 4) | (c >> 2);
    if (p < bytes.length) bytes[p++] = ((c & 3) << 6) | d;
  }
  return bytes.buffer;
}

// Find the material of a named part of the model.
function materialOf(root: THREE.Object3D, name: string): THREE.MeshStandardMaterial | null {
  const part = root.getObjectByName(name);
  return part instanceof THREE.Mesh ? (part.material as THREE.MeshStandardMaterial) : null;
}

// Load the truck model and make its cab and trailer paintable.
export function loadTruck(): Promise<PaintableTruck> {
  ensureTextDecoder();
  ensureUserAgent();
  return new Promise((resolve, reject) => {
    new GLTFLoader().parse(
      base64ToArrayBuffer(truckModelBase64),
      '',
      (gltf) => {
        const model = gltf.scene;

        // The model was made with Z as "up", apps use Y: turn it upright.
        model.rotation.x = -Math.PI / 2;
        model.updateMatrixWorld(true);

        // Put it in the middle, standing on the ground (y = 0).
        const box = new THREE.Box3().setFromObject(model);
        const center = box.getCenter(new THREE.Vector3());
        model.position.set(-center.x, -box.min.y, -center.z);

        // The cab has a main color and a darker one (sleeper and doors).
        const cabMain = paintSlot(model, materialOf(model, 'cab_lower'));
        const cabDark = paintSlot(model, materialOf(model, 'cab_sleeper'));

        // The trailer shares its material with the headlights, so give it its own copy.
        const trailerMesh = model.getObjectByName('trailer_body');
        let trailer: PaintSlot | null = null;
        if (trailerMesh instanceof THREE.Mesh) {
          trailerMesh.material = (trailerMesh.material as THREE.MeshStandardMaterial).clone();
          trailer = paintSlot(trailerMesh, trailerMesh.material as THREE.MeshStandardMaterial);
        }

        // Put the model and our extra parts (stripes, horns, lights...) together in one group.
        const root = new THREE.Group();
        root.add(model);
        const extras = addExtras(root, model);

        resolve({
          ...extras,
          model: root,
          setCabPaint: (color, metallic) => {
            setPaint(cabMain, color, metallic);
            setPaint(cabDark, color, metallic, 0.6);
          },
          setTrailerPaint: (color, metallic) => {
            setPaint(trailer, color, metallic);
          },
        });
      },
      reject,
    );
  });
}

// Everything about how your truck looks, chosen in the garage.
export type TruckLook = {
  cab: { color: string; metallic: boolean };
  trailer: { color: string; metallic: boolean };
  livery: Livery;
  liveryColor: string;
  accessories: Accessory[];
  lights: string | null; // a color, or null for lights off
};

// Make the 3D truck look the way you chose.
export function applyLook(truck: PaintableTruck, look: TruckLook) {
  truck.setCabPaint(look.cab.color, look.cab.metallic);
  truck.setTrailerPaint(look.trailer.color, look.trailer.metallic);
  truck.setLivery(look.livery, look.liveryColor);
  truck.setAccessories(look.accessories);
  truck.setLights(look.lights);
}
