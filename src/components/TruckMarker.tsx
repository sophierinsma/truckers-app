import { Image, StyleSheet, View } from 'react-native';
import { previewPaints } from '../mock/previewData';
import { useSavedGarageChoices } from '../storage/garage';
import { useMapTruckPicture } from '../three/mapTruckPicture';
import { colors } from '../theme';
import TruckPicture from './TruckPicture';

// Your own truck on the map, the way you built it in the garage, standing on a
// glowing cyan ring. The picture is drawn from the 3D model by MapTruckPictureMaker.
// Until that's ready, it shows the simple picture in your cab color (TruckPicture).
// Later this becomes the real 3D model on a 3D map.
export default function TruckMarker() {
  const { cabPaint } = useSavedGarageChoices();
  const cab = previewPaints[cabPaint] ?? previewPaints[0];
  const picture = useMapTruckPicture();

  return (
    <View style={styles.container}>
      <View style={styles.ring} />
      {picture ? (
        <Image source={{ uri: picture }} style={styles.truck} />
      ) : (
        <TruckPicture view="map" cabColor={cab.color} style={styles.truck} />
      )}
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
