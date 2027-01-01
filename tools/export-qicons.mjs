// Qicons (https://ffui.me/qicons/) から使うアイコンだけを Assets.xcassets に書き出す。
//   node tools/export-qicons.mjs [手元の icons.js]
// 配布ファイルは実行せず、データ(JSON)の行だけを読む。
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const out = path.join(root, 'Withist/Assets.xcassets/Qicons');

const ui = `star heart sort settings settings-4 plus check edit trash undo close map-pin external-link image-plus
image calendar user sun moon contrast key tag download upload info search bell link crop dice check-circle
lock users user-plus user-minus refresh`;

// カテゴリのアイコン。見出しごとに選べる
const category = {
  'ごはん': `utensils chef-hat onigiri rice-bowl bento ramen soba sushi takoyaki okonomiyaki hot-pot yakitori gyoza ebi-fry
    curry omurice spaghetti pizza burger sandwich croissant steak cheese salad soup`,
  'カフェ・お酒': `coffee iced-coffee green-tea bubble-tea juice beer wine champagne sake whiskey cocktail cake pancakes pudding
    parfait crepe ice-cream shaved-ice donut cookie macaron chocolate candy dango taiyaki strawberry peach`,
  'おでかけ': `suitcase plane train shinkansen car camper bus bike motorcycle ship sailboat cable-car helicopter rocket
    hot-air-balloon passport map map-pin compass signpost footprints tent campfire picnic-basket hiking-boot onsen torii castle
    church mt-fuji tower pagoda bridge lighthouse island hotel cafe restaurant store park stadium camera binoculars`,
  '自然・季節': `mountain wave waterfall sunset beach-umbrella sun moon-stars cloud rainbow snowflake flame leaf maple-leaf
    flower cherry-blossom sunflower rose bouquet tulip hydrangea clover tree palm-tree cactus potted-plant fireworks sparkler
    lantern uchiwa tsukimi pumpkin christmas-tree snowman kadomatsu shooting-star planet galaxy telescope`,
  'いきもの': `cat dog rabbit hamster bear panda koala fox penguin owl bird chick dolphin whale tropical-fish jellyfish turtle
    butterfly otter capybara elephant giraffe lion horse unicorn dinosaur paw`,
  '遊び・趣味': `ferris-wheel roller-coaster circus-tent party-hat balloon dice puzzle joystick gamepad playing-card darts
    billiards bowling karaoke theater clapperboard popcorn ticket music headphones guitar piano record-player palette brush
    book-open manga origami-crane yarn teddy-bear gacha magic-wand crystal-ball`,
  'スポーツ': `soccer baseball basketball tennis volleyball golf shuttlecock swimming running hiking yoga-mat dumbbell ski
    snowboard surfboard ice-skate skateboard fishing-rod boxing-glove trophy medal flag`,
  '買いもの・おしゃれ': `shopping-bag cart gift wallet yen piggy-bank t-shirt dress kimono hoodie coat sneaker high-heel cap
    straw-hat handbag sunglasses glasses watch ring necklace earrings lipstick perfume gem crown`,
  '暮らし': `home building bed sofa lamp bulb bath shower fridge washing-machine frying-pan kettle mug candle vase photo-frame
    bookshelf tv laptop smartphone tools paint-roller scissors watering-can baby-bottle pill tooth key`,
  '人・気持ち': `heart hand-heart heart-hands handshake users family couple baby wedding-rings love-letter message-heart quote
    calendar-heart smile laugh pray peace thumbs-up raising-hand`,
  '学び・記録': `graduation-cap book notebook pencil sticky-note list-check calendar clock hourglass target briefcase globe
    translate flask microscope chart-growth bookmark star sparkles shapes`,
};
const avatar = `smile laugh wink cool nerd star-eyes angel-face cat dog rabbit hamster bear panda koala fox wolf raccoon red-panda
squirrel lion tiger monkey pig sheep alpaca elephant giraffe hedgehog capybara otter seal penguin owl chick duck flamingo frog
turtle whale dolphin octopus unicorn dinosaur ghost robot alien astronaut onigiri strawberry sunflower cherry-blossom crown star
heart user`;

const words = s => s.trim().split(/\s+/);
const groups = Object.entries(category).map(([title, names]) => [title, words(names)]);
const styles = new Map();
const want = (names, ...st) => names.forEach(n => st.forEach(s => styles.set(n, (styles.get(n) ?? new Set()).add(s))));
want(words(ui), 'outline');
want(['star', 'heart', 'map-pin'], 'fill');
groups.forEach(([, names]) => want(names, 'outline', 'duotone'));
want(words(avatar), 'fill');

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

// 選ぶ画面で使う一覧と、読み上げ用の日本語名
const seen = new Set();
groups.forEach(([title, names]) => names.forEach(n => {
  if (seen.has(n)) throw new Error(`${title} で重複: ${n}`);
  seen.add(n);
}));
const q = s => JSON.stringify(s);
const wrap = list => list.reduce((rows, s) => {
  const last = rows.at(-1);
  if (last && (last + s).length < 120) rows[rows.length - 1] = `${last} ${s},`; else rows.push(`${s},`);
  return rows;
}, []).join('\n            ');
fs.writeFileSync(path.join(root, 'Withist/Components/IconCatalog.swift'), `// tools/export-qicons.mjs が書き出す。手で直さない
enum IconCatalog {
    /// カテゴリで選べるアイコン
    static let category: [String] = [
${groups.map(([title, names]) => `            // ${title}
            ${wrap(names.map(q))}`).join('\n')}
    ]

    /// 検索で使う言葉。カテゴリの見出し、名前、読み、関連する言葉
    private static let words: [String: String] = [
            ${wrap(groups.flatMap(([title, names]) => names.map(n => {
              const i = icons.get(n);
              return `${q(n)}: ${q([...new Set([title, i.ja, n, ...(i.y ?? []), ...(i.t ?? [])])].join(' '))}`;
            })))}
    ]

    private static let keys = words.mapValues(\\.searchKey)

    /// 空なら全部。空白で区切ると、すべてに当てはまるものに絞る
    static func search(_ text: String) -> [String] {
        let words = text.searchKey.split(whereSeparator: \\.isWhitespace)
        return category.filter { icon in words.allSatisfy { keys[icon]?.contains($0) == true } }
    }

    static let avatar: [String] = [
            ${wrap(words(avatar).map(q))}
    ]

    /// 読み上げ用の名前
    static let names: [String: String] = [
            ${wrap([...new Set([...seen, ...words(avatar)])].sort().map(n => `${q(n)}: ${q(icons.get(n).ja)}`))}
    ]
}
`);
