import { MaterialCommunityIcons } from '@expo/vector-icons';
import { ComponentProps, useState } from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import Truck3D from '../components/Truck3D';
import { Card, Screen, Segmented, Tag } from '../components/ui';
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
      <Segmented options={[t('truck'), t('trailer')]} selected={part} onSelect={setPart} />

      {/* Your truck in 3D, in the colors you picked. */}
      <Card style={styles.showroom}>
        <Truck3D
          cabColor={previewPaints[cabPaint].color}
          trailerColor={previewPaints[trailerPaint].color}
        />
      </Card>

      {/* Categories: paint, livery, accessories, lights, wheels */}
      <View style={styles.categories}>
        {CATEGORIES.map(([icon, label], index) => {
          const active = index === category;
          const color = active ? colors.cyan : colors.textMuted;
          return (
            <Pressable
              key={label}
              style={[styles.category, active && styles.categoryActive]}
              onPress={() => setCategory(index)}
            >
              <MaterialCommunityIcons name={icon} size={26} color={color} />
              <Text style={[styles.categoryText, { color }]} numberOfLines={1}>
                {t(label)}
              </Text>
            </Pressable>
          );
        })}
      </View>

      {/* Color swatches */}
      <View style={styles.swatches}>
        {previewPaints.map((p, index) => (
          <Pressable
            key={p.name}
            style={[styles.swatch, { backgroundColor: p.color }, index === paint && styles.swatchActive]}
            onPress={() => setPaint(index)}
          >
            {index === paint && (
              <MaterialCommunityIcons name="check-bold" size={22} color={colors.text} />
            )}
          </Pressable>
        ))}
      </View>
      <View style={styles.nameRow}>
        <Text style={styles.paintName}>{chosen.name}</Text>
        {chosen.rare && <Tag text={t('rare')} color={colors.purple} />}
      </View>
    </Screen>
  );
}

const styles = StyleSheet.create({
  showroom: {
    height: 280,
    padding: 0,
    overflow: 'hidden',
  },
  categories: {
    flexDirection: 'row',
    gap: 6,
  },
  category: {
    flex: 1,
    alignItems: 'center',
    paddingVertical: 10,
    borderRadius: 14,
    borderWidth: 1,
    borderColor: 'transparent',
  },
  categoryActive: {
    borderColor: colors.cyan,
    backgroundColor: colors.panel,
  },
  categoryText: {
    fontSize: 11,
    marginTop: 4,
  },
  swatches: {
    flexDirection: 'row',
    gap: 10,
  },
  swatch: {
    flex: 1,
    aspectRatio: 1,
    borderRadius: 12,
    alignItems: 'center',
    justifyContent: 'center',
  },
  swatchActive: {
    borderWidth: 3,
    borderColor: colors.cyan,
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
