import { MaterialCommunityIcons } from '@expo/vector-icons';
import { BlurView } from 'expo-blur';
import { LinearGradient } from 'expo-linear-gradient';
import {
  ComponentProps,
  createContext,
  ReactNode,
  useContext,
  useEffect,
  useRef,
  useState,
} from 'react';
import {
  ActivityIndicator,
  Animated,
  Dimensions,
  GestureResponderHandlers,
  PanResponder,
  Pressable,
  ScrollView,
  StyleSheet,
  Text,
  TextInput,
  View,
} from 'react-native';
import { t } from '../i18n';
import { distanceKm } from '../route/geo';
import { stopNumbers } from '../route/stops';
import { findTruckStops } from '../route/truckStops';
import { Coordinate, Place } from '../route/types';
import { colors, glow, gradients, sunset } from '../theme';
import GradientButton from './GradientButton';

type IconName = ComponentProps<typeof MaterialCommunityIcons>['name'];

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
  // Adds a break (rest stop) after the stops you already have.
  onAddBreak: (place: Place) => void;
  onAddBreakByAddress: (address: string) => Promise<boolean>;
  // Moves a stop one place earlier in the route.
  onMoveStopUp: (id: string) => void;
  // Calculates the route and starts driving. Returns false if it failed.
  onStartRoute: () => Promise<boolean>;
};

// The touch handlers for the handle at the top of the panel (see Panel below).
const DragContext = createContext<GestureResponderHandlers | null>(null);

// The largest size of the sunset glow in the corner (in points).
const MAX_SUNSET_SIZE = 240;

// How far below its place the folded card starts when it slides in (in points).
const CARD_SLIDE = 140;

// The panel at the bottom of the screen where you build your route.
// It has three modes: the route itself, choosing an end point, and choosing a break spot.
// The last two show the same list of truck stops.
//
// You can pull it down with your finger: it follows your finger, and when you let go
// far enough down it folds into a small floating card. Swipe the card up to unfold it.
export default function RoutePanel(props: Props) {
  // Folded down: only a small floating card that says "Plan route".
  const [collapsed, setCollapsed] = useState(false);

  // How far the panel and the card are moved down from their normal place.
  const panelY = useRef(new Animated.Value(0)).current;
  const cardY = useRef(new Animated.Value(0)).current;
  const panelHeight = useRef(400);

  function slide(value: Animated.Value, toValue: number, done?: () => void) {
    Animated.spring(value, { toValue, useNativeDriver: true, bounciness: 3, speed: 16 }).start(
      done,
    );
  }

  // Slide the panel all the way down, then let the card slide up.
  function collapse() {
    Animated.timing(panelY, {
      toValue: panelHeight.current,
      duration: 200,
      useNativeDriver: true,
    }).start(() => {
      cardY.setValue(CARD_SLIDE);
      setCollapsed(true);
      slide(cardY, 0);
    });
  }

  // Slide the card down, then let the panel slide up from below.
  function expand() {
    Animated.timing(cardY, { toValue: CARD_SLIDE, duration: 150, useNativeDriver: true }).start(
      () => {
        panelY.setValue(panelHeight.current);
        setCollapsed(false);
        slide(panelY, 0);
      },
    );
  }

  // Dragging the handle of the panel. A tap on the handle folds it too.
  const panelDrag = useRef(
    PanResponder.create({
      onStartShouldSetPanResponder: () => true,
      // Follow the finger, but only downwards.
      onPanResponderMove: (_, gesture) => panelY.setValue(Math.max(0, gesture.dy)),
      onPanResponderRelease: (_, gesture) => {
        const isTap = Math.abs(gesture.dy) < 5 && Math.abs(gesture.dx) < 5;
        // Fold when pulled far enough, or flicked down quickly. Otherwise spring back.
        if (isTap || gesture.dy > 100 || gesture.vy > 0.5) collapse();
        else slide(panelY, 0);
      },
      onPanResponderTerminate: () => slide(panelY, 0),
    }),
  ).current;

  // Dragging the folded card up.
  const cardDrag = useRef(
    PanResponder.create({
      onMoveShouldSetPanResponder: (_, gesture) => Math.abs(gesture.dy) > 8,
      // Follow the finger upwards (a little slower than the finger, so it feels heavy).
      onPanResponderMove: (_, gesture) => cardY.setValue(Math.min(0, gesture.dy * 0.5)),
      onPanResponderRelease: (_, gesture) => {
        if (gesture.dy < -40 || gesture.vy < -0.5) expand();
        else slide(cardY, 0);
      },
      onPanResponderTerminate: () => slide(cardY, 0),
    }),
  ).current;

  if (collapsed) {
    return (
      <Animated.View style={{ transform: [{ translateY: cardY }] }} {...cardDrag.panHandlers}>
        <CollapsedPanel
          stopCount={props.stops.length}
          hasRoute={props.stops.length > 0 || props.destination !== null}
          onExpand={expand}
        />
      </Animated.View>
    );
  }

  return (
    <Animated.View
      style={{ transform: [{ translateY: panelY }] }}
      onLayout={(event) => (panelHeight.current = event.nativeEvent.layout.height)}
    >
      <DragContext.Provider value={panelDrag.panHandlers}>
        <PanelContent {...props} />
      </DragContext.Provider>
    </Animated.View>
  );
}

