# Retain the pixel model/style helpers and reviewed sleep/wake from v15.
$script:foxPreviousFrames=${function:Get-FoxFramesArtV15}
$script:foxCycles=@{};$script:foxCycleFrames=@{};$script:foxEntryCache=@{}
Add-Type @'
using System;
public static class FoxCycleV16 {
 public static double[] Eyes(byte[] p,int width,int[] bounds){
  double xsum=0,ysum=0,n=0;
  for(int y=bounds[1];y<bounds[1]+(bounds[3]-bounds[1])*.70;y++)for(int x=bounds[0];x<=bounds[2];x++){
   int k=(y*width+x)*4;if(p[k+3]>200&&p[k+2]>150&&p[k+1]>70&&p[k+1]<195&&p[k]<100&&p[k+2]>p[k+1]*1.15){xsum+=x;ysum+=y;n++;}
  }return n>2?new double[]{xsum/n,ysum/n}:new double[]{bounds[0]+(bounds[2]-bounds[0])*.8,bounds[1]+(bounds[3]-bounds[1])*.4};
 }
 public static byte[] Mirror(byte[] p,int w,int h){byte[] q=new byte[p.Length];for(int y=0;y<h;y++)for(int x=0;x<w;x++)Array.Copy(p,(y*w+x)*4,q,(y*w+w-1-x)*4,4);return q;}
 public static double Difference(byte[] a,byte[] b){
  double score=0;for(int k=0;k<a.Length;k+=4){bool aa=a[k+3]>0,bb=b[k+3]>0;if(aa!=bb){score+=4;continue;}if(aa)score+=(Math.Abs(a[k]-b[k])+Math.Abs(a[k+1]-b[k+1])+Math.Abs(a[k+2]-b[k+2]))/255.0;}
  return score;
 }
 public static double Overlap(byte[] a,byte[] b){double union=0,intersection=0;for(int k=3;k<a.Length;k+=4){bool aa=a[k]>0,bb=b[k]>0;if(aa||bb)union++;if(aa&&bb)intersection++;}return union>0?intersection/union:0;}
}
'@
function Get-FoxCycleBytes($frame){
 $b=[Windows.Media.Imaging.FormatConvertedBitmap]::new($frame,[Windows.Media.PixelFormats]::Bgra32,$null,0);$pixels=New-Object byte[] (256*180*4);$b.CopyPixels($pixels,1024,0);return ,$pixels
}
function Initialize-FoxCycles {
 if($script:foxCycles.Count){return};Initialize-FoxArt
 $old=$script:foxRaw.unified;$first=$old.Rows[0][0];$eye=[FoxCycleV16]::Eyes($old.Pixels,$old.Width,$first);$headHeight=($eye[1]-$first[1])*$old.Scale
 foreach($spec in @(@('motion','DesktopCompanions_v16-cycles.png',@(0,250,430,605,809)),@('tail','DesktopCompanions_v16-tail.png',@(0,310,565,810,1086)))){
  $atlas=Read-FoxAtlas $spec[1] $spec[2];$first=$atlas.Rows[0][0];$eye=[FoxCycleV16]::Eyes($atlas.Pixels,$atlas.Width,$first)
  # One scale per atlas, calibrated to the existing head; never resize individual poses.
  $atlas.Scale=$headHeight/($eye[1]-$first[1]);$atlas.Pixels=[FoxPaletteV15]::Snap($atlas.Pixels);$script:foxCycles[$spec[0]]=$atlas
 }
}
function Convert-FoxCycle($atlas,$bounds,[string]$color,[double]$floor,[bool]$turn=$false,[bool]$mirror=$true){
 $w=$bounds[2]-$bounds[0]+1;$h=$bounds[3]-$bounds[1]+1;$bytes=[FoxPixels]::Crop($atlas.Pixels,$atlas.Width,$bounds,$color);[PetPixels]::KeepSpriteComponent($bytes,$w,$h)
 if($turn -and $mirror){$bytes=[FoxCycleV16]::Mirror($bytes,$w,$h)}
 $source=[Windows.Media.Imaging.BitmapSource]::Create($w,$h,96,96,[Windows.Media.PixelFormats]::Bgra32,$null,$bytes,$w*4);$scale=$atlas.Scale
 if($turn){$x=128-$w*$scale/2;$y=164-$h*$scale}else{
  $eye=[FoxCycleV16]::Eyes($atlas.Pixels,$atlas.Width,$bounds);$x=192-($eye[0]-$bounds[0])*$scale;$y=164-($floor-$bounds[1])*$scale
 }
 if($x -lt 0 -or $x+$w*$scale -gt 256 -or $y -lt 0 -or $y+$h*$scale -gt 180){throw ('Fox cycle clips its fixed canvas: '+$atlas.File+' bounds='+($bounds -join ',')+' scale='+$scale+' x='+$x+' y='+$y+' w='+$w+' h='+$h)}
 $v=[Windows.Media.DrawingVisual]::new();$dc=$v.RenderOpen();$dc.DrawImage($source,[Windows.Rect]::new($x,$y,$w*$scale,$h*$scale));$dc.Close()
 $frame=[Windows.Media.Imaging.RenderTargetBitmap]::new(256,180,96,96,[Windows.Media.PixelFormats]::Pbgra32);$frame.Render($v)
 $bytes=[FoxPaletteV15]::Grid((Get-FoxCycleBytes $frame),256,180,2,$color)
 $pixel=[Windows.Media.Imaging.BitmapSource]::Create(256,180,96,96,[Windows.Media.PixelFormats]::Bgra32,$null,$bytes,1024);$pixel.Freeze();return $pixel
}

function Find-FoxEntryPhase($previous,$frames){
 if(-not $previous -or -not $frames.Count){return 0}
 $key=$previous.GetHashCode().ToString()+'-'+$frames[0].GetHashCode();if($script:foxEntryCache.ContainsKey($key)){return $script:foxEntryCache[$key]}
 $bytes=Get-FoxCycleBytes $previous;$best=0;$score=[double]::PositiveInfinity
 for($i=0;$i -lt $frames.Count;$i++){$difference=[FoxCycleV16]::Difference($bytes,(Get-FoxCycleBytes $frames[$i]));if($difference -lt $score){$score=$difference;$best=$i}}
 $script:foxEntryCache[$key]=$best;return $best
}
