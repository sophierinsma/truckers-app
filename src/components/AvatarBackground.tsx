import { LinearGradient } from 'expo-linear-gradient';
import { StyleSheet, View } from 'react-native';
import { TranslationKey } from '../i18n/translations';

// The backgrounds you can choose for your profile picture: a sky behind your character.
export const AVATAR_BACKGROUNDS = [
  'sunset',
  'sunny',
  'morning',
  'clear',
  'rainy',
  'autumn',
  'winter',
] as const;
export type AvatarBackgroundKind = (typeof AVATAR_BACKGROUNDS)[number];

// The name of each background, in the translations.
export const BACKGROUND_NAMES: Record<AvatarBackgroundKind, TranslationKey> = {
  sunset: 'bgSunset',
  sunny: 'bgSunny',
  morning: 'bgMorning',
  clear: 'bgClear',
  rainy: 'bgRainy',
  autumn: 'bgAutumn',
  winter: 'bgWinter',
};

// The colors of each sky, from top to bottom.
const SKIES: Record<AvatarBackgroundKind, readonly [string, string, ...string[]]> = {
  sunset: ['#2a1650', '#7b2cbf', '#ff4878', '#ffa046'],
  sunny: ['#1f7bff', '#5fb0ff', '#bfe3ff'],
  morning: ['#7fa8f0', '#d8c8f0', '#ffcfa0'],
  clear: ['#050a1f', '#13235a', '#2b4585'], // a clear night
  rainy: ['#1b2230', '#38475b', '#5b6b80'],
  autumn: ['#4a2412', '#b0521f', '#f0a040'],
  winter: ['#8fb0dc', '#cfe0f4', '#f6f9ff'],
};

// Small things in the sky that make each background recognizable.
// Positions are in percent of the picture, so they work at every size.
const STARS = [
  [12, 10], [30, 22], [55, 8], [72, 18], [88, 30], [20, 38], [64, 34], [42, 16],
];
const DROPS = [
  [8, 5], [22, 20], [36, 2], [50, 18], [64, 4], [78, 22], [92, 8], [15, 40], [44, 38], [70, 42],
];
const FLAKES = [
  [10, 8], [26, 26], [40, 6], [58, 20], [74, 10], [90, 28], [18, 44], [50, 40], [84, 48],
];
const LEAVES = [
  [12, 14], [34, 30], [56, 10], [80, 24], [24, 46], [66, 40],
];

export default function AvatarBackground({ kind }: { kind: AvatarBackgroundKind }) {
  return (
    <View style={StyleSheet.absoluteFill} pointerEvents="none">
      <LinearGradient colors={SKIES[kind]} style={StyleSheet.absoluteFill} />

      {(kind === 'sunset' || kind === 'morning') && (
        <View style={[styles.sun, styles.lowSun, kind === 'morning' && styles.morningSun]} />
      )}
      {kind === 'sunny' && <View style={[styles.sun, styles.highSun]} />}

      {kind === 'clear' && (
        <>
          <View style={styles.moon} />
          {STARS.map(([x, y]) => (
            <View key={`${x}-${y}`} style={[styles.star, { left: `${x}%`, top: `${y}%` }]} />
          ))}
        </>
      )}

      {kind === 'rainy' &&
        DROPS.map(([x, y]) => (
          <View key={`${x}-${y}`} style={[styles.drop, { left: `${x}%`, top: `${y}%` }]} />
        ))}

      {kind === 'winter' &&
        FLAKES.map(([x, y]) => (
          <View key={`${x}-${y}`} style={[styles.flake, { left: `${x}%`, top: `${y}%` }]} />
        ))}

      {kind === 'autumn' &&
        LEAVES.map(([x, y], i) => (
          <View
            key={`${x}-${y}`}
            style={[
              styles.leaf,
              { left: `${x}%`, top: `${y}%`, backgroundColor: i % 2 ? '#ffcf5a' : '#e0452b' },
            ]}
          />
        ))}
    </View>
  );
}

const styles = StyleSheet.create({
  sun: {
    position: 'absolute',
    borderRadius: 999,
  },
  // Low in the sky, top left, where the truck doesn't cover it.
  lowSun: {
    width: '34%',
    aspectRatio: 1,
    left: '6%',
    top: '10%',
    backgroundColor: '#ffcf6b',
    opacity: 0.9,
  },
  morningSun: {
    backgroundColor: '#fff0c8',
    top: '14%',
  },
  highSun: {
    width: '26%',
    aspectRatio: 1,
    left: '12%',
    top: '8%',
    backgroundColor: '#fff6c0',
    shadowColor: '#fff3a0',
    shadowOpacity: 1,
    shadowRadius: 12,
    shadowOffset: { width: 0, height: 0 },
  },
  moon: {
    position: 'absolute',
    width: '16%',
    aspectRatio: 1,
    left: '14%',
    top: '10%',
    borderRadius: 999,
    backgroundColor: '#f1f0e0',
  },
  star: {
    position: 'absolute',
    width: 2,
    height: 2,
    borderRadius: 1,
    backgroundColor: '#ffffff',
  },
  drop: {
    position: 'absolute',
    width: 1.5,
    height: 10,
    borderRadius: 1,
    backgroundColor: 'rgba(200,220,255,0.6)',
    transform: [{ rotate: '12deg' }],
  },
  flake: {
    position: 'absolute',
    width: 4,
    height: 4,
    borderRadius: 2,
    backgroundColor: '#ffffff',
  },
  leaf: {
    position: 'absolute',
    width: 6,
    height: 4,
    borderRadius: 3,
    transform: [{ rotate: '30deg' }],
  },
});
