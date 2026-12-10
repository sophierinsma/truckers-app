// The look of the app: dark navy with neon accents, based on Sophie's design concept.
// Change a color here and it changes everywhere in the app.

export const colors = {
  // Backgrounds
  background: '#0c1020', // darkest navy, behind everything
  panel: '#1b2138', // panels and cards
  input: '#252b45', // text fields

  // Accents
  cyan: '#33e3fc', // main color: start, buttons, links, active tabs
  purple: '#9a61fd', // stops (and later: XP and levels)
  amber: '#f5b54a', // end point (truck stop), and later: premium

  // Text
  text: '#ffffff',
  textMuted: '#a0a6bb',
  textOnAccent: '#0c1020', // dark text on a cyan, purple or amber background
  error: '#ff6b8b',

  border: '#2c3350',
};

// Gradients for buttons, from top to bottom.
export const gradients = {
  cyan: ['#6cf3ff', '#1fc8ef'], // main buttons
  amber: ['#ffb850', '#fb8c35'], // end point and premium
  purple: ['#7b5cff', '#c77dff'], // XP bars, from left to right
} as const;
