import { ExpoWebGLRenderingContext, GLView } from 'expo-gl';
import { useEffect, useRef, useState } from 'react';
import { ActivityIndicator, Image, ImageSourcePropType, StyleSheet, View } from 'react-native';
import * as THREE from 'three';
import { buildGarage, garageCamera } from '../three/garageScene';
import { applyLook, loadTruck, PaintableTruck, TruckLook } from '../three/loadTruck';
import { colors } from '../theme';

type Props = {
  look: TruckLook;
  // A photo to show behind the truck, instead of the 3D garage room.
  backgroundPhoto?: ImageSourcePropType;
};

// Your truck in 3D in a garage, slowly turning around on a turntable.
export default function Truck3D({ look, backgroundPhoto }: Props) {
  const truck = useRef<PaintableTruck | null>(null);
  const [loaded, setLoaded] = useState(false);
  const frame = useRef<number | null>(null);

  // Keep the latest look, so it's used as soon as the model has loaded.
  const latestLook = useRef(look);
  latestLook.current = look;

  // When you change something in the garage, update the model.
  useEffect(() => {
    if (truck.current) applyLook(truck.current, look);
  }, [look]);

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
      // See-through where nothing is drawn, so the photo behind it shows.
      alpha: !!backgroundPhoto,
    });
    if (backgroundPhoto) renderer.setClearColor(0x000000, 0);
    renderer.setPixelRatio(1);
    renderer.setSize(width, height, false);

    // The garage around the truck, and the camera (see src/three/garageScene.ts).
    const scene = new THREE.Scene();
    buildGarage(scene, { photo: !!backgroundPhoto });
    const camera = garageCamera(width / height);

    // Load the truck and put it on a turntable that slowly turns.
    const turntable = new THREE.Group();
    scene.add(turntable);
    try {
      const loadedTruck = await loadTruck();
      truck.current = loadedTruck;
      applyLook(loadedTruck, latestLook.current);
      turntable.add(loadedTruck.model);
      setLoaded(true);
    } catch (error) {
      console.warn(`3D truck failed to load: ${String(error)}`);
    }

    // Draw a new picture about 60 times per second.
    const render = () => {
      frame.current = requestAnimationFrame(render);
      turntable.rotation.y += 0.004;
      truck.current?.animate(Date.now() / 1000);
      renderer.render(scene, camera);
      gl.endFrameEXP();
    };
    render();
  }

  return (
    <View style={styles.container}>
      {backgroundPhoto && (
        <Image source={backgroundPhoto} style={StyleSheet.absoluteFill} resizeMode="cover" />
      )}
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
