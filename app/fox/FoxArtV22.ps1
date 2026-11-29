# Recolor the canonical Silver pixels once. Never quantize a colored coat back
# against a second palette: that substitutes cream patches for coat highlights.
$script:foxV22Base=${function:Get-FoxFramesArtV21}
$script:foxV22Frames=@{}
$script:foxV23Idle=$null
Add-Type @'
using System;
using System.Collections.Generic;
public static class FoxCoatV22 {
 public static byte[] Map(byte[] source,string color){
  byte[] q=(byte[])source.Clone();
  if(color=="Silver")return q;
  for(int k=0;k<q.Length;k+=4){
   int b=source[k],g=source[k+1],r=source[k+2];
   // Keep the ink outline and warm detail colors. Recolor every neutral/slate
   // coat shade, including the slightly red-grey ramp used on the back and tail.
   int high=Math.Max(r,Math.Max(g,b)),low=Math.Min(r,Math.Min(g,b));
   bool warmDetail=(r>=g&&g>=b&&(r-b)>=20);
   if(source[k+3]==0||high<=35||warmDetail)continue;
   double v=(r+g+b)/3.0,rr=r,gg=g,bb=b;
   if(color=="Ivory"){rr=v*1.32+22;gg=v*1.21+18;bb=v*1.02+12;}
   if(color=="Orange"){rr=v*1.65;gg=v*.83;bb=v*.37;}
   if(color=="Crimson"){rr=v*1.42;gg=v*.31;bb=v*.48;}
   if(color=="Teal"){rr=v*.25;gg=v*1.1;bb=v*1.25;}
   q[k]=(byte)Math.Min(255,bb);q[k+1]=(byte)Math.Min(255,gg);q[k+2]=(byte)Math.Min(255,rr);
  }return q;
  }
 public static bool Paper(byte[] p,int k){return Math.Abs(p[k]-p[k+1])<=3&&Math.Abs(p[k+1]-p[k+2])<=3;}
 public static byte[] ClearPaper(byte[] source,int width,int height){
  byte[] q=(byte[])source.Clone();bool[] seen=new bool[width*height];var queue=new Queue<int>();
  for(int y=0;y<height;y++)for(int x=0;x<width;x++)if(x==0||y==0||x==width-1||y==height-1){int i=y*width+x,k=i*4;if(!seen[i]&&Paper(source,k)){seen[i]=true;queue.Enqueue(i);}}
  while(queue.Count>0){int i=queue.Dequeue(),x=i%width,y=i/width,k=i*4;q[k+3]=0;int[] next={i-1,i+1,i-width,i+width};foreach(int n in next){if(n<0||n>=width*height)continue;int nx=n%width,ny=n/width;if(Math.Abs(nx-x)+Math.Abs(ny-y)!=1||seen[n]||!Paper(source,n*4))continue;seen[n]=true;queue.Enqueue(n);}}
  return q;
 }
}
'@
function Get-FoxReferenceIdle {
 # The only stopped/menu fox is built from the user-approved red fox reference.
 # It is independent of the moving atlas, which uses a different silhouette.
 if($script:foxV23Idle){return $script:foxV23Idle}
 $path=Join-Path $script:root 'assets\fox-idle-reference-v23.png'
 if(-not (Test-Path -LiteralPath $path)){throw 'Missing fox idle reference asset.'}
 $image=[Windows.Media.Imaging.BitmapImage]::new();$image.BeginInit();$image.UriSource=[Uri]$path;$image.CacheOption='OnLoad';$image.EndInit();$image.Freeze()
 $crop=[Windows.Media.Imaging.CroppedBitmap]::new($image,[Windows.Int32Rect]::new(0,0,$image.PixelWidth,$image.PixelHeight-3));$crop.Freeze()
 $source=[Windows.Media.Imaging.FormatConvertedBitmap]::new($crop,[Windows.Media.PixelFormats]::Bgra32,$null,0)
 $pixels=New-Object byte[] ($source.PixelWidth*$source.PixelHeight*4);$source.CopyPixels($pixels,$source.PixelWidth*4,0)
 # Flood-clear only paper connected to the screenshot edges. Cream fur and the
 # eye highlight stay opaque even when they are nearly white.
 $pixels=[FoxCoatV22]::ClearPaper($pixels,$source.PixelWidth,$source.PixelHeight)
 $cutout=[Windows.Media.Imaging.BitmapSource]::Create($source.PixelWidth,$source.PixelHeight,96,96,[Windows.Media.PixelFormats]::Bgra32,$null,$pixels,$source.PixelWidth*4);$cutout.Freeze()
 $visual=[Windows.Media.DrawingVisual]::new();[Windows.Media.RenderOptions]::SetBitmapScalingMode($visual,'NearestNeighbor');$drawing=$visual.RenderOpen();$drawing.DrawImage($cutout,[Windows.Rect]::new(13,56,230,108));$drawing.Close()
 $render=[Windows.Media.Imaging.RenderTargetBitmap]::new(256,180,96,96,[Windows.Media.PixelFormats]::Pbgra32);$render.Render($visual)
 $converted=[Windows.Media.Imaging.FormatConvertedBitmap]::new($render,[Windows.Media.PixelFormats]::Bgra32,$null,0);$bytes=New-Object byte[] (256*180*4);$converted.CopyPixels($bytes,1024,0)
 # Hard two-pixel clusters, limited warm ramp, and no grey coat.
 $bytes=[FoxPaletteV15]::Grid($bytes,256,180,2,'Orange')
 $script:foxV23Idle=[Windows.Media.Imaging.BitmapSource]::Create(256,180,96,96,[Windows.Media.PixelFormats]::Bgra32,$null,$bytes,1024);$script:foxV23Idle.Freeze();return $script:foxV23Idle
}
function Get-FoxFramesArtV22([string]$color){
 if(-not $script:foxV22Frames.ContainsKey($color)){
  $silver=& $script:foxV22Base 'Silver';$result=@{};$mapped=@{}
  foreach($key in $silver.Keys){$result[$key]=@(foreach($frame in $silver[$key]){
   $id=$frame.GetHashCode()
   if(-not $mapped.ContainsKey($id)){
    if($color -eq 'Silver'){$mapped[$id]=$frame}else{
     $bytes=[FoxCoatV22]::Map((Get-FoxCycleBytes $frame),$color)
     $bitmap=[Windows.Media.Imaging.BitmapSource]::Create(256,180,96,96,[Windows.Media.PixelFormats]::Bgra32,$null,$bytes,1024);$bitmap.Freeze();$mapped[$id]=$bitmap
    }
    $script:foxFrameColors[$mapped[$id].GetHashCode()]=$color
   };$mapped[$id]
  })}
  # Use the first walking frame as the only idle/menu sprite. It is the
  # animation's standing entry pose, so the fox does not change body shape
  # when it starts to move. It also keeps every coat choice on one palette path.
  $neutral=$result.walk[0];$result.idle=@($neutral);$result.sit=@($neutral,$neutral,$neutral,$neutral,$neutral)
  $result.sleep[0]=$neutral;$result.wake[-1]=$neutral;$result.jump[0]=$neutral;$result.jump[-1]=$neutral
  $script:foxV22Frames[$color]=$result
 };return $script:foxV22Frames[$color]
}
function Get-FoxStyleFrameArtV22($frame,[string]$style){
 if($style -ne 'Retro Pixel'){return $frame}
 $key=$frame.GetHashCode();if(-not $script:foxStyled.ContainsKey($key)){
  $small=[Windows.Media.Imaging.TransformedBitmap]::new($frame,[Windows.Media.ScaleTransform]::new(.25,.25))
  $bitmap=[Windows.Media.Imaging.FormatConvertedBitmap]::new($small,[Windows.Media.PixelFormats]::Bgra32,$null,0);$bitmap.Freeze();$script:foxStyled[$key]=$bitmap
 };return $script:foxStyled[$key]
}
