import { Image, ImageStyle, StyleProp, StyleSheet, View } from 'react-native';

// A picture of your truck in any colors, made of layers (rendered from the 3D model):
//   1. base:    the whole truck, with the painted parts in white
//   2. cab:     only the cab, which the app colors in your cab paint
//   3. trailer: only the trailer, colored in your trailer paint
//   4. shade:   the shadows and light on the paint, laid over the color
// That way one set of pictures works for every color you can pick in the garage.

const LAYERS = {
  // Seen from above at an angle, for the map.
  map: {
    base: require('../../assets/truck-layers/base.png'),
    cab: require('../../assets/truck-layers/cab.png'),
    trailer: require('../../assets/truck-layers/trailer.png'),
    shade: require('../../assets/truck-layers/shade.png'),
  },
  // Close up, seen from below on the right, for profile pictures.
  avatar: {
    base: require('../../assets/avatar-layers/base.png'),
    cab: require('../../assets/avatar-layers/cab.png'),
    trailer: require('../../assets/avatar-layers/trailer.png'),
    shade: require('../../assets/avatar-layers/shade.png'),
  },
};

type Props = {
  view: keyof typeof LAYERS;
  cabColor: string;
  trailerColor: string;
  style?: StyleProp<ImageStyle>;
};

export default function TruckPicture({ view, cabColor, trailerColor, style }: Props) {
  const layers = LAYERS[view];
  return (
    <View style={style}>
      <Image source={layers.base} style={styles.layer} />
      {/* tintColor paints every visible pixel of the layer in one color. */}
      <Image source={layers.cab} style={[styles.layer, { tintColor: cabColor }]} />
      <Image source={layers.trailer} style={[styles.layer, { tintColor: trailerColor }]} />
      <Image source={layers.shade} style={styles.layer} />
    </View>
  );
}

const styles = StyleSheet.create({
  layer: {
    ...StyleSheet.absoluteFill,
    width: '100%',
    height: '100%',
  },
});
