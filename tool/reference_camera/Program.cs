using System.Text.Json;
using System.Security.Cryptography;
using OpenBoardAnim.Utilities;

if (args.Length != 2) throw new ArgumentException("Pass original CameraTransformMath.cs and output JSON paths.");
var cases = new List<object>();
foreach (var size in new[] { (960d, 540d), (540d, 960d), (540d, 540d), (1920d, 1080d) })
foreach (var zoom in new[] { .1, .8, 1, 4 })
foreach (var ease in Enum.GetValues<CameraEasing>())
foreach (var fraction in new[] { -.5, 0, .1, .25, .3, .5, .75, .9, 1, 1.5 })
{
    var from = CameraTransformMath.ComputeTransform(-25, 75, zoom, size.Item1, size.Item2);
    var to = CameraTransformMath.ComputeTransform(300, 210, 1.5, size.Item1, size.Item2);
    var p = CameraTransformMath.ApplyEasing(fraction, ease);
    // ApplyCameraState's interpolation, with endpoint transforms from the original utility.
    cases.Add(new { width = size.Item1, height = size.Item2, zoom, ease = (int)ease, fraction,
        scale = from.Scale + (to.Scale - from.Scale) * p,
        x = from.TranslateX + (to.TranslateX - from.TranslateX) * p,
        y = from.TranslateY + (to.TranslateY - from.TranslateY) * p });
}
var sourceHash = Convert.ToHexString(SHA256.HashData(File.ReadAllBytes(args[0]))).ToLowerInvariant();
File.WriteAllText(args[1], JsonSerializer.Serialize(new { sourceSha256 = sourceHash, cases }, new JsonSerializerOptions { WriteIndented = true }));
Console.WriteLine($"Generated {cases.Count} cases from original C# camera math.");

// ExportRenderHandler samples at 30 fps and uses Math.Round's default
// midpoint-to-even rule (RenderSceneAsync / RenderTransitionAsync).
var frameCases = new List<object>();
for (int n = 0; n < 120; n++) {
    var midpoint = (n + .5) / 30;
    foreach (var duration in new[] { Math.BitDecrement(midpoint), midpoint, Math.BitIncrement(midpoint) }) {
        int count = Math.Max(1, (int)Math.Round(duration * 30));
        frameCases.Add(new { duration, count, lastTime = (count - 1) / 30.0, withHold = count + 15 });
    }
}
File.WriteAllText(Path.Combine(Path.GetDirectoryName(args[1])!, "export_frames.json"), JsonSerializer.Serialize(frameCases, new JsonSerializerOptions { WriteIndented = true }));
Console.WriteLine($"Generated {frameCases.Count} export rounding boundary cases using .NET Math.Round.");

var trimCases = new List<object>();
foreach (var start in new[] { 0d, .125, .4, 1 })
foreach (var end in new[] { 0d, start, Math.Max(0, start - .1), start + .5 })
    trimCases.Add(new { start, end, args = ExportProgressMath.BuildTrimArgs(start, end) });
File.WriteAllText(Path.Combine(Path.GetDirectoryName(args[1])!, "audio_trim.json"), JsonSerializer.Serialize(trimCases, new JsonSerializerOptions { WriteIndented = true }));
Console.WriteLine($"Generated {trimCases.Count} trim cases by calling original ExportProgressMath.BuildTrimArgs.");
