import * as THREE from 'three';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';
import { truckModelBase64 } from './truckModel';

// The parts of the truck whose color you can change.
export type PaintableTruck = {
  model: THREE.Object3D;
  setCabColor: (color: string) => void;
  setTrailerColor: (color: string) => void;
};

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
        const cabMain = materialOf(model, 'cab_lower');
        const cabDark = materialOf(model, 'cab_sleeper');

        // The trailer shares its material with the headlights, so give it its own copy.
        const trailerMesh = model.getObjectByName('trailer_body');
        let trailer: THREE.MeshStandardMaterial | null = null;
        if (trailerMesh instanceof THREE.Mesh) {
          trailer = (trailerMesh.material as THREE.MeshStandardMaterial).clone();
          trailerMesh.material = trailer;
        }

        resolve({
          model,
          setCabColor: (color) => {
            cabMain?.color.set(color);
            cabDark?.color.set(color).multiplyScalar(0.6);
          },
          setTrailerColor: (color) => {
            trailer?.color.set(color);
          },
        });
      },
      reject,
    );
  });
}
