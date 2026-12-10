// The look of the app: dark navy with neon accents, based on Sophie's design concept.
// Change a color here and it changes everywhere in the app.

export const colors = {
  // Backgrounds
  background: '#091224', // darkest navy, behind everything
  panel: '#0b1325', // panels and cards
  input: '#15213b', // text fields
  panelGlass: 'rgba(11,19,37,0.58)', // the panel color, see-through, for frosted glass
  panelGlassLight: 'rgba(11,19,37,0.35)', // clearer glass, for the small floating card
  glassBorder: 'rgba(255,255,255,0.14)', // thin light edge of glass pills

  // Accents
  cyan: '#33e3fc', // main color: start, buttons, links, active tabs
  purple: '#9a61fd', // stops (and later: XP and levels)
  amber: '#f5b54a', // end point (truck stop), and later: premium

  // Text
  text: '#ffffff',
  textMuted: '#a0a6bb',
  textOnAccent: '#091224', // dark text on a cyan, purple or amber background
  error: '#ff6b8b',

  border: '#22314f',
};

// A soft neon glow around an element, in the given color (works on iPhone).
export function glow(color: string) {
  return {
    shadowColor: color,
    shadowOpacity: 0.9,
    shadowRadius: 10,
    shadowOffset: { width: 0, height: 0 },
  };
}

// A retro sunset, like the sky behind a highway at dusk.
// The colors run diagonally, from the bottom left (invisible) to the top right corner.
export const sunset = {
  colors: [
    'rgba(11,19,37,0)', // invisible
    'rgba(11,19,37,0)', // still invisible: so the edges of the glow never show
    'rgba(123,44,191,0.45)', // purple
    'rgba(255,72,120,0.5)', // pink
    'rgba(255,160,70,0.55)', // orange, in the corner
  ],
  // Where each color sits along the diagonal, from 0 (start) to 1 (corner).
  locations: [0, 0.5, 0.7, 0.85, 1],
} as const;

// Gradients for buttons, from top to bottom.
export const gradients = {
  cyan: ['#6cf3ff', '#1fc8ef'], // main buttons
  amber: ['#ffb850', '#fb8c35'], // end point and premium
  purple: ['#7b5cff', '#c77dff'], // XP bars, from left to right
} as const;

// Sizes that are the same everywhere in the app.
export const sizes = {
  buttonHeight: 48, // buttons and text fields
  smallButtonHeight: 36,
  cardRadius: 22,
  tileRadius: 18,
};

// Text styles that are the same everywhere in the app.
export const type = {
  // The title of a screen or panel: big, bold and italic, like the logo.
  title: { fontSize: 24, fontWeight: '800', fontStyle: 'italic', color: colors.text },
  // A small title above a group of things, like "STOPS" or "STRIPE COLOR".
  label: {
    fontSize: 13,
    fontWeight: '700',
    textTransform: 'uppercase',
    letterSpacing: 1.5,
    color: colors.textMuted,
  },
  // The title of a card, like "About" or "Friends".
  cardTitle: { fontSize: 16, fontWeight: '700', color: colors.text },
  body: { fontSize: 16, color: colors.text },
  hint: { fontSize: 14, color: colors.textMuted },
  button: { fontSize: 16, fontWeight: '700' },
  smallButton: { fontSize: 14, fontWeight: '700' },
} as const;
