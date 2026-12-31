const fs = require('node:fs');
const path = require('node:path');
const assets = path.resolve(__dirname, '../../mobile/assets/at_table');
const files = {
  LOGO: ['image/png', 'onboarding-logo.png'],
  FONT: ['font/ttf', 'InstrumentSerif-Regular.ttf'],
  TOAST: ['image/jpeg', 'meal_inspiration/avocado-egg-toast.jpg'],
  YOG: ['image/jpeg', 'meal_inspiration/greek-yogurt-granola.jpg'],
  PASTA: ['image/jpeg', 'meal_inspiration/burrata-tomato-pasta.jpg'],
};
let html = fs.readFileSync(path.join(__dirname, 'source.html'), 'utf8');
for (const [key, [mime, file]] of Object.entries(files)) {
  const data = fs.readFileSync(path.join(assets, file)).toString('base64');
  html = html.replaceAll(key, 'data:' + mime + ';base64,' + data);
}
fs.writeFileSync(path.join(__dirname, 'index.html'), html);
