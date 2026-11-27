using System.IO;
using System.Security.Cryptography;
using System.Text.Json;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using SharpVectors.Converters;
using SharpVectors.Renderers.Wpf;

internal static class Program
{
    // Matches GeometryHelper.ConvertToGeometry's recursion: pens and clips
    // are not transferred to animated geometry in the reference application.
    private static Geometry ConvertToGeometry(DrawingGroup group)
    {
        var result = new GeometryGroup();
        foreach (var drawing in group.Children)
        {
            if (drawing is GeometryDrawing gd && gd.Geometry != null)
                result.Children.Add(gd.Geometry);
            else if (drawing is DrawingGroup child)
                result.Children.Add(ConvertToGeometry(child));
        }
        result.Transform = group.Transform;
        return result;
    }

    private static double[] Bounds(Rect r) => r.IsEmpty ? null :
        new[] { r.Left, r.Top, r.Right, r.Bottom };

    private static double[] PixelBounds(DrawingGroup group, string imagePath)
    {
        const int scale = 4, width = 400 * scale, height = 300 * scale;
        var visual = new DrawingVisual();
        using (var dc = visual.RenderOpen())
        {
            dc.PushTransform(new ScaleTransform(scale, scale));
            dc.DrawDrawing(group);
        }
        var bitmap = new RenderTargetBitmap(width, height, 96, 96, PixelFormats.Pbgra32);
        bitmap.Render(visual);
        var encoder = new PngBitmapEncoder();
        encoder.Frames.Add(BitmapFrame.Create(bitmap));
        using (var stream = File.Create(imagePath)) encoder.Save(stream);
        var pixels = new byte[width * height * 4];
        bitmap.CopyPixels(pixels, width * 4, 0);
        int left = width, top = height, right = -1, bottom = -1;
        for (int y = 0; y < height; y++)
        for (int x = 0; x < width; x++)
        {
            if (pixels[(y * width + x) * 4 + 3] <= 16) continue;
            left = Math.Min(left, x); top = Math.Min(top, y);
            right = Math.Max(right, x); bottom = Math.Max(bottom, y);
        }
        return right < 0 ? null : new[] { left / (double)scale, top / (double)scale,
            (right + 1) / (double)scale, (bottom + 1) / (double)scale };
    }

    // Mirrors SceneTimelineEngine's flattened figures, explicit-edge lengths,
    // default WPF miter pen and one-entry dash array during hand drawing.
    private static object[] Animation(PathGeometry flattened, string frames, string relative, int index)
    {
        var output = new List<object>();
        foreach (double fraction in new[] { 0.125, 0.5, 0.875 })
        {
            var drawing = new DrawingGroup();
            foreach (var figure in flattened.Figures)
            {
                var points = new List<Point> { figure.StartPoint };
                foreach (var segment in figure.Segments)
                {
                    if (segment is LineSegment line) points.Add(line.Point);
                    else if (segment is PolyLineSegment poly) points.AddRange(poly.Points);
                }
                double length = 0;
                for (int i = 1; i < points.Count; i++) length += (points[i] - points[i-1]).Length;
                if (length <= 0) continue;
                var pen = new Pen(Brushes.Black, 2) {
                    DashStyle = new DashStyle(new[] { length }, length * (1 - fraction))
                };
                var geometry = new PathGeometry(new[] { figure.Clone() });
                geometry.Transform = flattened.Transform;
                drawing.Children.Add(new GeometryDrawing(null, pen, geometry));
            }
            string name = $"{index:D4}-animation-{fraction}.png";
            PixelBounds(drawing, Path.Combine(frames, name));
            output.Add(new { fraction, width = 2, frameFile = $"{relative}/{name}" });
        }
        return output.ToArray();
    }

    private static IEnumerable<object> Pens(DrawingGroup group)
    {
        foreach (var child in group.Children)
        {
            if (child is GeometryDrawing g && g.Pen != null)
                yield return new { join = g.Pen.LineJoin.ToString(),
                    limit = g.Pen.MiterLimit, width = g.Pen.Thickness,
                    cap = g.Pen.StartLineCap.ToString() };
            else if (child is DrawingGroup nested)
                foreach (var pen in Pens(nested)) yield return pen;
        }
    }

