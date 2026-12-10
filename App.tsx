import * as SplashScreen from 'expo-splash-screen';
import { StatusBar } from 'expo-status-bar';
import { useCallback, useEffect, useState } from 'react';
import { StyleSheet, View } from 'react-native';
import { SafeAreaProvider } from 'react-native-safe-area-context';
import MapTruckPictureMaker from './src/components/MapTruckPictureMaker';
import TabBar, { Tab } from './src/components/TabBar';
import CabinScreen from './src/screens/CabinScreen';
import GarageScreen from './src/screens/GarageScreen';
import LoadingScreen from './src/screens/LoadingScreen';
import MapScreen from './src/screens/MapScreen';
import ProfileScreen from './src/screens/ProfileScreen';
import SeasonScreen from './src/screens/SeasonScreen';
import { colors } from './src/theme';

// Keep the phone's own start screen (the logo on dark blue) up until our
// loading screen is drawn, so you never see a white flash in between.
SplashScreen.preventAutoHideAsync().catch(() => {});

// If finding your location takes very long, don't keep the loading screen up forever.
const MAX_LOADING_MS = 6000;

// The starting point of the app: the screens on top, the tab bar at the bottom.
export default function App() {
  const [tab, setTab] = useState<Tab>('map');
  // While driving, only the map is shown: no tab bar (safety first).
  const [driving, setDriving] = useState(false);
  // The loading screen: shown until the map is ready, then it fades away.
  const [mapReady, setMapReady] = useState(false);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    // Our loading screen is on screen now, so the phone's start screen can go.
    SplashScreen.hideAsync().catch(() => {});
    const timer = setTimeout(() => setMapReady(true), MAX_LOADING_MS);
    return () => clearTimeout(timer);
  }, []);

  const onMapReady = useCallback(() => setMapReady(true), []);
  const onLoadingFinished = useCallback(() => setLoading(false), []);

  return (
    <SafeAreaProvider>
      <View style={styles.container}>
        {/* Hidden: draws the picture of your truck for the map. */}
        <MapTruckPictureMaker />
        <View style={styles.content}>
          {/* The map always stays loaded, so your route is kept when you switch tabs. */}
          <MapScreen onDrivingChange={setDriving} onReady={onMapReady} />
          {/* The other tabs are design previews for now, shown on top of the map. */}
          {tab === 'garage' && <GarageScreen />}
          {tab === 'cabin' && <CabinScreen />}
          {tab === 'season' && <SeasonScreen />}
          {tab === 'profile' && <ProfileScreen />}
        </View>
        {!driving && <TabBar active={tab} onChange={setTab} />}
        {loading && <LoadingScreen ready={mapReady} onFinished={onLoadingFinished} />}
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
