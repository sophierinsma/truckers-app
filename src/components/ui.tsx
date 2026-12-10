// Small building blocks that the screens share, so they all look the same.

import { LinearGradient } from 'expo-linear-gradient';
import { ReactNode } from 'react';
import { Pressable, ScrollView, StyleSheet, Text, View, ViewStyle } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { t } from '../i18n';
import { colors, gradients } from '../theme';

// A full screen with a title at the top and scrollable content below.
export function Screen({ title, children }: { title: string; children: ReactNode }) {
  const insets = useSafeAreaInsets();
  return (
    <View style={[styles.screen, { paddingTop: insets.top }]}>
      <View style={styles.header}>
        <Text style={styles.headerTitle}>{title}</Text>
        {/* A label that shows this screen is only a design preview for now. */}
        <View style={styles.previewBadge}>
          <Text style={styles.previewText}>{t('preview')}</Text>
        </View>
      </View>
      <ScrollView contentContainerStyle={styles.content}>{children}</ScrollView>
    </View>
  );
}

// A dark rounded card.
export function Card({ children, style }: { children: ReactNode; style?: ViewStyle }) {
  return <View style={[styles.card, style]}>{children}</View>;
}

// Two or more options next to each other, like "Truck | Trailer". The chosen one is cyan.
export function Segmented(props: {
  options: string[];
  selected: number;
  onSelect: (index: number) => void;
}) {
  return (
    <View style={styles.segmented}>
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
    </View>
  );
}

// A progress bar with a purple gradient, for XP. `progress` goes from 0 to 1.
export function ProgressBar({ progress }: { progress: number }) {
  return (
    <View style={styles.progressTrack}>
      <LinearGradient
        colors={gradients.purple}
        start={{ x: 0, y: 0 }}
        end={{ x: 1, y: 0 }}
        style={[styles.progressFill, { width: `${Math.round(progress * 100)}%` }]}
      />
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
  headerTitle: {
    color: colors.text,
    fontSize: 22,
    fontWeight: '700',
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
  content: {
    padding: 16,
    gap: 16,
    paddingBottom: 32,
  },
  card: {
    backgroundColor: colors.panel,
    borderWidth: 1,
    borderColor: colors.border,
    borderRadius: 20,
    padding: 16,
  },
  segmented: {
    flexDirection: 'row',
    backgroundColor: colors.panel,
    borderWidth: 1,
    borderColor: colors.border,
    borderRadius: 999,
    padding: 4,
  },
  segment: {
    flex: 1,
  },
  segmentActive: {
    borderRadius: 999,
    paddingVertical: 10,
    alignItems: 'center',
  },
  segmentInactive: {
    paddingVertical: 10,
    alignItems: 'center',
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
    overflow: 'hidden',
  },
  progressFill: {
    height: '100%',
    borderRadius: 5,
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
