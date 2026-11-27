/// Keep developer diagnostics in Artwork; present one actionable import notice.
String? svgImportNotice(List<String> warnings) {
  if (warnings.isEmpty) return null;
  if (warnings.every(
    (w) => w.startsWith('Stroked ') && w.contains('viewport bounds retained'),
  )) {
    return 'SVG imported with its original margins to protect stroke edges.';
  }
  return 'SVG imported. Some effects may look different during drawing. Preview the animation before exporting.';
}
