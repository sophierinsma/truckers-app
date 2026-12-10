import { MaterialCommunityIcons } from '@expo/vector-icons';
import { ComponentProps, useState } from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import Truck3D from '../components/Truck3D';
import { LinearGradient } from 'expo-linear-gradient';
import { Glass, Screen, Segmented, Tag } from '../components/ui';
import { t } from '../i18n';
import { TranslationKey } from '../i18n/translations';
import { previewPaints } from '../mock/previewData';
import { colors } from '../theme';

type IconName = ComponentProps<typeof MaterialCommunityIcons>['name'];

// The categories of parts you can change, with their icons.
const CATEGORIES: [IconName, TranslationKey][] = [
  ['spray', 'paint'],
  ['palette-swatch-outline', 'livery'],
  ['star-four-points-outline', 'accessories'],
  ['lightbulb-outline', 'lights'],
  ['tire', 'wheels'],
];

// PREVIEW: the garage, where you'll customize your truck. Nothing is saved yet.
export default function GarageScreen() {
  const [part, setPart] = useState(0); // 0 = truck, 1 = trailer
  const [category, setCategory] = useState(0);
  // The chosen paint for the cab and for the trailer (a number in the list of paints).
  const [cabPaint, setCabPaint] = useState(0);
  const [trailerPaint, setTrailerPaint] = useState(1);
  const paint = part === 0 ? cabPaint : trailerPaint;
  const setPaint = part === 0 ? setCabPaint : setTrailerPaint;
  const chosen = previewPaints[paint];

  return (
    <Screen title={t('tabGarage')}>
      {/* The 3D garage fills the whole width and fades into the background at the
          top and bottom, like in the design. The truck/trailer switch floats on top. */}
      <View style={styles.showroom}>
        <Truck3D
          cabColor={previewPaints[cabPaint].color}
          trailerColor={previewPaints[trailerPaint].color}
        />
        <LinearGradient
          colors={[colors.background, 'rgba(9,18,36,0)']}
          style={styles.fadeTop}
          pointerEvents="none"
        />
        <LinearGradient
          colors={['rgba(9,18,36,0)', colors.background]}
          style={styles.fadeBottom}
          pointerEvents="none"
        />
        <View style={styles.switch}>
          <Segmented options={[t('truck'), t('trailer')]} selected={part} onSelect={setPart} />
        </View>
      </View>

      {/* Categories: paint, livery, accessories, lights, wheels, in a glass bar */}
      <Glass style={styles.categories} radius={22}>
        {CATEGORIES.map(([icon, label], index) => {
          const active = index === category;
          const color = active ? colors.cyan : colors.textMuted;
          return (
            <Pressable
              key={label}
              style={[styles.category, active && styles.categoryActive]}
              onPress={() => setCategory(index)}
            >
              <MaterialCommunityIcons name={icon} size={24} color={color} />
              <Text style={[styles.categoryText, { color }]} numberOfLines={1}>
                {t(label)}
              </Text>
            </Pressable>
          );
        })}
      </Glass>

      {/* Color swatches, slightly tilted like in the design */}
      <View style={styles.swatches}>
        {previewPaints.map((p, index) => {
          const active = index === paint;
          return (
            <Pressable
              key={p.name}
              style={[styles.swatch, active && styles.swatchActive]}
              onPress={() => setPaint(index)}
            >
              {/* A metallic look: light in the top left, darker in the bottom right,
                  with a bright shine across the middle. */}
              <LinearGradient
                colors={[shade(p.color, 0.45), p.color, shade(p.color, -0.15), shade(p.color, 0.25), shade(p.color, -0.4)]}
                locations={[0, 0.35, 0.55, 0.65, 1]}
                start={{ x: 0, y: 0 }}
                end={{ x: 1, y: 1 }}
                style={styles.swatchPaint}
              />
              {active && (
                // Tilt the check mark back, so it stands up straight.
                <View style={styles.untilt}>
                  <MaterialCommunityIcons name="check-bold" size={22} color={colors.text} />
                </View>
              )}
            </Pressable>
          );
        })}
      </View>
      <View style={styles.nameRow}>
        <Text style={styles.paintName}>{chosen.name}</Text>
        {chosen.rare && <Tag text={t('rare')} color={colors.purple} />}
      </View>
    </Screen>
  );
}

// Make a color lighter (amount > 0, towards white) or darker (amount < 0, towards black).
// Example: shade('#2f6bff', 0.5) is halfway between that blue and white.
function shade(hex: string, amount: number): string {
  const value = parseInt(hex.slice(1), 16);
  const channels = [(value >> 16) & 255, (value >> 8) & 255, value & 255];
  const target = amount > 0 ? 255 : 0;
  const mixed = channels.map((c) => Math.round(c + (target - c) * Math.abs(amount)));
  return `#${mixed.map((c) => c.toString(16).padStart(2, '0')).join('')}`;
}

// How much the color swatches lean over.
const TILT = '-12deg';

const styles = StyleSheet.create({
  showroom: {
    height: 380,
    // Stretch past the screen's side and top padding, so it fills the whole width.
    marginHorizontal: -16,
    marginTop: -16,
  },
  fadeTop: {
    position: 'absolute',
    top: 0,
    left: 0,
    right: 0,
    height: '45%',
  },
  fadeBottom: {
    position: 'absolute',
    bottom: 0,
    left: 0,
    right: 0,
    height: '20%',
  },
  switch: {
    position: 'absolute',
    top: 8,
    left: 16,
    right: 16,
  },
  categories: {
    flexDirection: 'row',
    padding: 6,
    gap: 4,
  },
  category: {
    flex: 1,
    alignItems: 'center',
    paddingVertical: 10,
    borderRadius: 16,
    borderWidth: 1,
    borderColor: 'transparent',
  },
  categoryActive: {
    borderColor: colors.cyan,
    backgroundColor: 'rgba(51,227,252,0.08)',
  },
  categoryText: {
    fontSize: 11,
    marginTop: 4,
  },
  swatches: {
    flexDirection: 'row',
    gap: 12,
    paddingHorizontal: 6,
  },
  swatch: {
    flex: 1,
    height: 52,
    borderRadius: 10,
    alignItems: 'center',
    justifyContent: 'center',
    transform: [{ skewX: TILT }],
  },
  swatchPaint: {
    ...StyleSheet.absoluteFill,
    borderRadius: 10,
  },
  swatchActive: {
    borderWidth: 3,
    borderColor: colors.cyan,
    shadowColor: colors.cyan,
    shadowOpacity: 0.8,
    shadowRadius: 8,
    shadowOffset: { width: 0, height: 0 },
  },
  untilt: {
    transform: [{ skewX: '12deg' }],
  },
  nameRow: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 10,
  },
  paintName: {
    color: colors.text,
    fontSize: 18,
    fontWeight: '600',
  },
});
