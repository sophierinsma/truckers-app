import { MaterialCommunityIcons } from '@expo/vector-icons';
import { StyleSheet, Text, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { t } from '../i18n';
import { colors, gradients } from '../theme';
import GradientButton from './GradientButton';

type Props = {
  remainingKm: number;
  remainingMin: number;
  arrived: boolean;
  onStop: () => void;
};

// The small bar at the bottom while driving. On purpose there's very little on it:
// while driving you should only see the map and the route (safety first).
export default function DriveBar({ remainingKm, remainingMin, arrived, onStop }: Props) {
  const insets = useSafeAreaInsets();

  return (
    <View style={[styles.bar, { paddingBottom: Math.max(insets.bottom, 16) }]}>
      {arrived ? (
        <View style={styles.info}>
          <MaterialCommunityIcons name="flag-checkered" size={28} color={colors.amber} />
          <Text style={styles.arrived}>{t('arrived')}</Text>
        </View>
      ) : (
        <View style={styles.info}>
          <Text style={styles.big}>{formatMinutes(remainingMin)}</Text>
          <Text style={styles.small}>{remainingKm.toFixed(1)} km</Text>
        </View>
      )}
      {arrived ? (
        <GradientButton gradient={gradients.amber} onPress={onStop} label={t('done')} />
      ) : (
        <GradientButton onPress={onStop} label={t('stopRoute')} outlineColor={colors.error} />
      )}
    </View>
  );
}

// 75 → "1 h 15 min", 20 → "20 min"
function formatMinutes(minutes: number): string {
  const rounded = Math.max(0, Math.round(minutes));
  const hours = Math.floor(rounded / 60);
  const rest = rounded % 60;
  return hours > 0 ? `${hours} h ${rest} min` : `${rest} min`;
}

const styles = StyleSheet.create({
  bar: {
    position: 'absolute',
    left: 0,
    right: 0,
    bottom: 0,
    flexDirection: 'row',
    alignItems: 'center',
    backgroundColor: colors.panel,
    borderTopLeftRadius: 28,
    borderTopRightRadius: 28,
    borderWidth: 1,
    borderColor: colors.border,
    paddingHorizontal: 24,
    paddingTop: 20,
  },
  info: {
    flex: 1,
    flexDirection: 'row',
    alignItems: 'baseline',
    gap: 12,
  },
  big: {
    color: colors.cyan,
    fontSize: 30,
    fontWeight: '800',
    // A glow made of a soft text shadow in the same color.
    textShadowColor: colors.cyan,
    textShadowRadius: 10,
    textShadowOffset: { width: 0, height: 0 },
    // Extra room around the text, so the glow isn't cut off at the edges.
    paddingHorizontal: 10,
    paddingVertical: 6,
    marginHorizontal: -10,
    marginVertical: -6,
  },
  small: {
    color: colors.textMuted,
    fontSize: 18,
  },
  arrived: {
    color: colors.text,
    fontSize: 22,
    fontWeight: '800',
    fontStyle: 'italic',
  },
});
