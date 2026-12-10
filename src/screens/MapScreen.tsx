import * as Location from 'expo-location';
import { useEffect, useMemo, useRef, useState } from 'react';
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
import DriveBar from '../components/DriveBar';
import RoutePanel from '../components/RoutePanel';
import TruckMarker from '../components/TruckMarker';
import { t } from '../i18n';
import { searchPlace } from '../route/placeSearch';
import { calculateRoute, Route } from '../route/routing';
import { cumulativeKm, positionAt, SIMULATED_SPEED_KMH, SPEED_UP } from '../route/simulation';
import { stopNumbers } from '../route/stops';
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

// How often the simulated truck moves (in milliseconds).
const TICK_MS = 200;

type Props = {
  // Tells the app when driving starts or stops (the tab bar hides while driving).
  onDrivingChange: (driving: boolean) => void;
  // Called once the map knows where you are (or that it may not know), so the
  // loading screen can go away.
  onReady?: () => void;
};

export default function MapScreen({ onDrivingChange, onReady }: Props) {
  const [status, setStatus] = useState<Status>('loading');
  const [myLocation, setMyLocation] = useState<Coordinate | null>(null);
  const [stops, setStops] = useState<Place[]>([]);
  const [destination, setDestination] = useState<Place | null>(null);
  const [typing, setTyping] = useState(false);
  const mapRef = useRef<MapView>(null);

  // The calculated route, and how far the (simulated) truck has driven along it.
  const [route, setRoute] = useState<Route | null>(null);
  const [drivenKm, setDrivenKm] = useState(0);
  const driving = route !== null;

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

    findLocation()
      .catch(() => setStatus('denied'))
      .finally(() => onReady?.());
  }, []);

  // How tall the route panel is, so the map can keep the route out from under it.
  const [panelHeight, setPanelHeight] = useState(0);

  // Every time the route changes, zoom the map so that every point is visible
  // in the part of the screen above the panel.
  useEffect(() => {
    const points = [...stops, ...(destination ? [destination] : [])];
    if (points.length === 0 || driving) return;
    const all = myLocation ? [myLocation, ...points] : points;
    mapRef.current?.fitToCoordinates(all, {
      edgePadding: { top: 100, right: 50, bottom: panelHeight + 40, left: 50 },
      animated: true,
    });
  }, [stops, destination, myLocation, panelHeight, driving]);

  // Look up a name or address (see src/route/placeSearch.ts).
  // Search near the last stop, or near you if there are no stops yet.
  function findAddress(text: string): Promise<Place | null> {
    const near = stops.length > 0 ? stops[stops.length - 1] : myLocation;
    return searchPlace(text, near);
  }

  async function addStop(address: string): Promise<boolean> {
    const stop = await findAddress(address);
    if (!stop) return false;
    setStops([...stops, stop]);
    return true;
  }

  // A break is a stop too, but marked as a break.
  function addBreak(place: Place) {
    setStops([...stops, { ...place, id: `${place.id}/${Date.now()}`, kind: 'break' }]);
  }

  async function addBreakByAddress(address: string): Promise<boolean> {
    const place = await findAddress(address);
    if (!place) return false;
    addBreak(place);
    return true;
  }

  // Use a typed name or address as the end point, for places that aren't in the truck stop list.
  async function chooseDestinationByAddress(address: string): Promise<boolean> {
    const place = await findAddress(address);
    if (!place) return false;
    setDestination(place);
    return true;
  }

  function removeStop(id: string) {
    setStops(stops.filter((stop) => stop.id !== id));
  }

  // Move a stop one place earlier in the route (swap it with the one before it).
  function moveStopUp(id: string) {
    const index = stops.findIndex((stop) => stop.id === id);
    if (index <= 0) return;
    const newStops = [...stops];
    [newStops[index - 1], newStops[index]] = [newStops[index], newStops[index - 1]];
    setStops(newStops);
  }

  // ----- Driving -----

  // Calculate the route over the roads and start driving. Returns false if it failed.
  async function startRoute(): Promise<boolean> {
    if (!myLocation) return false;
    const points = [myLocation, ...stops, ...(destination ? [destination] : [])];
    try {
      const newRoute = await calculateRoute(points);
      setDrivenKm(0);
      setRoute(newRoute);
      onDrivingChange(true);
      return true;
    } catch (error) {
      console.warn(`Route failed: ${String(error)}`);
      return false;
    }
  }

  function stopRoute() {
    setRoute(null);
    onDrivingChange(false);
  }

  // The km of the route at each point, so we can find where the truck is.
  const routeKm = useMemo(() => (route ? cumulativeKm(route.path) : []), [route]);
  const totalKm = routeKm.length > 0 ? routeKm[routeKm.length - 1] : 0;
  const arrived = driving && drivenKm >= totalKm;
  const truckPosition = route ? positionAt(route.path, routeKm, drivenKm) : myLocation;

  // While driving, move the truck a little bit every tick (simulation for testing).
  useEffect(() => {
    if (!driving || arrived) return;
    const kmPerTick = (SIMULATED_SPEED_KMH * SPEED_UP * TICK_MS) / 3_600_000;
    const timer = setInterval(() => setDrivenKm((km) => km + kmPerTick), TICK_MS);
    return () => clearInterval(timer);
  }, [driving, arrived]);

  // The map follows the truck while driving.
  useEffect(() => {
    if (!driving || !truckPosition) return;
    mapRef.current?.animateToRegion(
      { ...truckPosition, latitudeDelta: 0.012, longitudeDelta: 0.012 },
      TICK_MS,
    );
  }, [driving, truckPosition?.latitude, truckPosition?.longitude]);

  // How much is left: the same share of the time as of the distance.
  const remainingKm = Math.max(0, totalKm - drivenKm);
  const remainingMin = route && totalKm > 0 ? (route.durationMin * remainingKm) / totalKm : 0;

  // The number of each customer stop (breaks are skipped).
  const numbers = stopNumbers(stops);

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
        {/* The route over the roads: a wide soft line under a sharp one, for a neon glow. */}
        {route && (
          <Polyline
            coordinates={route.path}
            strokeColor="rgba(51,227,252,0.3)"
            strokeWidth={14}
          />
        )}
        {route && <Polyline coordinates={route.path} strokeColor={colors.cyan} strokeWidth={5} />}
        {/* Before you start: a dashed straight line connecting the points. */}
        {!route && routePoints.length >= 2 && (
          <Polyline
            coordinates={routePoints}
            strokeColor={colors.cyan}
            strokeWidth={4}
            lineDashPattern={[10, 8]}
          />
        )}
        {/* Each stop gets a purple pin with its number, like in the route panel. */}
        {/* Breaks get a cyan pin with a pause sign. */}
        {stops.map((stop, index) => (
          <Marker key={stop.id} coordinate={stop} title={stop.name} anchor={{ x: 0.5, y: 1 }}>
            {stop.kind === 'break' ? (
              <MapPin color={colors.cyan} icon="pause" />
            ) : (
              <MapPin color={colors.purple} label={`${numbers[index]}`} />
            )}
          </Marker>
        ))}
        {/* The end point gets an amber pin with a coffee cup. */}
        {destination && (
          <Marker coordinate={destination} title={destination.name} anchor={{ x: 0.5, y: 1 }}>
            <MapPin color={colors.amber} label="☕" />
          </Marker>
        )}
        {/* Your own truck: where you are, or where the simulated truck is while driving.
            Drawn last, so it's on top of everything. */}
        {truckPosition && (
          <Marker coordinate={truckPosition} anchor={{ x: 0.5, y: 0.5 }}>
            <TruckMarker />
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

      {status === 'ready' && !driving && (
        // Moves the panel up when the keyboard opens, so you can see what you type.
        <KeyboardAvoidingView
          style={styles.panelContainer}
          behavior={Platform.OS === 'ios' ? 'padding' : undefined}
        >
          {/* onLayout tells us how tall the panel is, so the map can zoom around it. */}
          <View onLayout={(event) => setPanelHeight(event.nativeEvent.layout.height)}>
            <RoutePanel
              stops={stops}
              destination={destination}
              searchCenter={searchCenter}
              onAddStop={addStop}
              onRemoveStop={removeStop}
              onChooseDestination={setDestination}
              onAddBreak={addBreak}
              onAddBreakByAddress={addBreakByAddress}
              onMoveStopUp={moveStopUp}
              onChooseDestinationByAddress={chooseDestinationByAddress}
              onStartRoute={startRoute}
            />
          </View>
        </KeyboardAvoidingView>
      )}

      {driving && (
        <DriveBar
          remainingKm={remainingKm}
          remainingMin={remainingMin}
          arrived={arrived}
          onStop={stopRoute}
        />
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
