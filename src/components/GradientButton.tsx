import { MaterialCommunityIcons } from '@expo/vector-icons';
import { LinearGradient } from 'expo-linear-gradient';
import { ComponentProps } from 'react';
import { ActivityIndicator, Pressable, StyleProp, StyleSheet, Text, View, ViewStyle } from 'react-native';
import { colors, sizes, type } from '../theme';

type IconName = ComponentProps<typeof MaterialCommunityIcons>['name'];

type Props = {
  label: string;
  onPress: () => void;
  icon?: IconName;
  // The two colors of the gradient: [top, bottom]. Without it, the button is an outline.
  gradient?: readonly [string, string];
  // The color of an outline button (its edge, text and icon).
  outlineColor?: string;
  // A smaller version, for tight spots like the folded route card.
  small?: boolean;
  // Shows a spinner instead of the icon.
  busy?: boolean;
  style?: StyleProp<ViewStyle>;
};

// The one button style of the app: a pill, always the same height and text size.
//   - with `gradient`: a filled button with a soft gradient (main actions)
//   - without: an outline button (secondary actions, like "Add a break" or "Stop")
export default function GradientButton(props: Props) {
  const height = props.small ? sizes.smallButtonHeight : sizes.buttonHeight;
  const filled = !!props.gradient;
  const contentColor = filled ? colors.textOnAccent : (props.outlineColor ?? colors.cyan);

  const content = (
    <View style={styles.content}>
      {props.busy ? (
        <ActivityIndicator color={contentColor} />
      ) : (
        props.icon && (
          <MaterialCommunityIcons
            name={props.icon}
            size={props.small ? 16 : 20}
            color={contentColor}
          />
        )
      )}
      <Text
        style={[props.small ? type.smallButton : type.button, { color: contentColor }]}
        numberOfLines={1}
      >
        {props.label}
      </Text>
    </View>
  );

  return (
    <Pressable
      onPress={props.onPress}
      style={({ pressed }) => [{ height }, pressed && styles.pressed, props.style]}
    >
      {filled ? (
        <LinearGradient
          colors={props.gradient!}
          style={[styles.shape, { paddingHorizontal: props.small ? 14 : 20 }]}
        >
          {content}
        </LinearGradient>
      ) : (
        <View
          style={[
            styles.shape,
            styles.outline,
            { borderColor: contentColor, paddingHorizontal: props.small ? 14 : 20 },
          ]}
        >
          {content}
        </View>
      )}
    </Pressable>
  );
}

const styles = StyleSheet.create({
  shape: {
    flex: 1,
    // A very large radius always gives fully round ends: a real pill shape.
    borderRadius: 999,
    alignItems: 'center',
    justifyContent: 'center',
  },
  outline: {
    borderWidth: 1.5,
  },
  content: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 8,
  },
  // Slightly see-through while you press the button, so you feel it react.
  pressed: {
    opacity: 0.8,
  },
});
