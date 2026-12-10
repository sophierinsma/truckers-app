import { useEffect, useState } from 'react';
import {
  ActivityIndicator,
  Dimensions,
  Pressable,
  ScrollView,
  StyleSheet,
  Text,
  TextInput,
  View,
} from 'react-native';
import { t } from '../i18n';
import { distanceKm } from '../route/geo';
import { findTruckStops } from '../route/truckStops';
import { Coordinate, Place } from '../route/types';

type Props = {
  stops: Place[];
  destination: Place | null;
  // Where to look for truck stops: the last stop, or your location if there are no stops.
  searchCenter: Coordinate | null;
  // Looks up an address and adds it as a stop. Returns false if the address wasn't found.
  onAddStop: (address: string) => Promise<boolean>;
  onRemoveStop: (id: string) => void;
  onChooseDestination: (place: Place) => void;
};

// The panel at the bottom of the screen where you build your route.
// It has two modes: the route itself, and a list of truck stops to choose from.
export default function RoutePanel(props: Props) {
  const [mode, setMode] = useState<'route' | 'truckStops'>('route');

  if (mode === 'truckStops') {
    return (
      <TruckStopList
        searchCenter={props.searchCenter}
        onChoose={(place) => {
          props.onChooseDestination(place);
          setMode('route');
        }}
        onBack={() => setMode('route')}
      />
    );
  }

  return <RouteOverview {...props} onOpenTruckStops={() => setMode('truckStops')} />;
}

// ----- Mode 1: the route (start, stops, end point) -----

function RouteOverview(props: Props & { onOpenTruckStops: () => void }) {
  const [address, setAddress] = useState('');
  const [searching, setSearching] = useState(false);
  const [notFound, setNotFound] = useState(false);

  async function addStop() {
    if (!address.trim() || searching) return;
    setSearching(true);
    setNotFound(false);
    const found = await props.onAddStop(address.trim());
    setSearching(false);
    if (found) {
      setAddress('');
    } else {
      setNotFound(true);
    }
  }

  return (
    <View style={styles.panel}>
      <Text style={styles.title}>{t('routeTitle')}</Text>

      <ScrollView keyboardShouldPersistTaps="handled">
        {/* Start */}
        <Text style={styles.label}>{t('start')}</Text>
        <View style={styles.row}>
          <View style={[styles.dot, styles.startDot]} />
          <Text style={styles.rowText}>{t('yourLocation')}</Text>
        </View>

        {/* Stops */}
        <Text style={styles.label}>{t('stops')}</Text>
        {props.stops.length === 0 && <Text style={styles.hint}>{t('noStops')}</Text>}
        {props.stops.map((stop, index) => (
          <View key={stop.id} style={styles.row}>
            <View style={[styles.dot, styles.stopDot]}>
              <Text style={styles.dotNumber}>{index + 1}</Text>
            </View>
            <Text style={styles.rowText} numberOfLines={1}>
              {stop.name}
            </Text>
            <Pressable onPress={() => props.onRemoveStop(stop.id)} hitSlop={8}>
              <Text style={styles.link}>{t('remove')}</Text>
            </Pressable>
          </View>
        ))}

        <View style={styles.inputRow}>
          <TextInput
            style={styles.input}
            value={address}
            onChangeText={(text) => {
              setAddress(text);
              setNotFound(false);
            }}
            placeholder={t('addStopPlaceholder')}
            returnKeyType="done"
            onSubmitEditing={addStop}
          />
          <Pressable style={styles.button} onPress={addStop}>
            {searching ? (
              <ActivityIndicator color="white" />
            ) : (
              <Text style={styles.buttonText}>{t('add')}</Text>
            )}
          </Pressable>
        </View>
        {notFound && <Text style={styles.error}>{t('addressNotFound')}</Text>}

        {/* End point */}
        <Text style={styles.label}>{t('endPoint')}</Text>
        {props.destination ? (
          <View style={styles.row}>
            <View style={[styles.dot, styles.endDot]} />
            <Text style={styles.rowText} numberOfLines={1}>
              {props.destination.name}
            </Text>
            <Pressable onPress={props.onOpenTruckStops} hitSlop={8}>
              <Text style={styles.link}>{t('change')}</Text>
            </Pressable>
          </View>
        ) : (
          <Pressable style={styles.secondaryButton} onPress={props.onOpenTruckStops}>
            <Text style={styles.secondaryButtonText}>☕ {t('chooseTruckStop')}</Text>
          </Pressable>
        )}
      </ScrollView>
    </View>
  );
}

// ----- Mode 2: choose a truck stop from a list -----

