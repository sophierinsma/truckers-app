import { MaterialCommunityIcons } from '@expo/vector-icons';
import { ComponentProps } from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { t } from '../i18n';
import { TranslationKey } from '../i18n/translations';
import { colors } from '../theme';

export type Tab = 'map' | 'garage' | 'cabin' | 'season' | 'profile';

type IconName = ComponentProps<typeof MaterialCommunityIcons>['name'];

// The five tabs at the bottom, in order: [tab, icon, text].
const TABS: [Tab, IconName, TranslationKey][] = [
  ['map', 'map-marker-outline', 'tabMap'],
  ['garage', 'truck-outline', 'tabGarage'],
  ['cabin', 'bed-outline', 'tabCabin'],
  ['season', 'crown-outline', 'tabSeason'],
  ['profile', 'account-outline', 'tabProfile'],
];

type Props = {
  active: Tab;
  onChange: (tab: Tab) => void;
};

// The bar at the bottom of the screen to switch between the main parts of the app.
export default function TabBar({ active, onChange }: Props) {
  // Extra space at the bottom for the iPhone's home bar.
  const insets = useSafeAreaInsets();

  return (
    <View style={[styles.bar, { paddingBottom: Math.max(insets.bottom, 8) }]}>
      {TABS.map(([tab, icon, label]) => {
        const isActive = tab === active;
        const color = isActive ? colors.cyan : colors.textMuted;
        return (
          <Pressable key={tab} style={styles.tab} onPress={() => onChange(tab)}>
            {/* A glowing line above the active tab. */}
            <View style={[styles.indicator, isActive && styles.indicatorActive]} />
            <MaterialCommunityIcons name={icon} size={28} color={color} />
            <Text style={[styles.label, { color }]}>{t(label)}</Text>
          </Pressable>
        );
      })}
    </View>
  );
}

const styles = StyleSheet.create({
  bar: {
    flexDirection: 'row',
    backgroundColor: colors.background,
    borderTopWidth: 1,
    borderTopColor: colors.border,
  },
  tab: {
    flex: 1,
    alignItems: 'center',
    paddingBottom: 4,
  },
  indicator: {
    height: 3,
    width: '60%',
    borderRadius: 2,
    marginBottom: 8,
  },
  indicatorActive: {
    backgroundColor: colors.cyan,
    shadowColor: colors.cyan,
    shadowOpacity: 0.8,
    shadowRadius: 6,
    shadowOffset: { width: 0, height: 0 },
  },
  label: {
    fontSize: 12,
    fontWeight: '600',
    marginTop: 2,
  },
});
