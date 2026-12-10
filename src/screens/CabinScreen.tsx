import { MaterialCommunityIcons } from '@expo/vector-icons';
import { ComponentProps, useState } from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import { Card, Screen } from '../components/ui';
import { t } from '../i18n';
import { TranslationKey } from '../i18n/translations';
import { colors } from '../theme';

type IconName = ComponentProps<typeof MaterialCommunityIcons>['name'];

// The things in your cabin you'll be able to change.
const ITEMS: [IconName, TranslationKey][] = [
  ['seat-outline', 'seat'],
  ['speedometer', 'dashboard'],
  ['bed-outline', 'bedding'],
  ['lightbulb-on-outline', 'lights'],
  ['teddy-bear', 'plushies'],
  ['flag-variant-outline', 'flags'],
];

// PREVIEW: your cabin. Later this becomes a 3D cabin you can look around in.
export default function CabinScreen() {
  const [selected, setSelected] = useState<number | null>(null);

  return (
    <Screen title={t('myCabin')}>
      {/* Where the 3D cabin will be. For now a warm, dark card. */}
      <Card style={styles.cabinView}>
        <View style={styles.window} />
        <MaterialCommunityIcons name="bed-outline" size={90} color={colors.amber} />
        <View style={styles.hint}>
          <Text style={styles.hintText}>{t('tapToCustomise')}</Text>
        </View>
      </Card>

      <View style={styles.grid}>
        {ITEMS.map(([icon, label], index) => {
          const active = index === selected;
          return (
            <Pressable
              key={label}
              style={[styles.item, active && styles.itemActive]}
              onPress={() => setSelected(index)}
            >
              <MaterialCommunityIcons
                name={icon}
                size={30}
                color={active ? colors.amber : colors.textMuted}
              />
              <Text style={[styles.itemText, active && { color: colors.text }]}>{t(label)}</Text>
            </Pressable>
          );
        })}
      </View>
    </Screen>
  );
}

const styles = StyleSheet.create({
  cabinView: {
    height: 320,
    alignItems: 'center',
    justifyContent: 'center',
    overflow: 'hidden',
  },
  // A sunset-colored "window" at the top of the cabin.
  window: {
    position: 'absolute',
    top: 20,
    left: 20,
    right: 20,
    height: 90,
    borderRadius: 14,
    backgroundColor: colors.purple,
    opacity: 0.35,
  },
  hint: {
    position: 'absolute',
    bottom: 16,
    backgroundColor: colors.background,
    borderWidth: 1,
    borderColor: colors.border,
    borderRadius: 20,
    paddingHorizontal: 16,
    paddingVertical: 8,
  },
  hintText: {
    color: colors.text,
    fontSize: 14,
  },
  grid: {
    flexDirection: 'row',
    flexWrap: 'wrap',
    gap: 10,
  },
  item: {
    width: '31%',
    alignItems: 'center',
    paddingVertical: 16,
    backgroundColor: colors.panel,
    borderWidth: 1,
    borderColor: colors.border,
    borderRadius: 16,
  },
  itemActive: {
    borderColor: colors.amber,
  },
  itemText: {
    color: colors.textMuted,
    fontSize: 13,
    marginTop: 6,
  },
});
