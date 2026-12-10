import { MaterialCommunityIcons } from '@expo/vector-icons';
import { LinearGradient } from 'expo-linear-gradient';
import { ComponentProps, useState } from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import { Card, Glass, Screen } from '../components/ui';
import { t } from '../i18n';
import { TranslationKey } from '../i18n/translations';
import { colors, glow } from '../theme';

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
    <Screen title={t('myCabin')} dusk>
      {/* The view from your cabin: a retro sunset over the highway, through the
          windshield. Later the real 3D cabin goes here. */}
      <Card style={styles.cabinView}>
        <LinearGradient
          colors={['#1a0b3d', '#5b2a86', '#ff4878', '#ffa046']}
          locations={[0, 0.45, 0.78, 1]}
          style={styles.sky}
        />
        {/* The sun, half below the horizon. */}
        <View style={styles.sun} />
        {/* The dark land below the horizon, with the road in the middle. */}
        <View style={styles.land}>
          <View style={styles.road} />
        </View>
        {/* The dashboard at the bottom, with your bed glowing warm. */}
        <LinearGradient colors={['rgba(9,18,36,0)', colors.background]} style={styles.dashboard}>
          <View style={styles.bedGlow}>
            <MaterialCommunityIcons name="bed-outline" size={56} color={colors.amber} />
          </View>
        </LinearGradient>
        <Glass style={styles.hint}>
          <Text style={styles.hintText}>{t('tapToCustomise')}</Text>
        </Glass>
      </Card>

      <View style={styles.grid}>
        {ITEMS.map(([icon, label], index) => {
          const active = index === selected;
          return (
            <Pressable key={label} style={styles.itemWrap} onPress={() => setSelected(index)}>
              <Glass style={[styles.item, active && styles.itemActive]} radius={18}>
                <MaterialCommunityIcons
                  name={icon}
                  size={30}
                  color={active ? colors.amber : colors.textMuted}
                />
                <Text style={[styles.itemText, active && { color: colors.text }]}>{t(label)}</Text>
              </Glass>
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
    padding: 0,
    overflow: 'hidden',
  },
  sky: {
    position: 'absolute',
    top: 0,
    left: 0,
    right: 0,
    height: '62%',
  },
  sun: {
    position: 'absolute',
    top: '50%',
    alignSelf: 'center',
    width: 110,
    height: 110,
    borderRadius: 55,
    backgroundColor: '#ffcf6b',
    ...glow('#ff9a4a'),
  },
  land: {
    position: 'absolute',
    top: '62%',
    left: 0,
    right: 0,
    bottom: 0,
    backgroundColor: '#120a24',
    alignItems: 'center',
  },
  // A road that gets wider towards you (a triangle made with borders).
  road: {
    width: 0,
    height: 0,
    borderLeftWidth: 90,
    borderRightWidth: 90,
    borderBottomWidth: 120,
    borderLeftColor: 'transparent',
    borderRightColor: 'transparent',
    borderBottomColor: '#2a1d45',
  },
  dashboard: {
    position: 'absolute',
    left: 0,
    right: 0,
    bottom: 0,
    height: 130,
    alignItems: 'flex-start',
    justifyContent: 'flex-end',
    padding: 18,
  },
  bedGlow: {
    ...glow(colors.amber),
  },
  hint: {
    position: 'absolute',
    bottom: 16,
    right: 16,
    paddingHorizontal: 14,
    paddingVertical: 8,
  },
  hintText: {
    color: colors.text,
    fontSize: 13,
  },
  grid: {
    flexDirection: 'row',
    flexWrap: 'wrap',
    gap: 10,
  },
  itemWrap: {
    width: '31%',
  },
  item: {
    alignItems: 'center',
    paddingVertical: 16,
  },
  itemActive: {
    borderColor: colors.amber,
    borderWidth: 2,
    ...glow(colors.amber),
  },
  itemText: {
    color: colors.textMuted,
    fontSize: 13,
    marginTop: 6,
  },
});
