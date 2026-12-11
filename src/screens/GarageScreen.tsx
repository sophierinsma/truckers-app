import { MaterialCommunityIcons } from '@expo/vector-icons';
import { LinearGradient } from 'expo-linear-gradient';
import { ComponentProps, Fragment, useEffect, useMemo, useState } from 'react';
import { StyleSheet, Text, View } from 'react-native';
import GradientButton from '../components/GradientButton';
import {
  CategoryBar,
  OptionLabel,
  OptionTile,
  SwatchRow,
  TileGrid,
} from '../components/options';
import Truck3D from '../components/Truck3D';
import { Screen, Tag } from '../components/ui';
import { t } from '../i18n';
import { TranslationKey } from '../i18n/translations';
import { previewLightColors, previewPaints, previewStripeColors } from '../mock/previewData';
import {
  defaultGarageChoices,
  GarageChoices,
  loadGarageChoices,
  saveGarageChoices,
  truckLook,
} from '../storage/garage';
import { TruckLook } from '../three/loadTruck';
import { Livery } from '../three/livery';
import { Accessory } from '../three/truckExtras';
import { Rim, RIM_COLORS, RIMS, Tire, TIRE_LINE_COLORS, TIRES } from '../three/wheels';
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

// The normal or the metallic paints, each with its place in the full list (that's what's saved).
function paintsOf(metallic: boolean) {
  return previewPaints
    .map((p, index) => ({ ...p, index }))
    .filter((p) => p.rare === metallic);
}

const RIM_NAMES: Record<Rim, TranslationKey> = {
  steel: 'rimSteel',
  chrome: 'rimChrome',
  black: 'rimBlack',
  gold: 'rimGold',
  paint: 'rimPaint',
};

const TIRE_NAMES: Record<Tire, TranslationKey> = {
  standard: 'tireStandard',
  whitewall: 'tireWhitewall',
  redLine: 'tireRedLine',
  neon: 'tireNeon',
};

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
  const { cabPaint, livery, stripeColor, accessories, light, rims, tires } = choices;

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
  const look: TruckLook = useMemo(() => truckLook(choices), [choices]);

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
      <CategoryBar
        categories={CATEGORIES}
        active={category}
        onChange={setCategory}
        label={(key) => t(key)}
      />

      {/* ----- Paint ----- */}
      {category === 'paint' && (
        <>
          {/* Two rows: normal paint and shiny metallic paint. Swipe sideways to see all colors. */}
          {([false, true] as const).map((metallic) => (
            <Fragment key={String(metallic)}>
              <OptionLabel>{t(metallic ? 'metallic' : 'paintNormal')}</OptionLabel>
              <SwatchRow
                colors={paintsOf(metallic).map((p) => p.color)}
                metallic={() => metallic}
                active={paintsOf(metallic).findIndex((p) => p.index === paint)}
                onChange={(i) => setPaint(paintsOf(metallic)[i].index)}
              />
            </Fragment>
          ))}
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
              <OptionLabel>{t('patternColor')}</OptionLabel>
              <SwatchRow colors={previewStripeColors} active={stripeColor} onChange={setStripeColor} />
            </>
          )}
        </>
      )}

      {/* ----- Accessories: you can choose more than one ----- */}
      {category === 'accessories' && (
        <>
          <TileGrid>
            {ACCESSORIES.map(([key, icon, label]) => {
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
          </TileGrid>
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
      {/* ----- Wheels: the rims and the tires ----- */}
      {category === 'wheels' && (
        <>
          <OptionLabel>{t('rims')}</OptionLabel>
          <TileGrid>
            {RIMS.map((rim) => (
              <OptionTile
                key={rim}
                active={rims === rim}
                label={t(RIM_NAMES[rim])}
                onPress={() => change({ rims: rim })}
              >
                <WheelPreview
                  rim={rim === 'paint' ? previewPaints[cabPaint].color : RIM_COLORS[rim]}
                  line={TIRE_LINE_COLORS[tires]}
                />
              </OptionTile>
            ))}
          </TileGrid>
          <OptionLabel>{t('tires')}</OptionLabel>
          <TileGrid>
            {TIRES.map((tire) => (
              <OptionTile
                key={tire}
                active={tires === tire}
                label={t(TIRE_NAMES[tire])}
                onPress={() => change({ tires: tire })}
              >
                <WheelPreview
                  rim={rims === 'paint' ? previewPaints[cabPaint].color : RIM_COLORS[rims]}
                  line={TIRE_LINE_COLORS[tire]}
                  glow={tire === 'neon'}
                />
              </OptionTile>
            ))}
          </TileGrid>
        </>
      )}

    </Screen>
  );
}

// ----- Building blocks -----

// A small wheel seen from the side: the tire, the line on it and the rim.
function WheelPreview({ rim, line, glow }: { rim: string; line: string; glow?: boolean }) {
  return (
    <View style={styles.wheelTire}>
      <View
        style={[
          styles.wheelLine,
          { borderColor: line },
          glow && { shadowColor: line, shadowOpacity: 1, shadowRadius: 4 },
        ]}
      />
      <View style={[styles.wheelRim, { backgroundColor: rim }]}>
        <View style={styles.wheelHub} />
      </View>
    </View>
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
  hint: {
    ...type.hint,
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
  wheelTire: {
    width: 38,
    height: 38,
    borderRadius: 19,
    backgroundColor: '#141414',
    alignItems: 'center',
    justifyContent: 'center',
  },
  wheelLine: {
    position: 'absolute',
    width: 30,
    height: 30,
    borderRadius: 15,
    borderWidth: 2,
  },
  wheelRim: {
    width: 22,
    height: 22,
    borderRadius: 11,
    alignItems: 'center',
    justifyContent: 'center',
  },
  wheelHub: {
    width: 7,
    height: 7,
    borderRadius: 3.5,
    backgroundColor: 'rgba(0,0,0,0.35)',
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
