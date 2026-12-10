import * as Location from 'expo-location';
import { useEffect, useRef, useState } from 'react';
import { ActivityIndicator, StyleSheet, Text, View } from 'react-native';
import MapView from 'react-native-maps';
import { t } from '../i18n';

// Where the map starts before we know your location: the Netherlands.
const START_REGION = {
  latitude: 52.1,
  longitude: 5.3,
  latitudeDelta: 3,
  longitudeDelta: 3,
};

// How far the map zooms in once we know where you are (in degrees, roughly 2 km).
const ZOOMED_IN = 0.02;

type Status = 'loading' | 'ready' | 'denied';

export default function MapScreen() {
  const [status, setStatus] = useState<Status>('loading');
  const mapRef = useRef<MapView>(null);

  useEffect(() => {
    async function findLocation() {
      // 1. Ask the driver for permission to use their location.
      const permission = await Location.requestForegroundPermissionsAsync();
      if (permission.status !== 'granted') {
        setStatus('denied');
        return;
      }

      // 2. Get the current position and move the map there.
      const position = await Location.getCurrentPositionAsync({});
      mapRef.current?.animateToRegion({
        latitude: position.coords.latitude,
        longitude: position.coords.longitude,
        latitudeDelta: ZOOMED_IN,
        longitudeDelta: ZOOMED_IN,
      });
      setStatus('ready');
    }

    findLocation().catch(() => setStatus('denied'));
  }, []);

  return (
    <View style={styles.container}>
      <MapView
        ref={mapRef}
        style={StyleSheet.absoluteFill}
        initialRegion={START_REGION}
        showsUserLocation
      />

      {status === 'loading' && (
        <View style={styles.banner}>
          <ActivityIndicator />
          <Text style={styles.bannerText}>{t('locationLoading')}</Text>
        </View>
      )}

      {status === 'denied' && (
        <View style={styles.banner}>
          <Text style={styles.bannerTitle}>{t('locationPermissionTitle')}</Text>
          <Text style={styles.bannerText}>{t('locationPermissionText')}</Text>
        </View>
      )}
    </View>
  );
}

const styles = StyleSheet.create({
  container: {
    flex: 1,
  },
  // A white card at the bottom of the screen for messages.
  banner: {
    position: 'absolute',
    left: 16,
    right: 16,
    bottom: 48,
    padding: 16,
    borderRadius: 16,
    backgroundColor: 'white',
    alignItems: 'center',
    shadowColor: '#000',
    shadowOpacity: 0.15,
    shadowRadius: 8,
    shadowOffset: { width: 0, height: 2 },
  },
  bannerTitle: {
    fontSize: 18,
    fontWeight: 'bold',
    marginBottom: 4,
  },
  bannerText: {
    fontSize: 16,
    textAlign: 'center',
    marginTop: 4,
  },
});
