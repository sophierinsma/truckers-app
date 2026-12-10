import * as Location from 'expo-location';
import { useEffect, useRef, useState } from 'react';
import {
  ActivityIndicator,
  KeyboardAvoidingView,
  Platform,
  StyleSheet,
  Text,
  View,
} from 'react-native';
import MapView, { Marker } from 'react-native-maps';
import RoutePanel from '../components/RoutePanel';
import { t } from '../i18n';
import { Coordinate, Place } from '../route/types';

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
  const [myLocation, setMyLocation] = useState<Coordinate | null>(null);
  const [stops, setStops] = useState<Place[]>([]);
  const [destination, setDestination] = useState<Place | null>(null);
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
      const { latitude, longitude } = position.coords;
      setMyLocation({ latitude, longitude });
      mapRef.current?.animateToRegion({
        latitude,
        longitude,
        latitudeDelta: ZOOMED_IN,
        longitudeDelta: ZOOMED_IN,
      });
      setStatus('ready');
    }

    findLocation().catch(() => setStatus('denied'));
  }, []);

  // Zoom the map so that every point of the route is visible.
  function showWholeRoute(points: Coordinate[]) {
    const all = myLocation ? [myLocation, ...points] : points;
    if (all.length === 0) return;
    mapRef.current?.fitToCoordinates(all, {
      // Extra space at the bottom, so the route panel doesn't cover the markers.
      edgePadding: { top: 80, right: 60, bottom: 420, left: 60 },
      animated: true,
    });
  }

  // Look up an address (the phone's map service turns it into a position) and add it as a stop.
  async function addStop(address: string): Promise<boolean> {
    try {
      const results = await Location.geocodeAsync(address);
      if (results.length === 0) return false;
      const { latitude, longitude } = results[0];
      const stop: Place = { id: `${Date.now()}`, name: address, latitude, longitude };
      const newStops = [...stops, stop];
      setStops(newStops);
      showWholeRoute([...newStops, ...(destination ? [destination] : [])]);
      return true;
    } catch {
      return false;
    }
  }

  function removeStop(id: string) {
    setStops(stops.filter((stop) => stop.id !== id));
  }

  function chooseDestination(place: Place) {
    setDestination(place);
    showWholeRoute([...stops, place]);
  }

  // Look for truck stops near the last stop, or near you if there are no stops yet.
  const searchCenter = stops.length > 0 ? stops[stops.length - 1] : myLocation;

  return (
    <View style={styles.container}>
      <MapView
        ref={mapRef}
        style={StyleSheet.absoluteFill}
        initialRegion={START_REGION}
        showsUserLocation
      >
        {/* Each stop gets an orange circle with its number, like in the route panel. */}
        {stops.map((stop, index) => (
          <Marker key={stop.id} coordinate={stop} title={stop.name} anchor={{ x: 0.5, y: 0.5 }}>
            <View style={[styles.marker, styles.stopMarker]}>
              <Text style={styles.markerText}>{index + 1}</Text>
            </View>
          </Marker>
        ))}
        {/* The end point gets a green circle with a coffee cup. */}
        {destination && (
          <Marker coordinate={destination} title={destination.name} anchor={{ x: 0.5, y: 0.5 }}>
            <View style={[styles.marker, styles.endMarker]}>
              <Text style={styles.markerText}>☕</Text>
            </View>
          </Marker>
        )}
      </MapView>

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

      {status === 'ready' && (
        // Moves the panel up when the keyboard opens, so you can see what you type.
        <KeyboardAvoidingView
          style={styles.panelContainer}
          behavior={Platform.OS === 'ios' ? 'padding' : undefined}
        >
          <RoutePanel
            stops={stops}
            destination={destination}
            searchCenter={searchCenter}
            onAddStop={addStop}
            onRemoveStop={removeStop}
            onChooseDestination={chooseDestination}
          />
        </KeyboardAvoidingView>
      )}
    </View>
  );
}

const styles = StyleSheet.create({
  container: {
    flex: 1,
  },
  // The round markers on the map.
  marker: {
    width: 32,
    height: 32,
    borderRadius: 16,
    borderWidth: 2,
    borderColor: 'white',
    alignItems: 'center',
    justifyContent: 'center',
    shadowColor: '#000',
    shadowOpacity: 0.3,
    shadowRadius: 3,
    shadowOffset: { width: 0, height: 1 },
  },
  stopMarker: { backgroundColor: '#f39c12' },
  endMarker: { backgroundColor: '#27ae60' },
  markerText: {
    color: 'white',
    fontWeight: 'bold',
    fontSize: 15,
  },
  panelContainer: {
    position: 'absolute',
    left: 0,
    right: 0,
    bottom: 0,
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