    [STAThread]
    private static void Main(string[] args)
    {
        if (args.Length != 2)
            throw new ArgumentException("Usage: reference_svg INPUT.json OUTPUT.json");
        var bytes = File.ReadAllBytes(args[0]);
        using var input = JsonDocument.Parse(bytes);
        var frameFolder = $"frames/{Path.GetFileNameWithoutExtension(args[1])}";
        var frames = Path.Combine(Path.GetDirectoryName(Path.GetFullPath(args[1]))!, frameFolder);
        Directory.CreateDirectory(frames);
        var cases = new List<object>();
        foreach (var item in input.RootElement.EnumerateArray())
        {
            var svg = item.GetProperty("svg").GetString();
            // Same reader/settings as original GeometryHelper.GetPathGeometryFromSVG.
            DrawingGroup group;
            object fontProbe = null;
            if (item.TryGetProperty("text", out var text))
            {
                var fontRoot = Path.Combine(Path.GetDirectoryName(Path.GetFullPath(args[1]))!, "reference-font");
                Directory.CreateDirectory(fontRoot);
                var fontPath = Path.Combine(fontRoot, "NotoSans-Regular.ttf");
                if (!File.Exists(fontPath)) File.Copy("assets/fonts/NotoSans-Regular.ttf", fontPath);
                var family = new FontFamily(new Uri(fontRoot + Path.DirectorySeparatorChar), "./#Noto Sans");
                var face = new Typeface(family, FontStyles.Normal, FontWeights.Normal, FontStretches.Normal);
                face.TryGetGlyphTypeface(out var glyphFace);
                if (glyphFace == null || !Path.GetFileName(glyphFace.FontUri.LocalPath).Equals("NotoSans-Regular.ttf", StringComparison.OrdinalIgnoreCase))
                    throw new InvalidDataException("Reference selected an unexpected font file");
                fontProbe = new { uri = glyphFace.FontUri.ToString(),
                    sha256 = Convert.ToHexString(SHA256.HashData(File.ReadAllBytes(glyphFace.FontUri.LocalPath))).ToLowerInvariant(),
                    advances = text.GetString().Where(ch => ch != '\n').Select(ch => new {
                        ch, advance = glyphFace != null && glyphFace.CharacterToGlyphMap.TryGetValue(ch, out var glyphIndex)
                            ? glyphFace.AdvanceWidths[glyphIndex] * 48 : -1 }).ToArray() };
                var formatted = new FormattedText(text.GetString(),
                    System.Globalization.CultureInfo.GetCultureInfo("en-US"), FlowDirection.LeftToRight,
                    new Typeface(family, FontStyles.Normal, FontWeights.Normal, FontStretches.Normal),
                    48, Brushes.Black, 1);
                var outline = formatted.BuildGeometry(new Point(0, 0));
                var bounds = outline.Bounds;
                outline.Transform = new TranslateTransform(20 - bounds.Left, 20 - bounds.Top);
                group = new DrawingGroup();
                group.Children.Add(new GeometryDrawing(Brushes.Black, null, outline));
            }
            else group = new FileSvgReader(new WpfDrawingSettings()).Read(new StringReader(svg));
            if (group == null) throw new InvalidDataException("SharpVectors returned no drawing");
            var geometry = ConvertToGeometry(group);
            var flattened = geometry.GetFlattenedPathGeometry();
            var matrix = flattened.Transform?.Value ?? Matrix.Identity;
            cases.Add(new {
                id = item.GetProperty("id").GetString(),
                paintBounds = Bounds(group.Bounds),
                pixelBounds = PixelBounds(group, Path.Combine(frames, $"{cases.Count:D4}.png")),
                frameFile = $"{frameFolder}/{cases.Count:D4}.png",
                pens = Pens(group).ToArray(),
                fontProbe,
                animation = item.TryGetProperty("captureAnimation", out var flag) && flag.GetBoolean()
                    ? Animation(flattened, frames, frameFolder, cases.Count) : Array.Empty<object>(),
                geometryBounds = Bounds(geometry.Bounds),
                flattenedTransform = new[] {
                    matrix.M11, matrix.M12,
                    matrix.M21, matrix.M22,
                    matrix.OffsetX, matrix.OffsetY
                },
                figures = flattened.Figures.Select(f => new {
                    closed = f.IsClosed,
                    start = new[] { f.StartPoint.X, f.StartPoint.Y },
                    segments = f.Segments.Select(s => s switch {
                        LineSegment l => new[] { new[] { l.Point.X, l.Point.Y } },
                        PolyLineSegment p => p.Points.Select(q => new[] { q.X, q.Y }).ToArray(),
                        _ => throw new InvalidDataException("Unexpected flattened segment")
                    }).ToArray()
                }).ToArray()
            });
        }
        var output = new {
            schema = 1,
            inputSha256 = Convert.ToHexString(SHA256.HashData(bytes)).ToLowerInvariant(),
            runtime = System.Runtime.InteropServices.RuntimeInformation.FrameworkDescription,
            os = System.Runtime.InteropServices.RuntimeInformation.OSDescription,
            sharpVectors = typeof(FileSvgReader).Assembly.FullName,
            cases
        };
        File.WriteAllText(args[1], JsonSerializer.Serialize(output,
            new JsonSerializerOptions { WriteIndented = true }));
    }
}