function TruckStopList(props: {
  searchCenter: Coordinate | null;
  onChoose: (place: Place) => void;
  onBack: () => void;
}) {
  const [places, setPlaces] = useState<Place[] | null>(null);
  const [failed, setFailed] = useState(false);
  const latitude = props.searchCenter?.latitude;
  const longitude = props.searchCenter?.longitude;

  // Search for truck stops as soon as this list is shown.
  useEffect(() => {
    if (latitude === undefined || longitude === undefined) return;
    findTruckStops({ latitude, longitude })
      .then(setPlaces)
      .catch(() => setFailed(true));
  }, [latitude, longitude]);

  return (
    <View style={styles.panel}>
      <Pressable onPress={props.onBack} hitSlop={8}>
        <Text style={styles.link}>‹ {t('back')}</Text>
      </Pressable>
      <Text style={styles.title}>{t('truckStopsNearby')}</Text>

      {failed && <Text style={styles.error}>{t('truckStopsError')}</Text>}
      {!failed && places === null && (
        <View style={styles.row}>
          <ActivityIndicator />
          <Text style={styles.rowText}>{t('searchingTruckStops')}</Text>
        </View>
      )}
      {places?.length === 0 && <Text style={styles.hint}>{t('noTruckStops')}</Text>}

      <ScrollView>
        {places?.map((place) => (
          <Pressable key={place.id} style={styles.row} onPress={() => props.onChoose(place)}>
            <Text style={styles.rowText} numberOfLines={1}>
              ☕ {place.name}
            </Text>
            {props.searchCenter && (
              <Text style={styles.distance}>
                {distanceKm(props.searchCenter, place).toFixed(1)} km
              </Text>
            )}
          </Pressable>
        ))}
      </ScrollView>
    </View>
  );
}

const styles = StyleSheet.create({
  panel: {
    // The panel may use at most a bit more than half of the screen.
    maxHeight: Dimensions.get('window').height * 0.55,
    backgroundColor: 'white',
    borderTopLeftRadius: 20,
    borderTopRightRadius: 20,
    paddingHorizontal: 20,
    paddingTop: 16,
    paddingBottom: 32,
    shadowColor: '#000',
    shadowOpacity: 0.15,
    shadowRadius: 8,
    shadowOffset: { width: 0, height: -2 },
  },
  title: {
    fontSize: 20,
    fontWeight: 'bold',
    marginVertical: 8,
  },
  label: {
    fontSize: 13,
    fontWeight: '600',
    color: '#888',
    textTransform: 'uppercase',
    marginTop: 12,
    marginBottom: 4,
  },
  row: {
    flexDirection: 'row',
    alignItems: 'center',
    paddingVertical: 10,
    gap: 12,
  },
  rowText: {
    flex: 1,
    fontSize: 17,
  },
  hint: {
    fontSize: 15,
    color: '#888',
    paddingVertical: 6,
  },
  error: {
    fontSize: 15,
    color: '#c0392b',
    marginTop: 6,
  },
  link: {
    fontSize: 16,
    color: '#1a73e8',
  },
  distance: {
    fontSize: 15,
    color: '#888',
  },
  // Colored circles in front of each point of the route.
  dot: {
    width: 24,
    height: 24,
    borderRadius: 12,
    alignItems: 'center',
    justifyContent: 'center',
  },
  startDot: { backgroundColor: '#1a73e8' },
  stopDot: { backgroundColor: '#f39c12' },
  endDot: { backgroundColor: '#27ae60' },
  dotNumber: {
    color: 'white',
    fontWeight: 'bold',
    fontSize: 13,
  },
  inputRow: {
    flexDirection: 'row',
    gap: 8,
    marginTop: 8,
  },
  input: {
    flex: 1,
    fontSize: 16,
    borderWidth: 1,
    borderColor: '#ddd',
    borderRadius: 12,
    paddingHorizontal: 12,
    paddingVertical: 12,
  },
  button: {
    backgroundColor: '#1a73e8',
    borderRadius: 12,
    paddingHorizontal: 16,
    justifyContent: 'center',
    minWidth: 80,
    alignItems: 'center',
  },
  buttonText: {
    color: 'white',
    fontSize: 16,
    fontWeight: '600',
  },
  secondaryButton: {
    borderWidth: 1,
    borderColor: '#27ae60',
    borderRadius: 12,
    paddingVertical: 14,
    alignItems: 'center',
    marginTop: 4,
  },
  secondaryButtonText: {
    color: '#27ae60',
    fontSize: 16,
    fontWeight: '600',
  },
});
