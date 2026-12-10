// The look of the app: a dark, neon retro theme.
// Change a color here and it changes everywhere in the app.

export const colors = {
  // Backgrounds
  background: '#0d0221', // deep night purple
  panel: '#1a0b2e', // slightly lighter, for panels and cards
  input: '#26133f', // text fields

  // Neon accents
  pink: '#ff2a6d', // stops
  cyan: '#05d9e8', // start, buttons and links
  yellow: '#f9c80e', // end point (truck stop)
  purple: '#9d4edd', // borders and details

  // Text
  text: '#f5f3ff',
  textMuted: '#9d8ec7',
  textOnNeon: '#0d0221', // dark text on a neon background
  error: '#ff6b8b',

  border: '#3c2a5c',
};

// A neon glow around an element (works on iPhone through the shadow).
export function glow(color: string) {
  return {
    shadowColor: color,
    shadowOpacity: 0.9,
    shadowRadius: 8,
    shadowOffset: { width: 0, height: 0 },
  };
}
