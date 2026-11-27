import fs from 'node:fs';

await import('../web/mb_harfbuzz_bridge.js');

const bytes = new Uint8Array(
  fs.readFileSync(new URL('../assets/fonts/NotoSansArabic.ttf', import.meta.url)),
);
const shape = (text, weight = 400) =>
  globalThis.mbShapeText(
    'noto-sans-arabic-verification',
    bytes,
    text,
    'rtl',
    4096,
    weight,
  ).then(JSON.parse);
const width = (result) =>
  result.glyphs.reduce((sum, glyph) => sum + glyph.xAdvance, 0);

const joined = await shape('لا');
const separated = await shape('ل\u200cا');
const bold = await shape('العربية', 700);
const regular = await shape('العربية');

if (!joined.glyphs.length || !joined.glyphs.every((g) => g.commands.length)) {
  throw new Error('HarfBuzz did not return vector glyph outlines.');
}
if (width(joined) >= width(separated)) {
  throw new Error('Arabic joining is not reflected in shaped width.');
}
if (JSON.stringify(regular.glyphs.map((g) => g.commands)) ===
    JSON.stringify(bold.glyphs.map((g) => g.commands))) {
  throw new Error('The variable-font weight axis did not change outlines.');
}

process.stdout.write(JSON.stringify({
  joinedGlyphs: joined.glyphs.length,
  separatedGlyphs: separated.glyphs.length,
  joinedWidth: width(joined),
  separatedWidth: width(separated),
  vectorOutlines: true,
  boldOutlinesDiffer: true,
}));
