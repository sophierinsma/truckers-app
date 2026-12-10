// Small building blocks that the screens share, so they all look the same.

import { BlurView } from 'expo-blur';
import { LinearGradient } from 'expo-linear-gradient';
import { ReactNode } from 'react';
import { Pressable, ScrollView, StyleProp, StyleSheet, Text, View, ViewStyle } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { t } from '../i18n';
import { colors, glow, gradients, sunset, type } from '../theme';

// A full screen with a title at the top and scrollable content below.
// `footer` stays fixed at the bottom of the screen, below the scrolling part
// (for example a save button).
// With `dusk`, the screen gets a soft purple glow at the top.
export function Screen({
  title,
  children,
  footer,
  dusk,
  headerRight,
}: {
  title: string;
  children: ReactNode;
  footer?: ReactNode;
  dusk?: boolean;
  // Something small on the right of the title, like a settings button.
  headerRight?: ReactNode;
}) {
  const insets = useSafeAreaInsets();
  return (
    <View style={[styles.screen, { paddingTop: insets.top }]}>
      <View style={styles.header}>
        {/* The slanted cyan bar and italic title, like the Trucky logo. */}
        <View style={styles.headerBar} />
        <Text style={styles.headerTitle}>{title}</Text>
        {/* A label that shows this screen is only a design preview for now. */}
        <View style={styles.previewBadge}>
          <Text style={styles.previewText}>{t('preview')}</Text>
        </View>
        {headerRight && <View style={styles.headerRight}>{headerRight}</View>}
      </View>
      <ScrollView style={styles.scroll} contentContainerStyle={styles.content}>
        {children}
      </ScrollView>
      {footer && <View style={styles.footer}>{footer}</View>}
      {/* A soft dusk glow at the top: purple fading into the night. It lies on top of
          everything (but lets taps through), so it also blends over a 3D garage. */}
      {dusk && (
        <LinearGradient
          colors={['rgba(123,44,191,0.28)', 'rgba(255,72,120,0.08)', 'rgba(9,18,36,0)']}
          locations={[0, 0.45, 1]}
          style={styles.dusk}
          pointerEvents="none"
        />
      )}
    </View>
  );
}

// A dark rounded card.
// A card made of frosted glass. With `sunset`, it gets the retro sunset glow
// in its top right corner, like the route panel on the map.
export function Card({
  children,
  style,
  sunset: withSunset,
}: {
  children: ReactNode;
  style?: StyleProp<ViewStyle>;
  sunset?: boolean;
}) {
  return (
    <Glass style={[styles.card, style]} radius={22}>
      {withSunset && <SunsetCorner />}
      {children}
    </Glass>
  );
}

// The retro sunset glow for the top right corner of a card or panel.
// A square, so the diagonal fades out exactly at its edges and never looks cut off.
export function SunsetCorner({ size = 180 }: { size?: number }) {
  return (
    <View style={[styles.sunsetCorner, { width: size, height: size }]} pointerEvents="none">
      <LinearGradient
        colors={sunset.colors}
        locations={sunset.locations}
        start={{ x: 0, y: 1 }}
        end={{ x: 1, y: 0 }}
        style={StyleSheet.absoluteFill}
      />
    </View>
  );
}

// A round icon with a neon glow, e.g. for avatars and level badges.
export function GlowRing(props: { color: string; size: number; children: ReactNode }) {
  return (
    <View
      style={[
        styles.glowRing,
        {
          width: props.size,
          height: props.size,
          borderRadius: props.size / 2,
          borderColor: props.color,
        },
        glow(props.color),
      ]}
    >
      {props.children}
    </View>
  );
}

// A piece of frosted glass: what's behind it shows through, blurred,
// with a thin light edge and a soft shine at the top.
export function Glass(props: {
  children: ReactNode;
  style?: StyleProp<ViewStyle>;
  radius?: number;
}) {
  const radius = props.radius ?? 999;
  return (
    <View style={[{ borderRadius: radius }, styles.glass, props.style]}>
      <View style={[StyleSheet.absoluteFill, { borderRadius: radius, overflow: 'hidden' }]}>
        <BlurView intensity={25} tint="dark" style={StyleSheet.absoluteFill} />
        <View style={[StyleSheet.absoluteFill, styles.glassTint]} />
        <LinearGradient
          colors={['rgba(255,255,255,0.12)', 'rgba(255,255,255,0.02)']}
          style={StyleSheet.absoluteFill}
        />
      </View>
      {props.children}
    </View>
  );
}

