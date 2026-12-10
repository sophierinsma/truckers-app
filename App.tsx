import { StatusBar } from 'expo-status-bar';
import { useState } from 'react';
import { StyleSheet, View } from 'react-native';
import { SafeAreaProvider } from 'react-native-safe-area-context';
import TabBar, { Tab } from './src/components/TabBar';
import { t } from './src/i18n';
import ComingSoonScreen from './src/screens/ComingSoonScreen';
import MapScreen from './src/screens/MapScreen';
import { colors } from './src/theme';

const TAB_TITLES = {
  garage: 'tabGarage',
  cabin: 'tabCabin',
  season: 'tabSeason',
  profile: 'tabProfile',
} as const;

// The starting point of the app: the screens on top, the tab bar at the bottom.
export default function App() {
  const [tab, setTab] = useState<Tab>('map');

  return (
    <SafeAreaProvider>
      <View style={styles.container}>
        <View style={styles.content}>
          {/* The map always stays loaded, so your route is kept when you switch tabs. */}
          <MapScreen />
          {tab !== 'map' && <ComingSoonScreen title={t(TAB_TITLES[tab])} />}
        </View>
        <TabBar active={tab} onChange={setTab} />
      </View>
      <StatusBar style="light" />
    </SafeAreaProvider>
  );
}

const styles = StyleSheet.create({
  container: {
    flex: 1,
    backgroundColor: colors.background,
  },
  content: {
    flex: 1,
  },
});
