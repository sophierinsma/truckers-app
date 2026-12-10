import { StatusBar } from 'expo-status-bar';
import { useState } from 'react';
import { StyleSheet, View } from 'react-native';
import { SafeAreaProvider } from 'react-native-safe-area-context';
import TabBar, { Tab } from './src/components/TabBar';
import CabinScreen from './src/screens/CabinScreen';
import GarageScreen from './src/screens/GarageScreen';
import MapScreen from './src/screens/MapScreen';
import ProfileScreen from './src/screens/ProfileScreen';
import SeasonScreen from './src/screens/SeasonScreen';
import { colors } from './src/theme';

// The starting point of the app: the screens on top, the tab bar at the bottom.
export default function App() {
  const [tab, setTab] = useState<Tab>('map');
  // While driving, only the map is shown: no tab bar (safety first).
  const [driving, setDriving] = useState(false);

  return (
    <SafeAreaProvider>
      <View style={styles.container}>
        <View style={styles.content}>
          {/* The map always stays loaded, so your route is kept when you switch tabs. */}
          <MapScreen onDrivingChange={setDriving} />
          {/* The other tabs are design previews for now, shown on top of the map. */}
          {tab === 'garage' && <GarageScreen />}
          {tab === 'cabin' && <CabinScreen />}
          {tab === 'season' && <SeasonScreen />}
          {tab === 'profile' && <ProfileScreen />}
        </View>
        {!driving && <TabBar active={tab} onChange={setTab} />}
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
