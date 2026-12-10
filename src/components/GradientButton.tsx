import { LinearGradient } from 'expo-linear-gradient';
import { ReactNode } from 'react';
import { Pressable, StyleProp, StyleSheet, ViewStyle } from 'react-native';

type Props = {
  // The two colors of the gradient: [top, bottom].
  gradient: readonly [string, string];
  onPress: () => void;
  children: ReactNode;
  style?: StyleProp<ViewStyle>;
  // A smaller version, with less space around the text.
  small?: boolean;
};

// A pill-shaped button with a soft gradient from top to bottom, like in the design.
export default function GradientButton({ gradient, onPress, children, style, small }: Props) {
  return (
    <Pressable onPress={onPress} style={({ pressed }) => [pressed && styles.pressed, style]}>
      <LinearGradient colors={gradient} style={[styles.gradient, small && styles.small]}>
        {children}
      </LinearGradient>
    </Pressable>
  );
}

const styles = StyleSheet.create({
  gradient: {
    // Fill the whole button, but never get smaller than the text inside.
    flexGrow: 1,
    // A very large radius always gives fully round ends: a real pill shape.
    borderRadius: 999,
    paddingHorizontal: 16,
    paddingVertical: 12,
    alignItems: 'center',
    justifyContent: 'center',
  },
  small: {
    paddingHorizontal: 14,
    paddingVertical: 8,
  },
  // Slightly see-through while you press the button, so you feel it react.
  pressed: {
    opacity: 0.8,
  },
});
