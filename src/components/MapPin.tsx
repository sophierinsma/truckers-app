import { MaterialCommunityIcons } from '@expo/vector-icons';
import { ComponentProps } from 'react';
import { StyleSheet, Text, View } from 'react-native';
import { colors } from '../theme';

type Props = {
  color: string;
  // Inside the circle: a short text (like a number), or an icon.
  label?: string;
  icon?: ComponentProps<typeof MaterialCommunityIcons>['name'];
};

const SIZE = 34;
const POINT = 10; // height of the little point under the circle

// A pin for the map: a circle with a number or icon, and a point underneath
// that shows exactly where the place is.
export default function MapPin({ color, label, icon }: Props) {
  return (
    <View style={styles.wrapper}>
      <View style={[styles.circle, { backgroundColor: color }]}>
        {icon ? (
          <MaterialCommunityIcons name={icon} size={18} color={colors.textOnAccent} />
        ) : (
          <Text style={styles.label}>{label}</Text>
        )}
      </View>
      {/* A white triangle, the same color as the border of the circle.
          Made with the CSS border trick: only the top border has a color. */}
      <View style={styles.point} />
    </View>
  );
}

const styles = StyleSheet.create({
  wrapper: {
    alignItems: 'center',
  },
  circle: {
    width: SIZE,
    height: SIZE,
    borderRadius: SIZE / 2,
    borderWidth: 2,
    borderColor: colors.text,
    alignItems: 'center',
    justifyContent: 'center',
  },
  point: {
    width: 0,
    height: 0,
    marginTop: -1,
    borderLeftWidth: POINT * 0.7,
    borderRightWidth: POINT * 0.7,
    borderTopWidth: POINT,
    borderTopColor: colors.text,
    borderLeftColor: 'transparent',
    borderRightColor: 'transparent',
  },
  label: {
    color: colors.textOnAccent,
    fontWeight: 'bold',
    fontSize: 15,
  },
});
