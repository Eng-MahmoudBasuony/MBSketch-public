// Local, offline HarfBuzz bridge used by MBSketch's vector text renderer.
// harfbuzzjs is loaded lazily so application startup is not blocked by WASM.
(function () {
  const ready = import('./vendor/harfbuzzjs/index.mjs');
  const fonts = new Map();

  globalThis.mbShapeText = async function (
    fontKey,
    fontBytes,
    text,
    direction,
    scale,
    weight,
  ) {
    const hb = await ready;
    let cached = fonts.get(fontKey);
    if (!cached) {
      const blob = new hb.Blob(fontBytes);
      const face = new hb.Face(blob, 0);
      if (!face.upem) throw new Error('Invalid font data');
      cached = { blob, face, font: new hb.Font(face) };
      fonts.set(fontKey, cached);
    }

    const font = cached.font;
    font.setScale(scale, scale);
    font.setVariations([new hb.Variation('wght', weight)]);

    const buffer = new hb.Buffer();
    buffer.addText(text);
    buffer.setDirection(
      direction === 'rtl' ? hb.Direction.RTL : hb.Direction.LTR,
    );
    buffer.guessSegmentProperties();
    hb.shape(font, buffer);

    const glyphs = buffer.getGlyphInfosAndPositions().map((glyph) => ({
      glyphId: glyph.codepoint,
      cluster: glyph.cluster,
      xAdvance: glyph.xAdvance,
      yAdvance: glyph.yAdvance,
      xOffset: glyph.xOffset,
      yOffset: glyph.yOffset,
      commands: font.glyphToJson(glyph.codepoint),
    }));
    return JSON.stringify({ glyphs });
  };
})();
