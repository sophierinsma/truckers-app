import { ExpoWebGLRenderingContext, GLView } from 'expo-gl';
import { useEffect, useRef, useState } from 'react';
import { ActivityIndicator, StyleSheet, View } from 'react-native';
import * as THREE from 'three';
import { buildGarage, garageCamera } from '../three/garageScene';
import { loadTruck, PaintableTruck } from '../three/loadTruck';
import { colors } from '../theme';

type Props = {
  cabColor: string;
  trailerColor: string;
};

// Your truck in 3D in a garage, slowly turning around on a turntable.
export default function Truck3D({ cabColor, trailerColor }: Props) {
  const truck = useRef<PaintableTruck | null>(null);
  const [loaded, setLoaded] = useState(false);
  const frame = useRef<number | null>(null);

  // Keep the latest colors, so they're used as soon as the model has loaded.
  const latestColors = useRef({ cabColor, trailerColor });
  latestColors.current = { cabColor, trailerColor };

  // When you pick a new color, paint the model.
  useEffect(() => {
    truck.current?.setCabColor(cabColor);
    truck.current?.setTrailerColor(trailerColor);
  }, [cabColor, trailerColor]);

  // Stop drawing when the screen closes.
  useEffect(() => {
    return () => {
      if (frame.current !== null) cancelAnimationFrame(frame.current);
    };
  }, []);

  async function onContextCreate(gl: ExpoWebGLRenderingContext) {
    const width = gl.drawingBufferWidth;
    const height = gl.drawingBufferHeight;

    // three.js normally draws on a web page. Here we give it the phone's 3D surface
    // instead, with a pretend "canvas" that has the few things three.js asks for.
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
    });
    renderer.setPixelRatio(1);
    renderer.setSize(width, height, false);

    // The garage around the truck, and the camera (see src/three/garageScene.ts).
    const scene = new THREE.Scene();
    buildGarage(scene);
    const camera = garageCamera(width / height);

    // Load the truck and put it on a turntable that slowly turns.
    const turntable = new THREE.Group();
    scene.add(turntable);
    try {
      const loadedTruck = await loadTruck();
      truck.current = loadedTruck;
      loadedTruck.setCabColor(latestColors.current.cabColor);
      loadedTruck.setTrailerColor(latestColors.current.trailerColor);
      turntable.add(loadedTruck.model);
      setLoaded(true);
    } catch (error) {
      console.warn(`3D truck failed to load: ${String(error)}`);
    }

    // Draw a new picture about 60 times per second.
    const render = () => {
      frame.current = requestAnimationFrame(render);
      turntable.rotation.y += 0.004;
      renderer.render(scene, camera);
      gl.endFrameEXP();
    };
    render();
  }

  return (
    <View style={styles.container}>
      <GLView style={StyleSheet.absoluteFill} onContextCreate={onContextCreate} />
      {!loaded && <ActivityIndicator style={styles.loading} color={colors.cyan} />}
    </View>
  );
}

const styles = StyleSheet.create({
  container: {
    flex: 1,
  },
  loading: {
    ...StyleSheet.absoluteFill,
  },
});