// ----- Folded down: a small floating glass card -----

function CollapsedPanel(props: { stopCount: number; hasRoute: boolean; onExpand: () => void }) {
  return (
    <View style={styles.collapsed}>
      <GlassBackground light />
      <Pressable style={styles.collapsedText} onPress={props.onExpand}>
        <View style={[styles.titleRow, styles.collapsedTitleRow]}>
          <View style={styles.titleBarSmall} />
          <Text style={styles.collapsedTitle}>{t('routeTitle')}</Text>
        </View>
        {props.stopCount > 0 && (
          <Text style={styles.hint}>{t('stopsCount', { count: props.stopCount })}</Text>
        )}
      </Pressable>
      <GradientButton gradient={gradients.cyan} onPress={props.onExpand} small>
        <View style={styles.smallButtonContent}>
          <MaterialCommunityIcons
            name={props.hasRoute ? 'pencil-outline' : 'plus'}
            size={16}
            color={colors.textOnAccent}
          />
          <Text style={styles.smallButtonText}>
            {props.hasRoute ? t('editRoute') : t('addStops')}
          </Text>
        </View>
      </GradientButton>
    </View>
  );
}

// ----- Unfolded: the full panel, in one of its three modes -----

function PanelContent(props: Props) {
  const [mode, setMode] = useState<'route' | 'endPoint' | 'break'>('route');

  if (mode === 'endPoint') {
    return (
      <TruckStopList
        title={t('truckStopsNearby')}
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

  if (mode === 'break') {
    return (
      <TruckStopList
        title={t('chooseBreakSpot')}
        searchCenter={props.searchCenter}
        onChoose={(place) => {
          props.onAddBreak(place);
          setMode('route');
        }}
        onChooseByAddress={async (address) => {
          const found = await props.onAddBreakByAddress(address);
          if (found) setMode('route');
          return found;
        }}
        onBack={() => setMode('route')}
      />
    );
  }

  return (
    <RouteOverview
      {...props}
      onOpenTruckStops={() => setMode('endPoint')}
      onOpenBreakSpots={() => setMode('break')}
    />
  );
}

// ----- Building blocks -----

// The dark card the panel is made of, with the little handle at the top.
// Top right there's a retro sunset glow, where later a sunset image can go.
function Panel({ children }: { children: ReactNode }) {
  // The touch handlers that let you pull the panel down by its handle.
  const dragHandlers = useContext(DragContext);

  return (
    <View style={styles.panel}>
      <GlassBackground />
      <View style={styles.handleArea} {...dragHandlers}>
        <View style={styles.handle} />
      </View>
      {children}
    </View>
  );
}

// Frosted glass: the map behind shows through, blurred and darkened,
// with the retro sunset glow in the top right corner.
// `light` is a clearer version for the small floating card: more of the map shows
// through, with a soft shine at the top, like a piece of glass.
function GlassBackground({ light }: { light?: boolean }) {
  // The sunset (only on the big panel) is drawn in a square in the top right corner.
  // A square, so the diagonal fades out exactly at its edges, and never taller
  // than the glass itself, otherwise the glass would cut it off.
  const [height, setHeight] = useState(0);
  const side = Math.min(height, MAX_SUNSET_SIZE);

  return (
    <View
      style={[styles.panelBackground, light && styles.panelBackgroundRounded]}
      pointerEvents="none"
      onLayout={(event) => setHeight(event.nativeEvent.layout.height)}
    >
      <BlurView intensity={light ? 30 : 40} tint="dark" style={StyleSheet.absoluteFill} />
      <View
        style={[
          StyleSheet.absoluteFill,
          { backgroundColor: light ? colors.panelGlassLight : colors.panelGlass },
        ]}
      />
      {/* A soft shine at the top, like light on glass. Stronger on the small card. */}
      <LinearGradient
        colors={[light ? 'rgba(255,255,255,0.14)' : 'rgba(255,255,255,0.07)', 'rgba(255,255,255,0)']}
        style={light ? StyleSheet.absoluteFill : styles.shine}
      />
      {/* The diagonal gradient fades the sunset out towards the bottom left,
          and is invisible along every edge, so it never looks cut off. */}
      {!light && side > 0 && (
        <LinearGradient
          colors={sunset.colors}
          locations={sunset.locations}
          start={{ x: 0, y: 1 }}
          end={{ x: 1, y: 0 }}
          style={[styles.sunset, { width: side, height: side }]}
        />
      )}
    </View>
  );
}

// A big italic title with a cyan bar in front of it, like in the design.
function Title({ children }: { children: string }) {
  return (
    <View style={styles.titleRow}>
      <View style={styles.titleBar} />
      <Text style={styles.title}>{children}</Text>
    </View>
  );
}

// A round colored icon, used in front of each point of the route.
// With `glowing`, it gets a neon glow in its own color.
function RoundIcon(props: { color: string; glowing?: boolean; children: ReactNode }) {
  return (
    <View
      style={[styles.roundIcon, { backgroundColor: props.color }, props.glowing && glow(props.color)]}
    >
      {props.children}
    </View>
  );
}

// The background of a pill: a light, see-through layer with a soft shine at the top,
// like glass. It's a separate layer, so the glow of the icon on top isn't cut off.
function PillBackground() {
  return (
    <View style={styles.pillBackground} pointerEvents="none">
      <LinearGradient
        colors={['rgba(255,255,255,0.12)', 'rgba(255,255,255,0.02)']}
        style={StyleSheet.absoluteFill}
      />
    </View>
  );
}

// A pill-shaped row: an icon, a text, and optionally a small action on the right.
function PillRow(props: {
  icon: ReactNode;
  text: string;
  action?: { label: string; onPress: () => void };
  // Small icon buttons on the right, e.g. move up and remove.
  buttons?: ReactNode;
}) {
  return (
    <View style={styles.pill}>
      <PillBackground />
      {props.icon}
      <Text style={styles.pillText} numberOfLines={1}>
        {props.text}
      </Text>
      {props.action && (
        <Pressable onPress={props.action.onPress} hitSlop={8}>
          <Text style={styles.link}>{props.action.label}</Text>
        </Pressable>
      )}
      {props.buttons}
    </View>
  );
}

// ----- Mode 1: the route (start, stops, end point) -----

// A small round icon button, used to move or remove a stop.
function IconButton(props: { icon: IconName; onPress: () => void }) {
  return (
    <Pressable onPress={props.onPress} hitSlop={6} style={styles.iconButton}>
      <MaterialCommunityIcons name={props.icon} size={20} color={colors.textMuted} />
    </Pressable>
  );
}

function RouteOverview(
  props: Props & { onOpenTruckStops: () => void; onOpenBreakSpots: () => void },
) {
  const numbers = stopNumbers(props.stops);

  return (
    <Panel>
      <Title>{t('routeTitle')}</Title>

      {/* The negative margin + padding give the glow of the icons room, so it isn't cut off. */}
      <ScrollView
        keyboardShouldPersistTaps="handled"
        keyboardDismissMode="on-drag"
        style={styles.scroll}
        contentContainerStyle={styles.scrollContent}
      >
        {/* Start */}
        <Text style={styles.label}>{t('start')}</Text>
        <PillRow
          icon={
            <RoundIcon color={colors.cyan} glowing>
              <MaterialCommunityIcons
                name="navigation-variant-outline"
                size={18}
                color={colors.textOnAccent}
              />
            </RoundIcon>
          }
          text={t('yourLocation')}
        />

        {/* Stops */}
        <Text style={styles.label}>{t('stops')}</Text>
        {props.stops.length === 0 && <Text style={styles.hint}>{t('noStops')}</Text>}
        {props.stops.map((stop, index) => (
          <PillRow
            key={stop.id}
            icon={
              stop.kind === 'break' ? (
                <RoundIcon color={colors.cyan}>
                  <MaterialCommunityIcons name="pause" size={20} color={colors.textOnAccent} />
                </RoundIcon>
              ) : (
                <RoundIcon color={colors.purple}>
                  <Text style={styles.iconNumber}>{numbers[index]}</Text>
                </RoundIcon>
              )
            }
            text={stop.kind === 'break' ? `${t('breakLabel')} · ${stop.name}` : stop.name}
            buttons={
              <>
                {index > 0 && (
                  <IconButton icon="arrow-up" onPress={() => props.onMoveStopUp(stop.id)} />
                )}
                <IconButton icon="close" onPress={() => props.onRemoveStop(stop.id)} />
              </>
            }
          />
        ))}
        <AddressInput
          placeholder={t('addStopPlaceholder')}
          buttonText={t('add')}
          onSubmit={props.onAddStop}
        />
        <Pressable style={styles.addBreak} onPress={props.onOpenBreakSpots}>
          <MaterialCommunityIcons name="pause-circle-outline" size={22} color={colors.cyan} />
          <Text style={styles.addBreakText}>{t('addBreak')}</Text>
        </Pressable>

        {/* End point */}
        <Text style={styles.label}>{t('endPoint')}</Text>
        {props.destination ? (
          <PillRow
            icon={
              <RoundIcon color={colors.amber}>
                <MaterialCommunityIcons
                  name="coffee-outline"
                  size={18}
                  color={colors.textOnAccent}
                />
              </RoundIcon>
            }
            text={props.destination.name}
            action={{ label: t('change'), onPress: props.onOpenTruckStops }}
          />
        ) : (
          <GradientButton gradient={gradients.amber} onPress={props.onOpenTruckStops}>
            <View style={styles.buttonContent}>
              <MaterialCommunityIcons
                name="coffee-outline"
                size={24}
                color={colors.textOnAccent}
              />
              <Text style={styles.bigButtonText}>{t('chooseTruckStop')}</Text>
            </View>
          </GradientButton>
        )}

        {/* Start the route, once there is somewhere to go. */}
        {(props.stops.length > 0 || props.destination) && (
          <StartButton onStart={props.onStartRoute} />
        )}
      </ScrollView>
    </Panel>
  );
}

function StartButton({ onStart }: { onStart: () => Promise<boolean> }) {
  const [busy, setBusy] = useState(false);
  const [failed, setFailed] = useState(false);

  async function start() {
    if (busy) return;
    setBusy(true);
    setFailed(false);
    const ok = await onStart();
    setBusy(false);
    if (!ok) setFailed(true);
  }

  return (
    <View style={styles.startArea}>
      <GradientButton gradient={gradients.cyan} onPress={start}>
        <View style={styles.buttonContent}>
          {busy ? (
            <ActivityIndicator color={colors.textOnAccent} />
          ) : (
            <MaterialCommunityIcons name="navigation-variant" size={24} color={colors.textOnAccent} />
          )}
          <Text style={styles.bigButtonText}>{t('startRoute')}</Text>
        </View>
      </GradientButton>
      {failed && <Text style={styles.error}>{t('routeError')}</Text>}
    </View>
  );
}

// ----- Mode 2: choose a truck stop from a list -----

function TruckStopList(props: {
  title: string;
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
    <Panel>
      <Pressable onPress={props.onBack} hitSlop={8} style={styles.backRow}>
        <MaterialCommunityIcons name="chevron-left" size={22} color={colors.cyan} />
        <Text style={styles.link}>{t('back')}</Text>
      </Pressable>
      <Title>{props.title}</Title>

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
        <View style={styles.loadingRow}>
          <ActivityIndicator color={colors.cyan} />
          <Text style={styles.hint}>{t('searchingTruckStops')}</Text>
        </View>
      )}
      {places?.length === 0 && <Text style={styles.hint}>{t('noTruckStops')}</Text>}

      <ScrollView style={styles.scroll} contentContainerStyle={styles.scrollContent}>
        {places?.map((place) => (
          <Pressable key={place.id} onPress={() => props.onChoose(place)}>
            <View style={styles.pill}>
              <PillBackground />
              <RoundIcon color={colors.amber}>
                <MaterialCommunityIcons
                  name="coffee-outline"
                  size={18}
                  color={colors.textOnAccent}
                />
              </RoundIcon>
              <Text style={styles.pillText} numberOfLines={1}>
                {place.name}
              </Text>
              {props.searchCenter && (
                <Text style={styles.distance}>
                  {distanceKm(props.searchCenter, place).toFixed(1)} km
                </Text>
              )}
            </View>
          </Pressable>
        ))}
      </ScrollView>
    </Panel>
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
        <View style={styles.input}>
          <MaterialCommunityIcons name="map-marker-outline" size={22} color={colors.textMuted} />
          <TextInput
            style={styles.inputText}
            value={address}
            onChangeText={(text) => {
              setAddress(text);
              setNotFound(false);
            }}
            placeholder={props.placeholder}
            placeholderTextColor={colors.textMuted}
            keyboardAppearance="dark"
            autoCapitalize="words"
            returnKeyType="done"
            onSubmitEditing={submit}
          />
        </View>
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
    borderTopLeftRadius: 28,
    borderTopRightRadius: 28,
    borderTopWidth: 1,
    borderLeftWidth: 1,
    borderRightWidth: 1,
    borderColor: colors.border,
    paddingHorizontal: 20,
    paddingTop: 6,
    paddingBottom: 20,
  },
  panelBackground: {
    ...StyleSheet.absoluteFill,
    borderTopLeftRadius: 28,
    borderTopRightRadius: 28,
    overflow: 'hidden',
  },
  // The shine on the big panel: only the top part, so the panel stays readable.
  shine: {
    position: 'absolute',
    top: 0,
    left: 0,
    right: 0,
    height: 160,
  },
  sunset: {
    position: 'absolute',
    top: 0,
    right: 0,
  },
  // A bigger invisible area around the handle, so it's easy to grab.
  handleArea: {
    alignSelf: 'stretch',
    alignItems: 'center',
    paddingTop: 4,
    paddingBottom: 14,
  },
  handle: {
    width: 44,
    height: 5,
    borderRadius: 3,
    backgroundColor: 'rgba(255,255,255,0.35)',
  },
  panelBackgroundRounded: {
    borderRadius: 24,
  },
  collapsed: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 12,
    marginHorizontal: 12,
    marginBottom: 12,
    paddingVertical: 12,
    paddingRight: 12,
    paddingLeft: 18,
    borderRadius: 24,
    borderWidth: 1,
    borderColor: colors.glassBorder,
  },
  collapsedText: {
    flex: 1,
  },
  collapsedTitleRow: {
    gap: 10,
    marginBottom: 0,
  },
  collapsedTitle: {
    fontSize: 20,
    fontWeight: '800',
    fontStyle: 'italic',
    color: colors.text,
  },
  titleBarSmall: {
    width: 4,
    height: 22,
    borderRadius: 2,
    backgroundColor: colors.cyan,
  },
  titleRow: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 12,
    marginBottom: 8,
  },
  titleBar: {
    width: 5,
    height: 30,
    borderRadius: 3,
    backgroundColor: colors.cyan,
  },
  title: {
    fontSize: 28,
    fontWeight: '800',
    fontStyle: 'italic',
    color: colors.text,
  },
  label: {
    fontSize: 14,
    fontWeight: '700',
    color: colors.textMuted,
    textTransform: 'uppercase',
    letterSpacing: 2,
    marginTop: 16,
    marginBottom: 8,
  },
  hint: {
    fontSize: 15,
    color: colors.textMuted,
    marginBottom: 4,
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
  retry: {
    marginTop: 8,
  },
  spacer: {
    height: 8,
  },
  distance: {
    fontSize: 15,
    color: colors.textMuted,
  },
  backRow: {
    flexDirection: 'row',
    alignItems: 'center',
    marginBottom: 8,
  },
  loadingRow: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 10,
  },
  scroll: {
    marginHorizontal: -12,
  },
  scrollContent: {
    paddingHorizontal: 12,
  },
  startArea: {
    marginTop: 20,
  },
  // A pill-shaped row with a border, e.g. "Your location".
  pill: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 12,
    borderWidth: 1,
    borderColor: colors.glassBorder,
    borderRadius: 999,
    paddingVertical: 8,
    paddingLeft: 8,
    paddingRight: 16,
    marginBottom: 8,
  },
  pillBackground: {
    ...StyleSheet.absoluteFill,
    borderRadius: 999,
    overflow: 'hidden',
  },
  pillText: {
    flex: 1,
    fontSize: 18,
    color: colors.text,
  },
  iconButton: {
    width: 32,
    height: 32,
    borderRadius: 16,
    alignItems: 'center',
    justifyContent: 'center',
    backgroundColor: colors.panel,
  },
  addBreak: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'center',
    gap: 8,
    borderWidth: 1,
    borderColor: colors.cyan,
    borderRadius: 999,
    paddingVertical: 12,
    marginTop: 10,
  },
  addBreakText: {
    color: colors.cyan,
    fontSize: 16,
    fontWeight: '600',
  },
  roundIcon: {
    width: 36,
    height: 36,
    borderRadius: 18,
    alignItems: 'center',
    justifyContent: 'center',
  },
  iconNumber: {
    color: colors.textOnAccent,
    fontWeight: 'bold',
    fontSize: 16,
  },
  inputRow: {
    flexDirection: 'row',
    gap: 10,
  },
  input: {
    flex: 1,
    flexDirection: 'row',
    alignItems: 'center',
    gap: 8,
    backgroundColor: colors.input,
    borderWidth: 1,
    borderColor: colors.border,
    borderRadius: 999,
    paddingHorizontal: 14,
  },
  inputText: {
    flex: 1,
    fontSize: 16,
    color: colors.text,
    paddingVertical: 14,
  },
  button: {
    minWidth: 96,
  },
  buttonText: {
    color: colors.textOnAccent,
    fontSize: 17,
    fontWeight: 'bold',
  },
  buttonContent: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 10,
    paddingVertical: 4,
  },
  smallButtonContent: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 6,
  },
  smallButtonText: {
    color: colors.textOnAccent,
    fontSize: 15,
    fontWeight: 'bold',
  },
  bigButtonText: {
    color: colors.textOnAccent,
    fontSize: 18,
    fontWeight: 'bold',
  },
});
