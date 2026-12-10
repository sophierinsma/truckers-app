// Turns the 3D truck model (.glb) into a TypeScript file with the model as text (base64).
// That way the app can load the model without any special file handling.
//
// Run it again after changing the model:
//   node scripts/embed-model.js

const fs = require('fs');
const path = require('path');

const source = path.join(__dirname, '..', 'assets', 'models', 'stylized-european-truck.glb');
const target = path.join(__dirname, '..', 'src', 'three', 'truckModel.ts');

const base64 = fs.readFileSync(source).toString('base64');
fs.writeFileSync(
  target,
  `// Made by scripts/embed-model.js from assets/models/stylized-european-truck.glb.\n` +
    `// Don't edit this file by hand: change the model and run the script again.\n` +
    `export const truckModelBase64 =\n  '${base64}';\n`,
);
console.log(`Wrote ${target} (${Math.round(base64.length / 1024)} KB)`);
