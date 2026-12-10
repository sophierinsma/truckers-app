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
import { colors, gradients } from '../theme';
import GradientButton from './GradientButton';

type Props = {
  stops: Place[];
  destination: Place | null;
  // Where to look for truck stops: the last stop, or your location if there are no stops.
  searchCenter: Coordinate | null;
  // Looks up an address and adds it as a stop. Returns false if the address wasn't found.
  onAddStop: (address: string) => Promise<boolean>;
  onRemoveStop: (id: string) => void;
  onChooseDestination: (place: Place) => void;
  // Looks up a name or address and uses it as the end point. Returns false if not found.
  onChooseDestinationByAddress: (address: string) => Promise<boolean>;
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
        onChooseByAddress={async (address) => {
          const found = await props.onChooseDestinationByAddress(address);
          if (found) setMode('route');
          return found;
        }}
        onBack={() => setMode('route')}
      />
    );
  }

  return <RouteOverview {...props} onOpenTruckStops={() => setMode('truckStops')} />;
}

// ----- Mode 1: the route (start, stops, end point) -----

function RouteOverview(props: Props & { onOpenTruckStops: () => void }) {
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

        <AddressInput
          placeholder={t('addStopPlaceholder')}
          buttonText={t('add')}
          onSubmit={props.onAddStop}
        />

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
          <GradientButton
            gradient={gradients.amber}
            onPress={props.onOpenTruckStops}
            style={styles.wideButton}
          >
            <Text style={styles.buttonText}>☕ {t('chooseTruckStop')}</Text>
          </GradientButton>
        )}
      </ScrollView>
    </View>
  );
}

// ----- Mode 2: choose a truck stop from a list -----

function TruckStopList(props: {
  searchCenter: Coordinate | null;
  onChoose: (place: Place) => void;
  onChooseByAddress: (address: string) => Promise<boolean>;
  onBack: () => void;
}) {
  const [places, setPlaces] = useState<Place[] | null>(null);
  const [failed, setFailed] = useState(false);
  const latitude = props.searchCenter?.latitude;
  const longitude = props.searchCenter?.longitude;

  // Counts the attempts; changing it starts a new search (used by "Try again").
  const [attempt, setAttempt] = useState(0);

  // Search for truck stops as soon as this list is shown.
  useEffect(() => {
    if (latitude === undefined || longitude === undefined) return;
    setFailed(false);
    setPlaces(null);
    findTruckStops({ latitude, longitude })
      .then(setPlaces)
      .catch(() => setFailed(true));
  }, [latitude, longitude, attempt]);

  return (
    <View style={styles.panel}>
      <Pressable onPress={props.onBack} hitSlop={8}>
        <Text style={styles.link}>‹ {t('back')}</Text>
      </Pressable>
      <Text style={styles.title}>{t('truckStopsNearby')}</Text>

      {/* For places that aren't in the list: type the name or address yourself. */}
      <AddressInput
        placeholder={t('endPointPlaceholder')}
        buttonText={t('choose')}
        onSubmit={props.onChooseByAddress}
      />
      <View style={styles.spacer} />

      {failed && (
        <>
          <Text style={styles.error}>{t('truckStopsError')}</Text>
          <Pressable onPress={() => setAttempt(attempt + 1)} hitSlop={8}>
            <Text style={[styles.link, styles.retry]}>{t('tryAgain')}</Text>
          </Pressable>
        </>
      )}
      {!failed && places === null && (
        <View style={styles.row}>
          <ActivityIndicator color={colors.cyan} />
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

// ----- A text field with a button, for typing an address -----

function AddressInput(props: {
  placeholder: string;
  buttonText: string;
  // Returns false if the address wasn't found.
  onSubmit: (address: string) => Promise<boolean>;
}) {
  const [address, setAddress] = useState('');
  const [searching, setSearching] = useState(false);
  const [notFound, setNotFound] = useState(false);

  async function submit() {
    if (!address.trim() || searching) return;
    setSearching(true);
    setNotFound(false);
    const found = await props.onSubmit(address.trim());
    setSearching(false);
    if (found) {
      setAddress('');
    } else {
      setNotFound(true);
    }
  }

  return (
    <>
      <View style={styles.inputRow}>
        <TextInput
          style={styles.input}
          value={address}
          onChangeText={(text) => {
            setAddress(text);
            setNotFound(false);
          }}
          placeholder={props.placeholder}
          placeholderTextColor={colors.textMuted}
          keyboardAppearance="dark"
          returnKeyType="done"
          onSubmitEditing={submit}
        />
        <GradientButton gradient={gradients.cyan} onPress={submit} style={styles.button}>
          {searching ? (
            <ActivityIndicator color={colors.textOnAccent} />
          ) : (
            <Text style={styles.buttonText}>{props.buttonText}</Text>
          )}
        </GradientButton>
      </View>
      {notFound && <Text style={styles.error}>{t('addressNotFound')}</Text>}
    </>
  );
}

const styles = StyleSheet.create({
  panel: {
    // The panel may use at most a bit more than half of the screen.
    maxHeight: Dimensions.get('window').height * 0.55,
    backgroundColor: colors.panel,
    borderTopLeftRadius: 28,
    borderTopRightRadius: 28,
    borderTopWidth: 2,
    borderColor: colors.border,
    paddingHorizontal: 20,
    paddingTop: 16,
    paddingBottom: 32,
  },
  title: {
    fontSize: 20,
    fontWeight: 'bold',
    color: colors.text,
    marginVertical: 8,
  },
  label: {
    fontSize: 13,
    fontWeight: '600',
    color: colors.textMuted,
    textTransform: 'uppercase',
    letterSpacing: 1,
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
    color: colors.text,
  },
  hint: {
    fontSize: 15,
    color: colors.textMuted,
    paddingVertical: 6,
  },
  error: {
    fontSize: 15,
    color: colors.error,
    marginTop: 6,
  },
  link: {
    fontSize: 16,
    color: colors.cyan,
  },
  distance: {
    fontSize: 15,
    color: colors.textMuted,
  },
  // Colored circles in front of each point of the route.
  dot: {
    width: 24,
    height: 24,
    borderRadius: 12,
    alignItems: 'center',
    justifyContent: 'center',
  },
  startDot: { backgroundColor: colors.cyan },
  stopDot: { backgroundColor: colors.purple },
  endDot: { backgroundColor: colors.amber },
  dotNumber: {
    color: colors.textOnAccent,
    fontWeight: 'bold',
    fontSize: 13,
  },
  retry: {
    marginTop: 8,
  },
  spacer: {
    height: 8,
  },
  inputRow: {
    flexDirection: 'row',
    gap: 8,
    marginTop: 8,
  },
  input: {
    flex: 1,
    fontSize: 16,
    color: colors.text,
    backgroundColor: colors.input,
    borderWidth: 1,
    borderColor: colors.border,
    borderRadius: 24,
    paddingHorizontal: 12,
    paddingVertical: 12,
  },
  button: {
    minWidth: 96,
  },
  buttonText: {
    color: colors.textOnAccent,
    fontSize: 16,
    fontWeight: 'bold',
  },
  wideButton: {
    marginTop: 4,
  },
});
