// The look of the app: a dark, neon retro theme.
// Change a color here and it changes everywhere in the app.

export const colors = {
  // Backgrounds: neutral dark grays that match Apple's dark map
  background: '#121214',
  panel: '#1c1c1f', // panels and cards
  input: '#2a2a2e', // text fields

  // Neon accents
  pink: '#ff2a6d', // stops
  cyan: '#05d9e8', // start, buttons and links
  yellow: '#f9c80e', // end point (truck stop)
  purple: '#9d4edd', // extra accent
  panelEdge: '#05d9e8', // the glowing edge of panels

  // Text
  text: '#f5f3ff',
  textMuted: '#9a9aa5',
  textOnNeon: '#121214', // dark text on a neon background
  error: '#ff6b8b',

  border: '#3a3a40',
};

// A neon glow around an element (works on iPhone through the shadow).
// `strength` goes from 0 (no glow) to 1 (full glow).
export function glow(color: string, strength = 0.9) {
  return {
    shadowColor: color,
    shadowOpacity: strength,
    shadowRadius: 8,
    shadowOffset: { width: 0, height: 0 },
  };
}
