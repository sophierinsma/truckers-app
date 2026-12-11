import { ReactNode } from 'react';
import { StyleSheet, View } from 'react-native';
import { colors } from '../theme';
import AvatarBackground, { AvatarBackgroundKind } from './AvatarBackground';

// A frame with a sky background, for a profile picture or a background tile.
//
// The border is drawn as a separate ring on top, not as the frame's own border.
// With the frame's own border, the sky stops just inside it and phones leave a thin
// line of the color underneath along the curved edge. Now the sky fills the whole
// frame and the ring covers its edge.
export default function AvatarFrame(props: {
  size: number;
  radius: number;
  background: AvatarBackgroundKind;
  borderColor?: string;
  children?: ReactNode;
}) {
  const shape = { width: props.size, height: props.size, borderRadius: props.radius };
  return (
    <View style={[styles.frame, shape]}>
      <View style={styles.bleed}>
        <AvatarBackground kind={props.background} />
      </View>
      {props.children}
      <View
        pointerEvents="none"
        style={[
          StyleSheet.absoluteFill,
          styles.ring,
          { borderRadius: props.radius, borderColor: props.borderColor ?? colors.glassBorder },
        ]}
      />
    </View>
  );
}

const styles = StyleSheet.create({
  frame: {
    overflow: 'hidden',
    alignItems: 'center',
    justifyContent: 'center',
  },
  // A little bigger than the frame, so the sky always reaches the very edge.
  bleed: {
    position: 'absolute',
    top: -2,
    left: -2,
    right: -2,
    bottom: -2,
  },
  ring: {
    borderWidth: 2,
  },
});
