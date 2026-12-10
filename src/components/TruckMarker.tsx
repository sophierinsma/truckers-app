import { Image, StyleSheet, View } from 'react-native';
import { colors } from '../theme';

// Your own truck on the map: a picture rendered from your 3D model
// (assets/models/stylized-european-truck.glb), standing on a glowing cyan ring.
// Later this becomes the real 3D model on a 3D map.
export default function TruckMarker() {
  return (
    <View style={styles.container}>
      <View style={styles.ring} />
      <Image source={require('../../assets/truck-marker.png')} style={styles.truck} />
    </View>
  );
}

const SIZE = 72;

const styles = StyleSheet.create({
  container: {
    width: SIZE,
    height: SIZE,
    alignItems: 'center',
    justifyContent: 'center',
  },
  // A flat ellipse under the truck, like a glowing circle on the ground.
  ring: {
    position: 'absolute',
    bottom: 4,
    width: SIZE * 0.8,
    height: SIZE * 0.32,
    borderRadius: SIZE,
    borderWidth: 3,
    borderColor: colors.cyan,
    backgroundColor: 'rgba(51,227,252,0.15)',
    shadowColor: colors.cyan,
    shadowOpacity: 0.9,
    shadowRadius: 8,
    shadowOffset: { width: 0, height: 0 },
  },
  truck: {
    width: SIZE,
    height: SIZE,
  },
});
