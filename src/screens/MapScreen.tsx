import * as Location from 'expo-location';
import { useEffect, useRef, useState } from 'react';
import {
  ActivityIndicator,
  Animated,
  Keyboard,
  KeyboardAvoidingView,
  Pressable,
  Platform,
  StyleSheet,
  Text,
  View,
} from 'react-native';
import { BlurView } from 'expo-blur';
import MapView, { Marker, Polyline } from 'react-native-maps';
import MapPin from '../components/MapPin';
import RoutePanel from '../components/RoutePanel';
import TruckMarker from '../components/TruckMarker';
import { t } from '../i18n';
import { searchPlace } from '../route/placeSearch';
import { Coordinate, Place } from '../route/types';
import { colors } from '../theme';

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
  const [typing, setTyping] = useState(false);
  const mapRef = useRef<MapView>(null);

  // How visible the blur is: 0 = invisible, 1 = fully visible. Animated, so it fades.
  const blurOpacity = useRef(new Animated.Value(0)).current;
  useEffect(() => {
    Animated.timing(blurOpacity, {
      toValue: typing ? 1 : 0,
      duration: 250,
      useNativeDriver: true,
    }).start();
  }, [typing, blurOpacity]);

  // Keep track of whether the keyboard is open, to blur the map while you type.
  useEffect(() => {
    const show = Keyboard.addListener('keyboardWillShow', () => setTyping(true));
    const hide = Keyboard.addListener('keyboardWillHide', () => setTyping(false));
    return () => {
      show.remove();
      hide.remove();
    };
  }, []);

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

  // Look up a name or address (see src/route/placeSearch.ts).
  // Search near the last stop, or near you if there are no stops yet.
  function findAddress(text: string): Promise<Place | null> {
    const near = stops.length > 0 ? stops[stops.length - 1] : myLocation;
    return searchPlace(text, near);
  }

  async function addStop(address: string): Promise<boolean> {
    const stop = await findAddress(address);
    if (!stop) return false;
    const newStops = [...stops, stop];
    setStops(newStops);
    showWholeRoute([...newStops, ...(destination ? [destination] : [])]);
    return true;
  }

  // Use a typed name or address as the end point, for places that aren't in the truck stop list.
  async function chooseDestinationByAddress(address: string): Promise<boolean> {
    const place = await findAddress(address);
    if (!place) return false;
    chooseDestination(place);
    return true;
  }

  function removeStop(id: string) {
    setStops(stops.filter((stop) => stop.id !== id));
  }

  function chooseDestination(place: Place) {
    setDestination(place);
    showWholeRoute([...stops, place]);
  }

  // All points of the route in order, for the line on the map.
  const routePoints: Coordinate[] = [
    ...(myLocation ? [myLocation] : []),
    ...stops,
    ...(destination ? [destination] : []),
  ];

  // Look for truck stops near the last stop, or near you if there are no stops yet.
  const searchCenter = stops.length > 0 ? stops[stops.length - 1] : myLocation;

  return (
    <View style={styles.container}>
      <MapView
        ref={mapRef}
        style={StyleSheet.absoluteFill}
        initialRegion={START_REGION}
        userInterfaceStyle="dark"
      >
        {/* Your own truck, where you are now. */}
        {myLocation && (
          <Marker coordinate={myLocation} anchor={{ x: 0.5, y: 0.5 }}>
            <TruckMarker />
          </Marker>
        )}
        {/* A dashed line connecting the points, in a straight line for now.
            In the next step this becomes the real route over the roads. */}
        {routePoints.length >= 2 && (
          <Polyline
            coordinates={routePoints}
            strokeColor={colors.cyan}
            strokeWidth={4}
            lineDashPattern={[10, 8]}
          />
        )}
        {/* Each stop gets a purple pin with its number, like in the route panel. */}
        {stops.map((stop, index) => (
          <Marker key={stop.id} coordinate={stop} title={stop.name} anchor={{ x: 0.5, y: 1 }}>
            <MapPin color={colors.purple} label={`${index + 1}`} />
          </Marker>
        ))}
        {/* The end point gets an amber pin with a coffee cup. */}
        {destination && (
          <Marker coordinate={destination} title={destination.name} anchor={{ x: 0.5, y: 1 }}>
            <MapPin color={colors.amber} label="☕" />
          </Marker>
        )}
      </MapView>

      {status === 'loading' && (
        <View style={styles.banner}>
          <ActivityIndicator color={colors.cyan} />
          <Text style={styles.bannerText}>{t('locationLoading')}</Text>
        </View>
      )}

      {status === 'denied' && (
        <View style={styles.banner}>
          <Text style={styles.bannerTitle}>{t('locationPermissionTitle')}</Text>
          <Text style={styles.bannerText}>{t('locationPermissionText')}</Text>
        </View>
      )}

      {/* While you type: a blurred layer over the map. Tap it to close the keyboard. */}
      <Animated.View
        style={[StyleSheet.absoluteFill, { opacity: blurOpacity }]}
        // Only catch taps while the keyboard is open; otherwise you can use the map.
        pointerEvents={typing ? 'auto' : 'none'}
      >
        <Pressable style={StyleSheet.absoluteFill} onPress={Keyboard.dismiss}>
          <BlurView intensity={30} tint="dark" style={StyleSheet.absoluteFill} />
        </Pressable>
      </Animated.View>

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
            onChooseDestinationByAddress={chooseDestinationByAddress}
          />
        </KeyboardAvoidingView>
      )}
    </View>
  );
}

const styles = StyleSheet.create({
  container: {
    flex: 1,
    backgroundColor: colors.background,
  },
  panelContainer: {
    position: 'absolute',
    left: 0,
    right: 0,
    bottom: 0,
  },
  // A card at the bottom of the screen for messages.
  banner: {
    position: 'absolute',
    left: 16,
    right: 16,
    bottom: 48,
    padding: 16,
    borderRadius: 16,
    backgroundColor: colors.panel,
    borderWidth: 1,
    borderColor: colors.border,
    alignItems: 'center',
  },
  bannerTitle: {
    fontSize: 18,
    fontWeight: 'bold',
    color: colors.text,
    marginBottom: 4,
  },
  bannerText: {
    fontSize: 16,
    color: colors.text,
    textAlign: 'center',
    marginTop: 4,
  },
});
