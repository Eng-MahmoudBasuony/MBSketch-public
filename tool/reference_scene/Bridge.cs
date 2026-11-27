using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using OpenBoardAnim.Utilities;
namespace OpenBoardAnim.Models {
 public enum EntranceStyle { HandDrawn, FadeIn, PopIn }
 public class GraphicModelBase { public double X,Y,Width,Height,Delay,Duration; public bool IsVisible=true; }
 public class DrawingModel:GraphicModelBase { public DrawingGroup ImgDrawingGroup; }
 public class TextModel:GraphicModelBase { public Geometry TextGeometry; }
 public class CameraEffectModel { public double StartTime,EndTime,StartFocusX,StartFocusY,StartZoom,EndFocusX,EndFocusY,EndZoom; public CameraEasing Easing; }
 public class SceneModel { public List<GraphicModelBase> Graphics=new(); public List<CameraEffectModel> CameraEffects=new(); }
}
namespace OpenBoardAnim.Utils {
 public static class SceneRenderHelpers {
  public static TextBlock BuildTextBlock(OpenBoardAnim.Models.TextModel text) => throw new NotSupportedException("This scene corpus uses SVG; text has a separate exact-font capture.");
 }
 public static class GeometryHelper {
  // Exact algorithm copied from original GeometryHelper; models are data-only
  // adapters so the unmodified SceneTimelineEngine can run without editor/DB.
  public static Geometry ConvertToGeometry(DrawingGroup drawingGroup) {
   var geometryGroup=new GeometryGroup();
   foreach(var drawing in drawingGroup.Children) {
    if(drawing is GeometryDrawing gd && gd.Geometry!=null) geometryGroup.Children.Add(gd.Geometry);
    else if(drawing is DrawingGroup inner) geometryGroup.Children.Add(ConvertToGeometry(inner));
   }
   geometryGroup.Transform=drawingGroup.Transform; return geometryGroup;
  }
  public static List<PathGeometry> GenerateMultiplePaths(PathGeometry pathGeometry,bool isGraphic) {
   var paths=new List<PathGeometry>();
   foreach(var figure in pathGeometry.Figures) {
    var geometry=new PathGeometry(new[]{figure.Clone()});
    if(isGraphic) geometry.Transform=new TranslateTransform(-pathGeometry.Bounds.Left,-pathGeometry.Bounds.Top);
    paths.Add(geometry);
   }
   return paths;
  }
 }
}
