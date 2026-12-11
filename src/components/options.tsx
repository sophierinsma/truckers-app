import { MaterialCommunityIcons } from '@expo/vector-icons';
import { LinearGradient } from 'expo-linear-gradient';
import { ComponentProps, ReactNode } from 'react';
import { Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { isLight, shade } from '../color';
import { colors, type } from '../theme';
import { Glass } from './ui';

// The building blocks for choosing things, used in the garage and the avatar editor:
// a bar with categories, square tiles in rows of four, and rows of color swatches.

type IconName = ComponentProps<typeof MaterialCommunityIcons>['name'];

// The categories in a glass bar: an icon with a name under it.
export function CategoryBar<K extends string>(props: {
  categories: [K, IconName][];
  active: K;
  onChange: (key: K) => void;
  label: (key: K) => string;
}) {
  return (
    <Glass style={styles.categories} radius={22}>
      {props.categories.map(([key, icon]) => {
        const active = key === props.active;
        const color = active ? colors.cyan : colors.textMuted;
        return (
          <Pressable
            key={key}
            style={[styles.category, active && styles.categoryActive]}
            onPress={() => props.onChange(key)}
          >
            <MaterialCommunityIcons name={icon} size={24} color={color} />
            <Text style={[styles.categoryText, { color }]} numberOfLines={1}>
              {props.label(key)}
            </Text>
          </Pressable>
        );
      })}
    </Glass>
  );
}

// A row of color swatches that you swipe sideways, running to the screen edges
// so you can see there's more.
export function SwatchRow(props: {
  colors: string[];
  active: number;
  onChange: (index: number) => void;
  // Which swatches get the shiny metallic look.
  metallic?: (index: number) => boolean;
}) {
  return (
    <ScrollView
      horizontal
      showsHorizontalScrollIndicator={false}
      style={styles.swatchScroll}
      contentContainerStyle={styles.swatches}
    >
      {props.colors.map((color, index) => (
        <Swatch
          key={`${color}${index}`}
          color={color}
          metallic={props.metallic?.(index)}
          active={index === props.active}
          onPress={() => props.onChange(index)}
        />
      ))}
    </ScrollView>
  );
}

// A tilted color swatch. Metallic ones get a shiny gradient; normal ones are flat.
export function Swatch(props: {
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

// A square glass tile with something on top and (optionally) a label below.
export function OptionTile(props: {
  active: boolean;
  label?: string;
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
      {props.label !== undefined && (
        <Text style={[styles.optionText, props.active && { color: colors.text }]} numberOfLines={1}>
          {props.label}
        </Text>
      )}
    </Pressable>
  );
}

// Tiles in rows of four, so the names still fit under them. A shorter last row
// gets empty spaces, so all tiles are the same size.
export function TileGrid({ children }: { children: ReactNode[] }) {
  const rows: ReactNode[][] = [];
  for (let i = 0; i < children.length; i += 4) rows.push(children.slice(i, i + 4));
  return (
    <>
      {rows.map((row, rowIndex) => (
        <View key={rowIndex} style={styles.options}>
          {row}
          {Array.from({ length: 4 - row.length }, (_, i) => (
            <View key={`empty${i}`} style={styles.optionWrap} />
          ))}
        </View>
      ))}
    </>
  );
}

// A heading above a group of options.
export function OptionLabel({ children }: { children: string }) {
  return <Text style={styles.label}>{children}</Text>;
}

// How much the color swatches lean over.
const TILT = '-12deg';

const styles = StyleSheet.create({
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
    overflow: 'hidden',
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
});
