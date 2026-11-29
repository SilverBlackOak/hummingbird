# Drag-only visual. The collision image and P0 root/foot dimensions stay unchanged.
Add-Type @'
using System;
using System.Collections.Generic;
public static class FoxCarryPixelsV46 {
 public static byte[] Clear(byte[] source,int w,int h){
  byte[] p=(byte[])source.Clone();bool[] seen=new bool[w*h];var queue=new Queue<int>();
  for(int y=0;y<h;y++)for(int x=0;x<w;x++)if(x==0||y==0||x==w-1||y==h-1){int i=y*w+x;if(Background(p,i*4)){seen[i]=true;queue.Enqueue(i);}}
  while(queue.Count>0){int i=queue.Dequeue(),x=i%w,y=i/w;Array.Clear(p,i*4,4);
   foreach(int n in new int[]{i-1,i+1,i-w,i+w})if(n>=0&&n<w*h&&!seen[n]&&Math.Abs(n%w-x)+Math.Abs(n/w-y)==1&&Background(p,n*4)){seen[n]=true;queue.Enqueue(n);}
  }
  for(int k=0;k<p.Length;k+=4){if(p[k+3]<100)Array.Clear(p,k,4);else p[k+3]=255;}return p;
 }
 static bool Background(byte[] p,int k){return p[k+3]<100||Math.Max(p[k],Math.Max(p[k+1],p[k+2]))<8;}
 public static byte[] Lock(byte[] source,byte[] master){
  var palette=new HashSet<int>();for(int k=0;k<master.Length;k+=4)if(master[k+3]==255)palette.Add((master[k+2]<<16)|(master[k+1]<<8)|master[k]);
  byte[] p=new byte[source.Length];
  for(int y=0;y<256;y+=2)for(int x=0;x<256;x+=2){int k=((y+1)*256+x+1)*4;if(source[k+3]<100)continue;
   int best=0,distance=int.MaxValue;foreach(int rgb in palette){int r=source[k+2]-(rgb>>16),g=source[k+1]-((rgb>>8)&255),b=source[k]-(rgb&255),d=r*r+g*g+b*b;if(d<distance){distance=d;best=rgb;}}
   for(int dy=0;dy<2;dy++)for(int dx=0;dx<2;dx++){int n=((y+dy)*256+x+dx)*4;p[n]=(byte)best;p[n+1]=(byte)(best>>8);p[n+2]=(byte)(best>>16);p[n+3]=255;}
  }return p;
 }
 public static byte[] Retro(byte[] p){byte[] q=new byte[64*64*4];for(int y=0;y<64;y++)for(int x=0;x<64;x++)Array.Copy(p,((y*4+2)*256+x*4+2)*4,q,(y*64+x)*4,4);return q;}
 public static int Components(byte[] p,int w,int h){
  bool[] seen=new bool[w*h];int count=0;var queue=new Queue<int>();
  for(int i=0;i<seen.Length;i++)if(!seen[i]&&p[i*4+3]==255){count++;queue.Enqueue(i);seen[i]=true;
   while(queue.Count>0){int n=queue.Dequeue(),x=n%w,y=n/w;for(int dy=-1;dy<=1;dy++)for(int dx=-1;dx<=1;dx++){int xx=x+dx,yy=y+dy;if(xx<0||yy<0||xx>=w||yy>=h)continue;int j=yy*w+xx;if(!seen[j]&&p[j*4+3]==255){seen[j]=true;queue.Enqueue(j);}}}
  }return count;
 }
}
'@
$script:foxCarryRuntime=[pscustomobject]@{Frames=@{};Retro=@{};Image=$null;Born=$null}
function Get-FoxCarryBytes($frame){
 $b=[Windows.Media.Imaging.FormatConvertedBitmap]::new($frame,[Windows.Media.PixelFormats]::Bgra32,$null,0);$p=New-Object byte[] ($b.PixelWidth*$b.PixelHeight*4);$b.CopyPixels($p,$b.PixelWidth*4,0);return ,$p
}
function Get-FoxCarryFrames([string]$color){
 if(-not $script:foxCarryRuntime.Frames.ContainsKey('Silver')){
  $image=[Windows.Media.Imaging.BitmapImage]::new([Uri](Join-Path $script:root 'assets/fox-scruff-reference-v46.png'))
  $b=[Windows.Media.Imaging.FormatConvertedBitmap]::new($image,[Windows.Media.PixelFormats]::Bgra32,$null,0);$p=New-Object byte[] ($b.PixelWidth*$b.PixelHeight*4);$b.CopyPixels($p,$b.PixelWidth*4,0)
  $p=[FoxCarryPixelsV46]::Clear($p,$b.PixelWidth,$b.PixelHeight)
  $cells=@([FoxPixels]::Components($p,$b.PixelWidth,$b.PixelHeight)|Sort-Object {$_[0]})
  if($cells.Count -ne 8){throw ('The scruff reference needs eight intact frames. Found '+$cells.Count)}
  $master=Get-FoxCycleBytes (Get-FoxFrames 'Silver').idle[0];$bounds=([FoxPixels]::Components($master,256,180))[0]
  $masterEye=[FoxCycleV16]::Eyes($master,256,$bounds);$eye=[FoxCycleV16]::Eyes($p,$b.PixelWidth,$cells[0])
  # One scale calibrated to the approved head. Do not resize each pose independently.
  $scale=($masterEye[1]-$bounds[1])/($eye[1]-$cells[0][1])
  $script:foxCarryRuntime.Frames.Silver=@(foreach($cell in $cells){
   $w=$cell[2]-$cell[0]+1;$h=$cell[3]-$cell[1]+1;$pixels=[FoxPixels]::Crop($p,$b.PixelWidth,$cell,'Silver');[PetPixels]::KeepSpriteComponent($pixels,$w,$h)
   $source=[Windows.Media.Imaging.BitmapSource]::Create($w,$h,96,96,[Windows.Media.PixelFormats]::Bgra32,$null,$pixels,$w*4)
   $e=[FoxCycleV16]::Eyes($p,$b.PixelWidth,$cell);$x=$masterEye[0]-($e[0]-$cell[0])*$scale;$y=$masterEye[1]-($e[1]-$cell[1])*$scale
   if($x -lt 2 -or $y -lt 2 -or $x+$w*$scale -gt 254 -or $y+$h*$scale -gt 254){throw 'Held fox clips its fixed canvas.'}
   $v=[Windows.Media.DrawingVisual]::new();[Windows.Media.RenderOptions]::SetBitmapScalingMode($v,'NearestNeighbor');$dc=$v.RenderOpen();$dc.DrawImage($source,[Windows.Rect]::new($x,$y,$w*$scale,$h*$scale));$dc.Close()
   $render=[Windows.Media.Imaging.RenderTargetBitmap]::new(256,256,96,96,[Windows.Media.PixelFormats]::Pbgra32);$render.Render($v)
   $q=[FoxCarryPixelsV46]::Lock((Get-FoxCarryBytes $render),$master)
   $frame=[Windows.Media.Imaging.BitmapSource]::Create(256,256,96,96,[Windows.Media.PixelFormats]::Bgra32,$null,$q,1024);$frame.Freeze();$frame
  })
 }
 if(-not $script:foxCarryRuntime.Frames.ContainsKey($color)){
  $script:foxCarryRuntime.Frames[$color]=@(foreach($frame in $script:foxCarryRuntime.Frames.Silver){
   $q=[FoxCoatV22]::Map((Get-FoxCarryBytes $frame),$color);$f=[Windows.Media.Imaging.BitmapSource]::Create(256,256,96,96,[Windows.Media.PixelFormats]::Bgra32,$null,$q,1024);$f.Freeze();$f
  })
 };return $script:foxCarryRuntime.Frames[$color]
}
function Hide-FoxCarry {
 if($script:foxCarryRuntime.Image){$script:foxCarryRuntime.Image.Visibility='Collapsed'}
 if($script:foxImage){$script:foxImage.Opacity=1}
 $script:foxCarryRuntime.Born=$null
}
$script:foxV46Pose=${function:Update-FoxPosePhysics}
function Update-FoxPoseCarry([double]$now){
 & $script:foxV46Pose $now
 if(-not $script:fox.Dragging -or -not $script:foxImage.IsMouseCaptured){Hide-FoxCarry;return}
 if(-not $script:foxCarryRuntime.Image){
  $script:foxCarryRuntime.Image=[Windows.Controls.Image]::new();$script:foxCarryRuntime.Image.IsHitTestVisible=$false;$script:foxCarryRuntime.Image.Stretch='Uniform'
  [Windows.Media.RenderOptions]::SetBitmapScalingMode($script:foxCarryRuntime.Image,'NearestNeighbor');$script:foxCanvas.Children.Add($script:foxCarryRuntime.Image)|Out-Null
 }
 if($null -eq $script:foxCarryRuntime.Born){$script:foxCarryRuntime.Born=$now}
 $frames=Get-FoxCarryFrames $script:companionSettings.Palette;$i=[int][Math]::Floor(($now-$script:foxCarryRuntime.Born)/110)%$frames.Count;$frame=$frames[$i]
 if($script:companionSettings.BirdStyle -eq 'Retro Pixel'){
  $key=$script:companionSettings.Palette+'-'+$i
  if(-not $script:foxCarryRuntime.Retro.ContainsKey($key)){$q=[FoxCarryPixelsV46]::Retro((Get-FoxCarryBytes $frame));$r=[Windows.Media.Imaging.BitmapSource]::Create(64,64,96,96,[Windows.Media.PixelFormats]::Bgra32,$null,$q,256);$r.Freeze();$script:foxCarryRuntime.Retro[$key]=$r}
  $frame=$script:foxCarryRuntime.Retro[$key]
 }
 $script:foxCarryRuntime.Image.Source=$frame;$script:foxCarryRuntime.Image.Width=$script:foxImage.Width;$script:foxCarryRuntime.Image.Height=$script:foxImage.Width
 $script:foxCarryRuntime.Image.RenderTransformOrigin=[Windows.Point]::new(.5,.5);$script:foxCarryRuntime.Image.RenderTransform=[Windows.Media.ScaleTransform]::new($script:fox.Facing,1)
 [Windows.Controls.Canvas]::SetLeft($script:foxCarryRuntime.Image,$script:fox.X);[Windows.Controls.Canvas]::SetTop($script:foxCarryRuntime.Image,$script:fox.Y)
 $script:foxCarryRuntime.Image.Visibility='Visible';$script:foxImage.Opacity=0;$script:foxZzz.Visibility='Collapsed'
}
$script:foxV46Move=${function:Move-FoxDragPhysics}
function Move-FoxDrag($point){& $script:foxV46Move $point;if($script:fox.Dragging){Update-FoxPose $script:desktopContext.Clock.Elapsed.TotalMilliseconds}}
$script:foxV46End=${function:End-FoxDragPhysics}
function End-FoxDrag {$was=& $script:foxV46End;Hide-FoxCarry;return $was}
