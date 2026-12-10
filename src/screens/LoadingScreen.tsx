import { LinearGradient } from 'expo-linear-gradient';
import { useEffect, useRef } from 'react';
import { Animated, Easing, StyleSheet, Text, View } from 'react-native';
import { t } from '../i18n';
import { colors } from '../theme';

type Props = {
  // true once the app is ready: the bar fills up and the screen fades away.
  ready: boolean;
  // Called when the loading screen has completely faded away.
  onFinished: () => void;
};

// How long the loading screen shows at least, so it never just flashes by.
const MIN_TIME_MS = 1600;

// The loading screen when the app starts: the name on a retro sunset,
// with a glowing bar that fills up.
export default function LoadingScreen({ ready, onFinished }: Props) {
  const progress = useRef(new Animated.Value(0)).current; // 0 to 1
  const fade = useRef(new Animated.Value(1)).current; // 1 = visible
  const logoIn = useRef(new Animated.Value(0)).current; // the logo slides in at the start
  const startedAt = useRef(Date.now()).current;

  // Right away: the logo appears, and the bar fills up to about 80% while we wait.
  useEffect(() => {
    Animated.timing(logoIn, {
      toValue: 1,
      duration: 600,
      easing: Easing.out(Easing.cubic),
      useNativeDriver: true,
    }).start();
    Animated.timing(progress, {
      toValue: 0.8,
      duration: MIN_TIME_MS,
      easing: Easing.out(Easing.quad),
      useNativeDriver: false,
    }).start();
  }, [logoIn, progress]);

  // When the app is ready (and the minimum time has passed): fill the bar, then fade out.
  useEffect(() => {
    if (!ready) return;
    const wait = Math.max(0, MIN_TIME_MS - (Date.now() - startedAt));
    const timer = setTimeout(() => {
      Animated.sequence([
        Animated.timing(progress, {
          toValue: 1,
          duration: 300,
          easing: Easing.out(Easing.quad),
          useNativeDriver: false,
        }),
        Animated.timing(fade, { toValue: 0, duration: 450, useNativeDriver: false }),
      ]).start(onFinished);
    }, wait);
    return () => clearTimeout(timer);
  }, [ready, progress, fade, onFinished, startedAt]);

  const barWidth = progress.interpolate({ inputRange: [0, 1], outputRange: ['0%', '100%'] });

  return (
    <Animated.View style={[styles.container, { opacity: fade }]}>
      {/* The night sky turning into a sunset towards the bottom right. */}
      <LinearGradient
        colors={['#06102a', '#0d1440', '#2a1060', '#7a1a6e', '#d4405a', '#ff7a2e']}
        locations={[0, 0.3, 0.55, 0.75, 0.9, 1]}
        start={{ x: 0.2, y: 0 }}
        end={{ x: 0.9, y: 1 }}
        style={StyleSheet.absoluteFill}
      />

      <Animated.View
        style={[
          styles.center,
          {
            opacity: logoIn,
            transform: [
              { translateY: logoIn.interpolate({ inputRange: [0, 1], outputRange: [12, 0] }) },
            ],
          },
        ]}
      >
        {/* The logo: a slanted glowing cyan bar and the name. */}
        <View style={styles.logo}>
          <View style={styles.logoBar} />
          <Text style={styles.name}>Trucky</Text>
        </View>

        {/* The loading bar */}
        <View style={styles.track}>
          <Animated.View style={[styles.fill, { width: barWidth }]} />
        </View>
        <Text style={styles.loading}>{t('loading')}</Text>
      </Animated.View>
    </Animated.View>
  );
}

const styles = StyleSheet.create({
  container: {
    ...StyleSheet.absoluteFill,
    backgroundColor: colors.background,
    alignItems: 'center',
    justifyContent: 'center',
  },
  center: {
    alignItems: 'center',
    width: '70%',
  },
  logo: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 14,
    marginBottom: 36,
  },
  logoBar: {
    width: 9,
    height: 56,
    borderRadius: 5,
    backgroundColor: colors.cyan,
    transform: [{ skewX: '-16deg' }],
    shadowColor: colors.cyan,
    shadowOpacity: 1,
    shadowRadius: 10,
    shadowOffset: { width: 0, height: 0 },
  },
  name: {
    color: colors.text,
    fontSize: 60,
    fontWeight: '900',
    fontStyle: 'italic',
    letterSpacing: -1,
  },
  track: {
    width: '100%',
    height: 14,
    borderRadius: 7,
    padding: 2,
    backgroundColor: 'rgba(5,10,30,0.7)',
    borderWidth: 1,
    borderColor: 'rgba(255,255,255,0.12)',
  },
  fill: {
    height: '100%',
    borderRadius: 5,
    backgroundColor: colors.cyan,
    shadowColor: colors.cyan,
    shadowOpacity: 0.9,
    shadowRadius: 8,
    shadowOffset: { width: 0, height: 0 },
  },
  loading: {
    color: colors.textMuted,
    fontSize: 13,
    fontWeight: '600',
    letterSpacing: 5,
    marginTop: 16,
  },
});
