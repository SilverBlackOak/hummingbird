# Reference-matched chunky fox: whole-character poses, one tail, hard pixel clusters.
Add-Type @'
using System;
public static class FoxPaletteV15 {
 public static bool IsCrisp(byte[] pixels,int width,int height){
  for(int y=0;y<height;y+=2)for(int x=0;x<width;x+=2){int k=(y*width+x)*4;
   if(pixels[k+3]!=0&&pixels[k+3]!=255)return false;
   foreach(int offset in new int[]{4,width*4,width*4+4})for(int c=0;c<4;c++)if(pixels[k+c]!=pixels[k+offset+c])return false;
  }return true;
 }
 public static byte[] Grid(byte[] source,int width,int height,int step,string color){
  // Runtime rasterization only: one nearest sample per logical pixel, never blur.
  byte[] result=new byte[source.Length];
  for(int y=0;y<height;y+=step)for(int x=0;x<width;x+=step){
   int sample=(Math.Min(height-1,y+step/2)*width+Math.Min(width-1,x+step/2))*4;
   for(int yy=y;yy<Math.Min(height,y+step);yy++)for(int xx=x;xx<Math.Min(width,x+step);xx++)Array.Copy(source,sample,result,(yy*width+xx)*4,4);
  }return Snap(result,color);
 }
 static string[] ramp={"171422","211d2c","2d2938","292638","393447","4c485b","605d73","68637a","76788c","8d91a4","a9adbe","b4b7c6","c4c6d2","70616b","9f8d89","c1aca0","dfc9b0","f2debf","fff0d4","fff4e3","744455","a96370","d39196","efb4af","663524","995129","c77b2c","edac3d","ffce68","89757b","cdb7a8","ead2b7"};
 public static byte[] Snap(byte[] p){return Snap(p,"Silver");}
 public static byte[] Snap(byte[] p,string color){
  int[] colors=new int[ramp.Length];for(int c=0;c<colors.Length;c++)colors[c]=Convert.ToInt32(ramp[c],16);
  for(int c=0;c<colors.Length;c++){int rgb=colors[c];double r=rgb>>16,g=(rgb>>8)&255,b=rgb&255,v=(r+g+b)/3;
   if(b>=r&&b>=g&&Math.Max(b,Math.Max(g,r))>35){
    if(color=="Ivory"){r=v*1.32+22;g=v*1.21+18;b=v*1.02+12;}
    if(color=="Orange"){r=v*1.65;g=v*.83;b=v*.37;}
    if(color=="Crimson"){r=v*1.42;g=v*.31;b=v*.48;}
    if(color=="Teal"){r=v*.25;g=v*1.1;b=v*1.25;}
   }colors[c]=((int)Math.Min(255,r)<<16)|((int)Math.Min(255,g)<<8)|(int)Math.Min(255,b);
  }
  byte[] q=new byte[p.Length];for(int k=0;k<p.Length;k+=4){if(p[k+3]<100)continue;int best=0,dist=int.MaxValue;
   for(int c=0;c<colors.Length;c++){int rgb=colors[c],r=p[k+2]-(rgb>>16),g=p[k+1]-((rgb>>8)&255),b=p[k]-(rgb&255),d=r*r+g*g+b*b;if(d<dist){dist=d;best=rgb;}}
   q[k]=(byte)(best&255);q[k+1]=(byte)((best>>8)&255);q[k+2]=(byte)(best>>16);q[k+3]=255;
  }return q;
 }
 public static double EyeX(byte[] p,int w,int[] b){
  double sum=0,n=0;for(int y=b[1];y<b[1]+(b[3]-b[1])*.65;y++)for(int x=b[0]+(int)((b[2]-b[0])*.55);x<=b[2];x++){
   int k=(y*w+x)*4;if(p[k+3]>200&&p[k+2]>155&&p[k+1]>80&&p[k+1]<195&&p[k]<95&&p[k+2]>p[k+1]*1.15){sum+=x;n++;}
  }return n>2?sum/n:b[0]+(b[2]-b[0])*.80;
 }
}
'@
$script:foxFrames=@{};$script:foxStyled=@{};$script:foxRaw=@{};$script:foxFrameColors=@{}
function Initialize-FoxArt {
 if($script:foxRaw.ContainsKey('unified')){return}
 $a=Read-FoxAtlas 'DesktopCompanions_v15-fox-atlas.png' @(0,200,380,550,740,925,1086)
 $a.Pixels=[FoxPaletteV15]::Snap($a.Pixels);$script:foxRaw.unified=$a
}
function Convert-FoxUnified($a,$bounds,[string]$color,[int]$row){
 $w=$bounds[2]-$bounds[0]+1;$h=$bounds[3]-$bounds[1]+1;$pixels=[FoxPixels]::Crop($a.Pixels,$a.Width,$bounds,$color);[PetPixels]::KeepSpriteComponent($pixels,$w,$h)
 $source=[Windows.Media.Imaging.BitmapSource]::Create($w,$h,96,96,[Windows.Media.PixelFormats]::Bgra32,$null,$pixels,$w*4)
 # Locomotion shares an eye/shoulder anchor and row-wide floor; never fit each pose.
 $scale=$a.Scale;$x=128-$w*$scale/2;$baseline=$bounds[3]+1
 if($row -in @(0,1,5)){$eye=[FoxPaletteV15]::EyeX($a.Pixels,$a.Width,$bounds);$x=192-($eye-$bounds[0])*$scale;$baseline=($a.Rows[$row] | ForEach-Object{$_[3]+1} | Measure-Object -Maximum).Maximum}
 $y=164-($baseline-$bounds[1])*$scale
 if($x -lt 1 -or $x+$w*$scale -gt 255 -or $y -lt 1){throw 'Unified fox pose exceeds its fixed canvas.'}
 $v=[Windows.Media.DrawingVisual]::new();$dc=$v.RenderOpen();$dc.DrawImage($source,[Windows.Rect]::new($x,$y,$w*$scale,$h*$scale));$dc.Close()
 $f=[Windows.Media.Imaging.RenderTargetBitmap]::new(256,180,96,96,[Windows.Media.PixelFormats]::Pbgra32);$f.Render($v)
 $bitmap=[Windows.Media.Imaging.FormatConvertedBitmap]::new($f,[Windows.Media.PixelFormats]::Bgra32,$null,0);$bytes=New-Object byte[] (256*180*4);$bitmap.CopyPixels($bytes,1024,0)
 $bytes=[FoxPaletteV15]::Grid($bytes,256,180,2,$color)
 $pixel=[Windows.Media.Imaging.BitmapSource]::Create(256,180,96,96,[Windows.Media.PixelFormats]::Bgra32,$null,$bytes,1024);$pixel.Freeze();return $pixel
}
function Get-FoxFramesArtV15([string]$color){
 Initialize-FoxArt
 if(-not $script:foxFrames.ContainsKey($color)){
  $a=$script:foxRaw.unified;$rows=@(foreach($r in 0..5){,@(foreach($cell in $a.Rows[$r]){Convert-FoxUnified $a $cell $color $r})})
  $neutral=$rows[0][0];$sleep=@($neutral,$rows[2][1],$rows[2][2],$rows[2][3],$rows[2][5],$rows[2][4],$rows[2][6],$rows[2][7])
  # Exclude the generated wake cell 4: its folded silhouette has an extra tail.
  # Use complete, reviewed poses only; no composited tail overlay can enter playback.
  $wake=@($sleep[-1],$sleep[-2],$rows[3][1],$rows[3][3],$rows[3][2],$rows[3][6],$rows[3][7],$neutral)
  $tail=@(foreach($cell in @(7,0,1,6,5,4,3,2)){$rows[4][$cell]})
  $jump=$rows[5];$jump[0]=$neutral;$jump[-1]=$neutral
  $script:foxFrames[$color]=@{idle=@($neutral);walk=$rows[0];run=$rows[1];chase=$rows[1];sleep=$sleep;wake=$wake;tail=$tail;jump=$jump;sit=@($neutral,$neutral,$neutral,$neutral,$neutral)}
  foreach($frames in $script:foxFrames[$color].Values){foreach($frame in $frames){$script:foxFrameColors[$frame.GetHashCode()]=$color}}
 };return $script:foxFrames[$color]
}

