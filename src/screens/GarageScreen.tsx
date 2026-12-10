import { MaterialCommunityIcons } from '@expo/vector-icons';
import { LinearGradient } from 'expo-linear-gradient';
import { ComponentProps, ReactNode, useEffect, useMemo, useState } from 'react';
import { Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import GradientButton from '../components/GradientButton';
import Truck3D from '../components/Truck3D';
import { Glass, Screen, Tag } from '../components/ui';
import { t } from '../i18n';
import { TranslationKey } from '../i18n/translations';
import { previewLightColors, previewPaints, previewStripeColors } from '../mock/previewData';
import {
  defaultGarageChoices,
  GarageChoices,
  loadGarageChoices,
  saveGarageChoices,
} from '../storage/garage';
import { TruckLook } from '../three/loadTruck';
import { Livery } from '../three/livery';
import { Accessory } from '../three/truckExtras';
import { colors, gradients, type } from '../theme';

type IconName = ComponentProps<typeof MaterialCommunityIcons>['name'];

type Category = 'paint' | 'livery' | 'accessories' | 'lights' | 'wheels';

// The categories of parts you can change, with their icons.
const CATEGORIES: [Category, IconName][] = [
  ['paint', 'spray'],
  ['livery', 'palette-swatch-outline'],
  ['accessories', 'star-four-points-outline'],
  ['lights', 'lightbulb-outline'],
  ['wheels', 'tire'],
];

const LIVERIES: [Livery, TranslationKey][] = [
  ['none', 'liveryNone'],
  ['stripes', 'liveryStripes'],
  ['flames', 'liveryFlames'],
  ['blotches', 'liveryBlotches'],
];

const ACCESSORIES: [Accessory, IconName, TranslationKey][] = [
  ['horns', 'bullhorn-outline', 'horns'],
  ['beacon', 'alarm-light-outline', 'beacon'],
  ['lightBar', 'car-light-high', 'lightBar'],
  ['sunVisor', 'sunglasses', 'sunVisor'],
  ['exhausts', 'smoke', 'exhausts'],
  ['bullBar', 'shield-car', 'bullBar'],
  ['spoiler', 'weather-windy', 'spoiler'],
];

const LIGHT_NAMES: Record<string, TranslationKey> = {
  warm: 'lightWarm',
  cold: 'lightCold',
  white: 'lightWhite',
  blue: 'lightBlue',
};

// PREVIEW: the garage, where you customize your truck. Nothing is saved yet.
export default function GarageScreen() {
  const [category, setCategory] = useState<Category>('paint');

  // Everything you can choose (numbers point into the lists in previewData).
  const [choices, setChoices] = useState<GarageChoices>(defaultGarageChoices);
  // What was saved last, to know whether there are unsaved changes.
  const [saved, setSaved] = useState<GarageChoices>(defaultGarageChoices);
  const [justSaved, setJustSaved] = useState(false);
  const { cabPaint, trailerPaint, livery, stripeColor, accessories, light } = choices;

  // When the garage opens, load what you saved before.
  useEffect(() => {
    loadGarageChoices().then((loaded) => {
      setChoices(loaded);
      setSaved(loaded);
    });
  }, []);

  // Change one choice, e.g. change({ livery: 'flames' }).
  function change(update: Partial<GarageChoices>) {
    setChoices((current) => ({ ...current, ...update }));
    setJustSaved(false);
  }

  const setCabPaint = (index: number) => change({ cabPaint: index });
  const setLivery = (value: Livery) => change({ livery: value });
  const setStripeColor = (index: number) => change({ stripeColor: index });
  const setLight = (value: number | null) => change({ light: value });

  const hasChanges = JSON.stringify(choices) !== JSON.stringify(saved);

  async function save() {
    await saveGarageChoices(choices);
    setSaved(choices);
    setJustSaved(true);
  }

  // For now there's only the tractor to paint. When we add a trailer, the garage
  // gets a Truck/Trailer switch again (trailerPaint is already saved for that).
  const paint = cabPaint;
  const setPaint = setCabPaint;
  const chosen = previewPaints[paint];

  // All choices together, for the 3D truck.
  const look: TruckLook = useMemo(
    () => ({
      cab: { color: previewPaints[cabPaint].color, metallic: previewPaints[cabPaint].rare },
      trailer: {
        color: previewPaints[trailerPaint].color,
        metallic: previewPaints[trailerPaint].rare,
      },
      livery,
      liveryColor: previewStripeColors[stripeColor],
      accessories,
      lights: light === null ? null : previewLightColors[light].color,
    }),
    [cabPaint, trailerPaint, livery, stripeColor, accessories, light],
  );

  // Accessories: tap to add, tap again to remove. You can have several at once.
  function toggleAccessory(accessory: Accessory) {
    change({
      accessories: accessories.includes(accessory)
        ? accessories.filter((a) => a !== accessory)
        : [...accessories, accessory],
    });
  }

  return (
    <Screen
      title={t('tabGarage')}
      dusk
      footer={
        // Save: always visible at the bottom. Bright when there are changes,
        // a check mark right after saving, a quiet outline otherwise.
        hasChanges || justSaved ? (
          <GradientButton
            gradient={gradients.cyan}
            onPress={save}
            icon={justSaved ? 'check-bold' : 'content-save-outline'}
            label={justSaved ? t('saved') : t('save')}
          />
        ) : (
          <GradientButton
            onPress={save}
            icon="content-save-outline"
            label={t('save')}
            outlineColor={colors.textMuted}
          />
        )
      }
    >
      {/* The garage picture with the 3D truck fills the whole width and fades into the background at the
          top and bottom, like in the design. */}
      <View style={styles.showroom}>
        <Truck3D look={look} />
        <LinearGradient
          colors={[colors.background, 'rgba(9,18,36,0)']}
          style={styles.fadeTop}
          pointerEvents="none"
        />
        <LinearGradient
          colors={['rgba(9,18,36,0)', colors.background]}
          style={styles.fadeBottom}
          pointerEvents="none"
        />
      </View>

      {/* Categories: paint, livery, accessories, lights, wheels, in a glass bar */}
      <Glass style={styles.categories} radius={22}>
        {CATEGORIES.map(([key, icon]) => {
          const active = key === category;
          const color = active ? colors.cyan : colors.textMuted;
          return (
            <Pressable
              key={key}
              style={[styles.category, active && styles.categoryActive]}
              onPress={() => setCategory(key)}
            >
              <MaterialCommunityIcons name={icon} size={24} color={color} />
              <Text style={[styles.categoryText, { color }]} numberOfLines={1}>
                {t(key)}
              </Text>
            </Pressable>
          );
        })}
      </Glass>

      {/* ----- Paint ----- */}
      {category === 'paint' && (
        <>
          {/* Swipe sideways to see all colors. */}
          <ScrollView
            horizontal
            showsHorizontalScrollIndicator={false}
            style={styles.swatchScroll}
            contentContainerStyle={styles.swatches}
          >
            {previewPaints.map((p, index) => (
              <Swatch
                key={p.name}
                color={p.color}
                metallic={p.rare}
                active={index === paint}
                onPress={() => setPaint(index)}
              />
            ))}
          </ScrollView>
          <View style={styles.nameRow}>
            <Text style={styles.paintName}>{chosen.name}</Text>
            {chosen.rare && <Tag text={t('rare')} color={colors.purple} />}
            {chosen.rare && <Text style={styles.hint}>{t('metallic')}</Text>}
          </View>
        </>
      )}

      {/* ----- Livery: a pattern painted on the cab (stripes, flames, blotches), in a color ----- */}
      {category === 'livery' && (
        <>
          <View style={styles.options}>
            {LIVERIES.map(([key, label]) => (
              <OptionTile
                key={key}
                active={livery === key}
                label={t(label)}
                onPress={() => setLivery(key)}
              >
                <LiveryPreview
                  livery={key}
                  paint={previewPaints[cabPaint].color}
                  color={previewStripeColors[stripeColor]}
                />
              </OptionTile>
            ))}
          </View>
          {livery !== 'none' && (
            <>
              <Text style={styles.label}>{t('patternColor')}</Text>
              <ScrollView
                horizontal
                showsHorizontalScrollIndicator={false}
                style={styles.swatchScroll}
                contentContainerStyle={styles.swatches}
              >
                {previewStripeColors.map((color, index) => (
                  <Swatch
                    key={color}
                    color={color}
                    active={index === stripeColor}
                    onPress={() => setStripeColor(index)}
                  />
                ))}
              </ScrollView>
            </>
          )}
        </>
      )}

      {/* ----- Accessories: you can choose more than one ----- */}
      {category === 'accessories' && (
        <>
          {/* Two rows of four, so the names still fit under the tiles. */}
          {[ACCESSORIES.slice(0, 4), ACCESSORIES.slice(4)].map((row, rowIndex) => (
            <View key={rowIndex} style={styles.options}>
              {row.map(([key, icon, label]) => {
                const active = accessories.includes(key);
                return (
                  <OptionTile
                    key={key}
                    active={active}
                    label={t(label)}
                    onPress={() => toggleAccessory(key)}
                    checked={active}
                  >
                    <MaterialCommunityIcons
                      name={icon}
                      size={30}
                      color={active ? colors.cyan : colors.textMuted}
                    />
                  </OptionTile>
                );
              })}
              {/* Empty space for a row with fewer than four, so all tiles are the same size. */}
              {Array.from({ length: 4 - row.length }, (_, i) => (
                <View key={`empty${i}`} style={styles.optionWrap} />
              ))}
            </View>
          ))}
          <Text style={styles.hint}>{t('chooseMore')}</Text>
        </>
      )}

      {/* ----- Lights: the color of the headlights, or off ----- */}
      {category === 'lights' && (
        <View style={styles.options}>
          <OptionTile active={light === null} label={t('lightsOff')} onPress={() => setLight(null)}>
            <MaterialCommunityIcons name="lightbulb-off-outline" size={28} color={colors.textMuted} />
          </OptionTile>
          {previewLightColors.map((option, index) => (
            <OptionTile
              key={option.key}
              active={light === index}
              label={t(LIGHT_NAMES[option.key])}
              onPress={() => setLight(index)}
            >
              <View
                style={[
                  styles.lightDot,
                  { backgroundColor: option.color, shadowColor: option.color },
                ]}
              />
            </OptionTile>
          ))}
        </View>
      )}

      {/* ----- Wheels: later ----- */}
      {category === 'wheels' && <Text style={styles.hint}>{t('wheelsSoon')}</Text>}

    </Screen>
  );
}

// ----- Building blocks -----

// A tilted color swatch. Metallic ones get a shiny gradient; normal ones are flat.
function Swatch(props: {
  color: string;
  metallic?: boolean;
  active: boolean;
  onPress: () => void;
}) {
  return (
    <Pressable
      style={[styles.swatch, { backgroundColor: props.color }, props.active && styles.swatchActive]}
      onPress={props.onPress}
    >
      {props.metallic && (
        // Light in the top left, a shine across the middle, darker in the bottom right.
        <LinearGradient
          colors={[
            shade(props.color, 0.45),
            props.color,
            shade(props.color, -0.15),
            shade(props.color, 0.25),
            shade(props.color, -0.4),
          ]}
          locations={[0, 0.35, 0.55, 0.65, 1]}
          start={{ x: 0, y: 0 }}
          end={{ x: 1, y: 1 }}
          style={styles.swatchPaint}
        />
      )}
      {props.active && (
        // Tilt the check mark back, so it stands up straight.
        <View style={styles.untilt}>
          <MaterialCommunityIcons
            name="check-bold"
            size={22}
            color={isLight(props.color) ? colors.textOnAccent : colors.text}
          />
        </View>
      )}
    </Pressable>
  );
}

// A square glass tile with something on top and a label below.
function OptionTile(props: {
  active: boolean;
  label: string;
  onPress: () => void;
  checked?: boolean;
  children: ReactNode;
}) {
  return (
    <Pressable style={styles.optionWrap} onPress={props.onPress}>
      <Glass style={[styles.option, props.active && styles.optionActive]} radius={18}>
        {props.children}
        {props.checked && (
          <View style={styles.checkBadge}>
            <MaterialCommunityIcons name="check-bold" size={12} color={colors.textOnAccent} />
          </View>
        )}
      </Glass>
      <Text style={[styles.optionText, props.active && { color: colors.text }]} numberOfLines={1}>
        {props.label}
      </Text>
    </Pressable>
  );
}

// A small swatch of the cab paint with the pattern on it, for the livery tiles.
function LiveryPreview({ livery, paint, color }: { livery: Livery; paint: string; color: string }) {
  return (
    <View style={[styles.liveryBox, { backgroundColor: paint }]}>
      {livery === 'stripes' && (
        <>
          <View style={[styles.liveryStripe, { backgroundColor: color, top: 14, height: 7 }]} />
          <View style={[styles.liveryStripe, { backgroundColor: color, top: 24, height: 2 }]} />
        </>
      )}
      {livery === 'flames' && (
        <MaterialCommunityIcons name="fire" size={30} color={color} style={styles.liveryFlame} />
      )}
      {livery === 'blotches' &&
        BLOTCHES.map(([left, top, size], index) => (
          <View
            key={index}
            style={[
              styles.liveryBlotch,
              { left, top, width: size, height: size, borderRadius: size / 2, backgroundColor: color },
            ]}
          />
        ))}
    </View>
  );
}

// Where the round patches go in the blotches preview: [left, top, size].
const BLOTCHES = [
  [4, 3, 14],
  [24, 8, 18],
  [8, 21, 11],
  [36, 26, 10],
];

// Make a color lighter (amount > 0, towards white) or darker (amount < 0, towards black).
// Example: shade('#2f6bff', 0.5) is halfway between that blue and white.
function shade(hex: string, amount: number): string {
  const value = parseInt(hex.slice(1), 16);
  const channels = [(value >> 16) & 255, (value >> 8) & 255, value & 255];
  const target = amount > 0 ? 255 : 0;
  const mixed = channels.map((c) => Math.round(c + (target - c) * Math.abs(amount)));
  return `#${mixed.map((c) => c.toString(16).padStart(2, '0')).join('')}`;
}

// Is this a light color? Then a dark check mark is easier to see on it.
function isLight(hex: string): boolean {
  const value = parseInt(hex.slice(1), 16);
  const [r, g, b] = [(value >> 16) & 255, (value >> 8) & 255, value & 255];
  return r * 0.3 + g * 0.6 + b * 0.1 > 180;
}

// How much the color swatches lean over.
const TILT = '-12deg';

const styles = StyleSheet.create({
  showroom: {
    height: 350,
    // Stretch past the screen's side and top padding, so it fills the whole width.
    marginHorizontal: -16,
    marginTop: -16,
  },
  fadeTop: {
    position: 'absolute',
    top: 0,
    left: 0,
    right: 0,
    height: '22%',
  },
  fadeBottom: {
    position: 'absolute',
    bottom: 0,
    left: 0,
    right: 0,
    height: '12%',
  },
  categories: {
    flexDirection: 'row',
    padding: 6,
    gap: 4,
  },
  category: {
    flex: 1,
    alignItems: 'center',
    paddingVertical: 10,
    borderRadius: 16,
    borderWidth: 1,
    borderColor: 'transparent',
  },
  categoryActive: {
    borderColor: colors.cyan,
    backgroundColor: 'rgba(51,227,252,0.08)',
  },
  categoryText: {
    fontSize: 11,
    marginTop: 4,
  },
  label: {
    ...type.label,
  },
  hint: {
    ...type.hint,
  },
  // The swatches run to the screen edges, so you can see there's more to swipe to.
  swatchScroll: {
    marginHorizontal: -16,
  },
  swatches: {
    flexDirection: 'row',
    gap: 12,
    paddingHorizontal: 22,
    paddingVertical: 8, // room for the glow of the chosen swatch
  },
  swatch: {
    width: 58,
    height: 52,
    borderRadius: 10,
    alignItems: 'center',
    justifyContent: 'center',
    transform: [{ skewX: TILT }],
  },
  swatchPaint: {
    ...StyleSheet.absoluteFill,
    borderRadius: 10,
  },
  swatchActive: {
    borderWidth: 3,
    borderColor: colors.cyan,
    shadowColor: colors.cyan,
    shadowOpacity: 0.8,
    shadowRadius: 8,
    shadowOffset: { width: 0, height: 0 },
  },
  untilt: {
    transform: [{ skewX: '12deg' }],
  },
  nameRow: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 10,
  },
  paintName: {
    color: colors.text,
    fontSize: 18,
    fontWeight: '600',
  },
  options: {
    flexDirection: 'row',
    gap: 10,
  },
  optionWrap: {
    flex: 1,
    alignItems: 'center',
    gap: 6,
  },
  option: {
    width: '100%',
    aspectRatio: 1,
    alignItems: 'center',
    justifyContent: 'center',
  },
  optionActive: {
    borderColor: colors.cyan,
    borderWidth: 2,
  },
  optionText: {
    color: colors.textMuted,
    fontSize: 12,
  },
  checkBadge: {
    position: 'absolute',
    top: 6,
    right: 6,
    width: 18,
    height: 18,
    borderRadius: 9,
    backgroundColor: colors.cyan,
    alignItems: 'center',
    justifyContent: 'center',
  },
  liveryBox: {
    width: 48,
    height: 36,
    borderRadius: 4,
    overflow: 'hidden',
    borderWidth: StyleSheet.hairlineWidth,
    borderColor: 'rgba(255,255,255,0.25)',
  },
  // A stripe that rises a bit towards the back, like on the truck.
  liveryStripe: {
    position: 'absolute',
    left: -6,
    right: -6,
    transform: [{ rotate: '-12deg' }],
  },
  liveryFlame: {
    position: 'absolute',
    left: -2,
    top: 3,
    transform: [{ rotate: '90deg' }],
  },
  liveryBlotch: {
    position: 'absolute',
  },
  lightDot: {
    width: 26,
    height: 26,
    borderRadius: 13,
    shadowOpacity: 1,
    shadowRadius: 10,
    shadowOffset: { width: 0, height: 0 },
  },
});
