using System.IO;
using System.Text.Json;
using System.Security.Cryptography;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using OpenBoardAnim.Models;
using OpenBoardAnim.Utils;
using OpenBoardAnim.Utilities;
using SharpVectors.Converters;
using SharpVectors.Renderers.Wpf;
class Program {
 [STAThread] static void Main(string[] args) {
  var input=File.ReadAllBytes(args[0]);var root=JsonDocument.Parse(input).RootElement;
  var width=root.GetProperty("width").GetDouble();var height=root.GetProperty("height").GetDouble();
  var scene=new SceneModel();
  foreach(var g in root.GetProperty("graphics").EnumerateArray()) {
   var drawing=new FileSvgReader(new WpfDrawingSettings()).Read(new StringReader(g.GetProperty("svg").GetString()));
   scene.Graphics.Add(new DrawingModel {ImgDrawingGroup=drawing,X=g.GetProperty("x").GetDouble(),Y=g.GetProperty("y").GetDouble(),Width=g.GetProperty("width").GetDouble(),Height=g.GetProperty("height").GetDouble(),Delay=g.GetProperty("delay").GetDouble(),Duration=g.GetProperty("duration").GetDouble()});
  }
  scene.CameraEffects.Add(new CameraEffectModel {StartTime=1,EndTime=3,StartFocusX=width/2,StartFocusY=height/2,StartZoom=1,EndFocusX=width/2,EndFocusY=height/2,EndZoom=1.15,Easing=CameraEasing.EaseInOut});
  var canvas=new Canvas{Width=width,Height=height,Background=Brushes.White,ClipToBounds=true};
  var scale=new ScaleTransform();var translate=new TranslateTransform();var transforms=new TransformGroup();transforms.Children.Add(scale);transforms.Children.Add(translate);canvas.RenderTransform=transforms;
  var host=new Canvas{Width=width,Height=height,Background=Brushes.White,ClipToBounds=true};host.Children.Add(canvas);
  var plan=SceneTimelineEngine.BuildScenePlan(canvas,scene,EntranceStyle.HandDrawn,Brushes.Black,2,width,height);
  var frames=new List<object>();var directory=Path.GetDirectoryName(Path.GetFullPath(args[1]))!;Directory.CreateDirectory(Path.Combine(directory,"scene-frames"));
  foreach(var t in root.GetProperty("times").EnumerateArray().Select(v=>v.GetDouble())) {
   foreach(var g in plan.GraphicPlans) SceneTimelineEngine.ApplyGraphicState(g,t,null);
   SceneTimelineEngine.ApplyCameraState(plan.CameraPlans,scale,translate,t);
   host.Measure(new Size(width,height));host.Arrange(new Rect(0,0,width,height));host.UpdateLayout();
   var bitmap=new RenderTargetBitmap((int)width*4,(int)height*4,384,384,PixelFormats.Pbgra32);bitmap.Render(host);
   var name=$"scene-frames/{frames.Count:D4}.png";var encoder=new PngBitmapEncoder();encoder.Frames.Add(BitmapFrame.Create(bitmap));using(var f=File.Create(Path.Combine(directory,name)))encoder.Save(f);
   frames.Add(new {time=t,frameFile=name});
  }
  File.WriteAllText(args[1],JsonSerializer.Serialize(new {inputSha256=Convert.ToHexString(SHA256.HashData(input)).ToLowerInvariant(),sourceSha256=Convert.ToHexString(SHA256.HashData(File.ReadAllBytes("tool/reference_scene/original/SceneTimelineEngine.cs"))).ToLowerInvariant(),duration=plan.Duration,frames},new JsonSerializerOptions{WriteIndented=true}));
 }
}