// Two or more options next to each other, like "Truck | Trailer". The chosen one is cyan.
export function Segmented(props: {
  options: string[];
  selected: number;
  onSelect: (index: number) => void;
}) {
  return (
    <Glass style={styles.segmented}>
      {props.options.map((option, index) => {
        const active = index === props.selected;
        return (
          <Pressable key={option} style={styles.segment} onPress={() => props.onSelect(index)}>
            {active ? (
              <LinearGradient colors={gradients.cyan} style={styles.segmentActive}>
                <Text style={[styles.segmentText, styles.segmentTextActive]}>{option}</Text>
              </LinearGradient>
            ) : (
              <View style={styles.segmentInactive}>
                <Text style={styles.segmentText}>{option}</Text>
              </View>
            )}
          </Pressable>
        );
      })}
    </Glass>
  );
}

// A progress bar with a purple gradient, for XP. `progress` goes from 0 to 1.
export function ProgressBar({ progress }: { progress: number }) {
  const width = `${Math.round(progress * 100)}%` as const;
  return (
    <View style={styles.progressTrack}>
      {/* The glow sits on its own layer: a shadow can't shine outside a box that clips. */}
      <View style={[styles.progressGlowLayer, styles.progressGlow, { width }]} />
      <View style={styles.progressClip}>
        <LinearGradient
          colors={gradients.purple}
          start={{ x: 0, y: 0 }}
          end={{ x: 1, y: 0 }}
          style={[styles.progressFill, { width }]}
        />
      </View>
    </View>
  );
}

// A small rounded label, like "Rare" or "Lv. 24".
export function Tag({ text, color }: { text: string; color: string }) {
  return (
    <View style={[styles.tag, { backgroundColor: color }]}>
      <Text style={styles.tagText}>{text}</Text>
    </View>
  );
}

const styles = StyleSheet.create({
  screen: {
    ...StyleSheet.absoluteFill,
    backgroundColor: colors.background,
  },
  header: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'center',
    paddingVertical: 12,
    gap: 10,
  },
  headerBar: {
    width: 5,
    height: 24,
    borderRadius: 3,
    backgroundColor: colors.cyan,
    transform: [{ skewX: '-16deg' }],
  },
  headerTitle: {
    ...type.title,
    fontSize: 22,
  },
  headerRight: {
    position: 'absolute',
    right: 16,
  },
  previewBadge: {
    borderWidth: 1,
    borderColor: colors.amber,
    borderRadius: 10,
    paddingHorizontal: 8,
    paddingVertical: 2,
  },
  previewText: {
    color: colors.amber,
    fontSize: 11,
    fontWeight: '700',
    textTransform: 'uppercase',
  },
  // The scrolling part takes all the room that's left above the footer.
  scroll: {
    flex: 1,
  },
  // The footer is only as tall as what's in it, with the content in the middle.
  footer: {
    flexGrow: 0,
    flexShrink: 0,
    paddingHorizontal: 16,
    paddingVertical: 10,
  },
  content: {
    padding: 16,
    gap: 16,
    paddingBottom: 32,
  },
  card: {
    padding: 16,
  },
  dusk: {
    position: 'absolute',
    top: 0,
    left: 0,
    right: 0,
    height: 260,
  },
  sunsetCorner: {
    position: 'absolute',
    top: 0,
    right: 0,
    borderTopRightRadius: 22,
    overflow: 'hidden',
  },
  glowRing: {
    borderWidth: 2,
    backgroundColor: colors.input,
    alignItems: 'center',
    justifyContent: 'center',
  },
  glass: {
    borderWidth: 1,
    borderColor: colors.glassBorder,
  },
  glassTint: {
    backgroundColor: 'rgba(11,19,37,0.35)',
  },
  segmented: {
    flexDirection: 'row',
    padding: 4,
  },
  segment: {
    flex: 1,
  },
  segmentActive: {
    height: 40,
    borderRadius: 999,
    alignItems: 'center',
    justifyContent: 'center',
  },
  segmentInactive: {
    height: 40,
    alignItems: 'center',
    justifyContent: 'center',
  },
  segmentText: {
    color: colors.textMuted,
    fontSize: 16,
    fontWeight: '600',
  },
  segmentTextActive: {
    color: colors.textOnAccent,
  },
  progressTrack: {
    height: 10,
    borderRadius: 5,
    backgroundColor: colors.input,
  },
  progressClip: {
    ...StyleSheet.absoluteFill,
    borderRadius: 5,
    overflow: 'hidden',
  },
  progressGlowLayer: {
    position: 'absolute',
    top: 0,
    bottom: 0,
    left: 0,
    borderRadius: 5,
    backgroundColor: '#9a61fd',
  },
  progressFill: {
    height: '100%',
    borderRadius: 5,
  },
  progressGlow: {
    shadowColor: '#c77dff',
    shadowOpacity: 0.5,
    shadowRadius: 6,
    shadowOffset: { width: 0, height: 0 },
  },
  tag: {
    alignSelf: 'flex-start',
    borderRadius: 10,
    paddingHorizontal: 10,
    paddingVertical: 3,
  },
  tagText: {
    color: colors.text,
    fontSize: 13,
    fontWeight: '700',
  },
});
