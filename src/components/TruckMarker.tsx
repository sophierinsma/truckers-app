import { MaterialCommunityIcons } from '@expo/vector-icons';
import { StyleSheet, View } from 'react-native';
import { colors } from '../theme';

// Your own truck on the map: a truck icon inside a glowing cyan ring.
// Later this becomes your own 3D truck.
export default function TruckMarker() {
  return (
    <View style={styles.ring}>
      <MaterialCommunityIcons name="truck" size={26} color={colors.cyan} />
    </View>
  );
}

const styles = StyleSheet.create({
  ring: {
    width: 48,
    height: 48,
    borderRadius: 24,
    borderWidth: 3,
    borderColor: colors.cyan,
    backgroundColor: colors.background,
    alignItems: 'center',
    justifyContent: 'center',
    shadowColor: colors.cyan,
    shadowOpacity: 0.8,
    shadowRadius: 8,
    shadowOffset: { width: 0, height: 0 },
  },
});
