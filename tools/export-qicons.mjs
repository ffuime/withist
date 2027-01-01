// Qicons (https://ffui.me/qicons/) から使うアイコンだけを Assets.xcassets に書き出す。
//   node tools/export-qicons.mjs [手元の icons.js]
// 配布ファイルは実行せず、データ(JSON)の行だけを読む。
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const out = path.join(root, 'Withist/Assets.xcassets/Qicons');

const ui = `star heart filter sort settings plus check edit trash undo close map-pin external-link image-plus
image calendar user sun moon contrast key tag download upload info search link-off list check-circle bell eye`;
const genre = `utensils coffee cake ramen sushi beer pizza suitcase plane train car compass tent onsen mountain
beach-umbrella wave flower cherry-blossom snowflake fireworks ferris-wheel dice joystick theater clapperboard music
palette camera book soccer ski dumbbell shopping-bag gift ticket home sofa bulb graduation-cap handshake
calendar-heart notebook message-heart photo-frame family baby pill ring trophy yen shapes`;
const avatar = `cat dog rabbit bear panda penguin fox hamster frog duck koala owl whale smile crown`;

const words = s => s.split(/\s+/);
const styles = new Map();
const want = (names, ...st) => names.forEach(n => st.forEach(s => styles.set(n, (styles.get(n) ?? new Set()).add(s))));
want(words(ui), 'outline');
want(['star', 'heart', 'filter', 'map-pin'], 'fill');
want([...words(genre), 'star', 'heart', 'map-pin'], 'outline', 'duotone');
want([...words(avatar), 'star', 'heart', 'user'], 'fill');

const src = process.argv[2]
  ? fs.readFileSync(process.argv[2], 'utf8')
  : await fetch('https://ffui.me/qicons/icons.js').then(r => r.text());
const line = src.split('\n').find(l => l.startsWith('window.Q_ICONS='));
const icons = new Map(JSON.parse(line.slice('window.Q_ICONS='.length).replace(/;\s*$/, '')).map(i => [i.n, i]));

function svg(i, style) {
  const line = style === 'outline';
  const body = line
    ? i.o.map(p => p.solid ? `<path fill="#000" stroke="none" d="${p.d}"/>` : `<path${p.w ? ` stroke-width="${p.w}"` : ''} d="${p.d}"/>`).join('')
    : style === 'fill' ? `<path d="${i.f}"/>`
    : (i.d.q ? `<path opacity=".4" d="${i.d.q}"/>` : '') + (i.d.p ? `<path d="${i.d.p}"/>` : '');
  const attr = line ? 'fill="none" stroke="#000" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"' : 'fill="#000"';
  return `<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" ${attr}>${body}</svg>\n`;
}

const info = { author: 'xcode', version: 1 };
const json = o => JSON.stringify(o, null, 2) + '\n';
fs.rmSync(out, { recursive: true, force: true });
fs.mkdirSync(out, { recursive: true });
fs.writeFileSync(path.join(out, 'Contents.json'), json({ info, properties: { 'provides-namespace': false } }));
let count = 0;
for (const [name, set] of [...styles].sort()) {
  const icon = icons.get(name);
  if (!icon) throw new Error(`Qicons にありません: ${name}`);
  for (const style of set) {
    const asset = `q-${name}${style === 'outline' ? '' : style === 'fill' ? '-fill' : '-duotone'}`;
    const dir = path.join(out, `${asset}.imageset`);
    fs.mkdirSync(dir);
    fs.writeFileSync(path.join(dir, `${asset}.svg`), svg(icon, style));
    fs.writeFileSync(path.join(dir, 'Contents.json'), json({
      images: [{ filename: `${asset}.svg`, idiom: 'universal' }], info,
      properties: { 'preserves-vector-representation': true, 'template-rendering-intent': 'template' },
    }));
    count++;
  }
}
console.log(`${count} 個のアイコンを書き出しました`);
