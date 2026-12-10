import { ExpoWebGLRenderingContext, GLView } from 'expo-gl';
import { useEffect, useRef, useState } from 'react';
import { ActivityIndicator, Image, StyleSheet, View } from 'react-native';
import * as THREE from 'three';
import { buildGarage, garageCamera, photoCover, TRUCK_SCALE, truckShadow } from '../three/garageScene';
import { applyLook, loadTruck, PaintableTruck, TruckLook } from '../three/loadTruck';
import { colors } from '../theme';

type Props = {
  look: TruckLook;
};

// Your truck in 3D on the platform of the garage picture, slowly turning around.
export default function Truck3D({ look }: Props) {
  const truck = useRef<PaintableTruck | null>(null);
  const [loaded, setLoaded] = useState(false);
  // The size of this view, to place the garage picture exactly where the camera expects it.
  const [size, setSize] = useState<{ width: number; height: number } | null>(null);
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
      // See-through where nothing is drawn, so the garage picture behind it shows.
      alpha: true,
    });
    renderer.setClearColor(0x000000, 0);
    renderer.setPixelRatio(1);
    renderer.setSize(width, height, false);

    // The garage around the truck, and the camera (see src/three/garageScene.ts).
    const scene = new THREE.Scene();
    buildGarage(scene);
    const camera = garageCamera(width, height);

    // Load the truck and put it on a turntable that slowly turns.
    const turntable = new THREE.Group();
    // A little towards the front of the platform (the camera is on the -z side).
    turntable.position.z = -1.2;
    // A bit bigger than the model file, so the truck fills the platform.
    turntable.scale.setScalar(TRUCK_SCALE);
    scene.add(turntable);
    turntable.add(truckShadow());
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
    <View
      style={styles.container}
      onLayout={(event) => {
        const { width, height } = event.nativeEvent.layout;
        setSize({ width, height });
      }}
    >
      {size && (
        <Image
          source={require('../../assets/garage-background.jpg')}
          style={[styles.photo, photoCover(size.width, size.height)]}
        />
      )}
      <GLView style={StyleSheet.absoluteFill} onContextCreate={onContextCreate} />
      {!loaded && <ActivityIndicator style={styles.loading} color={colors.cyan} />}
    </View>
  );
}

const styles = StyleSheet.create({
  container: {
    flex: 1,
    // Cut off the parts of the picture that stick out at the sides.
    overflow: 'hidden',
  },
  photo: {
    position: 'absolute',
  },
  loading: {
    ...StyleSheet.absoluteFill,
  },
});
