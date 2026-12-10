import { ExpoWebGLRenderingContext, GLView } from 'expo-gl';
import { useEffect, useRef, useState } from 'react';
import { StyleSheet } from 'react-native';
import * as THREE from 'three';
import { truckLook, useSavedGarageChoices } from '../storage/garage';
import { applyLook, loadTruck, PaintableTruck } from '../three/loadTruck';
import { mapTruckScene } from '../three/mapTruckScene';
import { setMapTruckPicture } from '../three/mapTruckPicture';

type Drawing = {
  gl: ExpoWebGLRenderingContext;
  renderer: THREE.WebGLRenderer;
  scene: THREE.Scene;
  camera: THREE.PerspectiveCamera;
  truck: PaintableTruck;
};

// Makes the picture of your truck for the map, from the real 3D model, with
// everything you chose in the garage: paint, livery, accessories and wheels.
//
// Map markers can only show a normal picture, not a live 3D view. So this draws the
// truck once in a hidden 3D view, saves that as a picture file, and the marker shows
// the file (see TruckMarker). It draws again every time you save in the garage.
export default function MapTruckPictureMaker() {
  const choices = useSavedGarageChoices();
  const [drawing, setDrawing] = useState<Drawing | null>(null);
  const busy = useRef(false);
  // If you save again while a picture is being made, draw once more afterwards.
  const latestChoices = useRef(choices);
  latestChoices.current = choices;
  const [redraw, setRedraw] = useState(0);

  async function onContextCreate(gl: ExpoWebGLRenderingContext) {
    const width = gl.drawingBufferWidth;
    const height = gl.drawingBufferHeight;
    // The same pretend "canvas" as in Truck3D.
    const canvas = {
      width,
      height,
      style: {},
      addEventListener: () => {},
      removeEventListener: () => {},
      clientHeight: height,
      getContext: () => gl,
    } as unknown as HTMLCanvasElement;
    const renderer = new THREE.WebGLRenderer({
      canvas,
      context: gl as unknown as WebGLRenderingContext,
      antialias: true,
      alpha: true,
    });
    // See-through around the truck, so the map shows.
    renderer.setClearColor(0x000000, 0);
    renderer.setPixelRatio(1);
    renderer.setSize(width, height, false);
    try {
      const truck = await loadTruck();
      const { scene, camera } = mapTruckScene(truck.model);
      setDrawing({ gl, renderer, scene, camera, truck });
    } catch (error) {
      console.warn('Could not load the truck for the map picture', error);
    }
  }

  // Draw the truck and save the picture, when it's loaded and after every save.
  useEffect(() => {
    if (!drawing || busy.current) return;
    busy.current = true;
    const drawnChoices = choices;
    const { gl, renderer, scene, camera, truck } = drawing;
    applyLook(truck, truckLook(choices));
    // No cones of light: they'd stick out of the little picture.
    truck.setBeams(false);
    renderer.render(scene, camera);
    gl.endFrameEXP();
    GLView.takeSnapshotAsync(gl, { format: 'png' })
      .then((snapshot) => setMapTruckPicture(String(snapshot.localUri || snapshot.uri)))
      .catch((error) => console.warn('Could not save the map picture', error))
      .finally(() => {
        busy.current = false;
        if (latestChoices.current !== drawnChoices) setRedraw((n) => n + 1);
      });
  }, [drawing, choices, redraw]);

  return <GLView style={styles.hidden} onContextCreate={onContextCreate} pointerEvents="none" />;
}

// Out of sight: invisible, behind everything. The size sets the picture's sharpness.
const styles = StyleSheet.create({
  hidden: {
    position: 'absolute',
    left: 0,
    top: 0,
    width: 144,
    height: 144,
    opacity: 0,
  },
});
