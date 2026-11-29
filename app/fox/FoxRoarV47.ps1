# Reference-derived grounded roar and independent mouth-origin note particles.
Add-Type @'
using System;
using System.Collections.Generic;
public static class FoxRoarPixelsV47 {
 public static byte[] Notes(byte[] p){p=(byte[])p.Clone();for(int k=0;k<p.Length;k+=4){if(p[k+3]<100||Math.Min(p[k],Math.Min(p[k+1],p[k+2]))>235)Array.Clear(p,k,4);else{p[k]=34;p[k+1]=20;p[k+2]=23;p[k+3]=255;}}return p;}
 public static double Foot(byte[] p,int w,int[] b){int right=b[0];for(int y=b[3]-7;y<=b[3];y++)for(int x=b[0];x<=b[2];x++){int k=(y*w+x)*4;if(p[k+3]>200&&Math.Max(p[k],Math.Max(p[k+1],p[k+2]))<100)right=Math.Max(right,x);}return right;}
 public static double[] Mouth(byte[] p,int w,int[] b){double sx=0,sy=0,n=0;for(int y=b[1];y<b[1]+(b[3]-b[1])*.65;y++)for(int x=b[0]+(int)((b[2]-b[0])*.82);x<=b[2];x++){int k=(y*w+x)*4;int r=p[k+2],g=p[k+1],blue=p[k];if(p[k+3]>200&&r>g*1.45&&blue>r*.3&&blue>g*.8){sx+=x;sy+=y;n++;}}return n>0?new double[]{sx/n,sy/n}:new double[]{b[2]-4,b[1]+(b[3]-b[1])*.4};}
 public static byte[] Lock(byte[] src,byte[] master){var colors=new HashSet<int>();for(int k=0;k<master.Length;k+=4)if(master[k+3]==255)colors.Add((master[k+2]<<16)|(master[k+1]<<8)|master[k]);byte[] p=new byte[src.Length];
  for(int y=0;y<180;y+=2)for(int x=0;x<256;x+=2){int k=((y+1)*256+x+1)*4;if(src[k+3]<100)continue;int best=0,distance=int.MaxValue;foreach(int rgb in colors){int r=src[k+2]-(rgb>>16),g=src[k+1]-((rgb>>8)&255),b=src[k]-(rgb&255),d=r*r+g*g+b*b;if(d<distance){best=rgb;distance=d;}}for(int dy=0;dy<2;dy++)for(int dx=0;dx<2;dx++){int n=((y+dy)*256+x+dx)*4;p[n]=(byte)best;p[n+1]=(byte)(best>>8);p[n+2]=(byte)(best>>16);p[n+3]=255;}}
  return p;
 }
}
'@
$script:foxRoarFrames=@{};$script:foxRoarMouth=@();$script:foxNoteSprites=$null;$script:foxRoarNotes=[Collections.Generic.List[object]]::new()
function Get-FoxRoarFrames([string]$color){
 if(-not $script:foxRoarFrames.ContainsKey('Silver')){
  $a=Read-FoxAtlas 'fox-roar-reference-v47.png' @(0,10000);$cells=$a.Rows[0]
  if($cells.Count -ne 14){throw 'The roar strip must contain fourteen complete fox frames.'}
  $master=Get-FoxCycleBytes (Get-FoxFrames 'Silver').idle[0];$mb=([FoxPixels]::Components($master,256,180))[0]
  $me=[FoxCycleV16]::Eyes($master,256,$mb);$eye=[FoxCycleV16]::Eyes($a.Pixels,$a.Width,$cells[0]);$scale=($me[1]-$mb[1])/($eye[1]-$cells[0][1])
  $foot=[FoxRoarPixelsV47]::Foot($master,256,$mb);$floor=($cells|ForEach-Object {$_[3]+1}|Measure-Object -Maximum).Maximum
  $script:foxRoarFrames.Silver=@(foreach($cell in $cells){
   $w=$cell[2]-$cell[0]+1;$h=$cell[3]-$cell[1]+1;$q=[FoxPixels]::Crop($a.Pixels,$a.Width,$cell,'Silver');[PetPixels]::KeepSpriteComponent($q,$w,$h)
   $source=[Windows.Media.Imaging.BitmapSource]::Create($w,$h,96,96,[Windows.Media.PixelFormats]::Bgra32,$null,$q,$w*4)
   $x=$foot-([FoxRoarPixelsV47]::Foot($a.Pixels,$a.Width,$cell)-$cell[0])*$scale;$y=164-($floor-$cell[1])*$scale
   if($x -lt 2 -or $y -lt 2 -or $x+$w*$scale -gt 254){throw 'Roar pose clips the approved canvas.'}
   $v=[Windows.Media.DrawingVisual]::new();[Windows.Media.RenderOptions]::SetBitmapScalingMode($v,'NearestNeighbor');$dc=$v.RenderOpen();$dc.DrawImage($source,[Windows.Rect]::new($x,$y,$w*$scale,$h*$scale));$dc.Close()
   $render=[Windows.Media.Imaging.RenderTargetBitmap]::new(256,180,96,96,[Windows.Media.PixelFormats]::Pbgra32);$render.Render($v);$bytes=[FoxRoarPixelsV47]::Lock((Get-FoxCycleBytes $render),$master)
   $m=[FoxRoarPixelsV47]::Mouth($a.Pixels,$a.Width,$cell);$script:foxRoarMouth+=,@(($x+($m[0]-$cell[0])*$scale),($y+($m[1]-$cell[1])*$scale))
   $frame=New-FoxV30Bitmap $bytes;$script:foxV30Corrected.Add($frame)|Out-Null;$frame
  })
  # Exact neutral endpoints avoid replacing the approved standing/menu character.
  $script:foxRoarFrames.Silver[0]=(Get-FoxFrames 'Silver').idle[0];$script:foxRoarFrames.Silver[-1]=(Get-FoxFrames 'Silver').idle[0]
 }
 if(-not $script:foxRoarFrames.ContainsKey($color)){
  $script:foxRoarFrames[$color]=@(foreach($frame in $script:foxRoarFrames.Silver){$f=New-FoxV30Bitmap ([FoxCoatV22]::Map((Get-FoxCycleBytes $frame),$color));$script:foxV30Corrected.Add($f)|Out-Null;$f})
  $script:foxRoarFrames[$color][0]=(Get-FoxFrames $color).idle[0];$script:foxRoarFrames[$color][-1]=(Get-FoxFrames $color).idle[0]
 };return $script:foxRoarFrames[$color]
}
function Get-FoxNoteSprites {
 if($null -eq $script:foxNoteSprites){
  $b=[Windows.Media.Imaging.FormatConvertedBitmap]::new([Windows.Media.Imaging.BitmapImage]::new([Uri](Join-Path $script:root 'assets/fox-notes-reference-v47.png')),[Windows.Media.PixelFormats]::Bgra32,$null,0);$p=New-Object byte[] ($b.PixelWidth*$b.PixelHeight*4);$b.CopyPixels($p,$b.PixelWidth*4,0);$p=[FoxRoarPixelsV47]::Notes($p)
  $cells=@([FoxPixels]::Components($p,$b.PixelWidth,$b.PixelHeight)|Sort-Object {$_[1]},{$_[0]})
  if($cells.Count -ne 6){throw 'The note reference must contain six symbols.'}
  $script:foxNoteSprites=@(foreach($c in $cells){$w=$c[2]-$c[0]+1;$h=$c[3]-$c[1]+1;$q=[FoxPixels]::Crop($p,$b.PixelWidth,$c,'Silver');$f=[Windows.Media.Imaging.BitmapSource]::Create($w,$h,96,96,[Windows.Media.PixelFormats]::Bgra32,$null,$q,$w*4);$f.Freeze();$f})
 };return $script:foxNoteSprites
}
function Clear-FoxRoarNotes {foreach($n in $script:foxRoarNotes){$script:foxCanvas.Children.Remove($n.Image)|Out-Null};$script:foxRoarNotes.Clear()}
function Emit-FoxRoarNote([int]$frame,[double]$now){
 $f=$script:fox
 if($f.Action -ne 'roar' -or -not $f.Grounded -or $f.Jump -or $f.Dragging -or $frame -lt 5 -or $frame -gt 10){return}
 $sprites=Get-FoxNoteSprites;$i=$script:random.Next($sprites.Count);if($i -eq $f.RoarLastNote){$i=($i+1+$script:random.Next($sprites.Count-1))%$sprites.Count};$f.RoarLastNote=$i
 $image=[Windows.Controls.Image]::new();$image.Source=$sprites[$i];$image.IsHitTestVisible=$false;$image.Height=[Math]::Max(12,$script:foxImage.Width*.09);$image.Width=$image.Height*$image.Source.PixelWidth/$image.Source.PixelHeight
 [Windows.Media.RenderOptions]::SetBitmapScalingMode($image,'NearestNeighbor')
 $shadow=[Windows.Media.Effects.DropShadowEffect]::new();$shadow.Color=[Windows.Media.ColorConverter]::ConvertFromString('#FFF0D4');$shadow.BlurRadius=1;$shadow.ShadowDepth=1;$image.Effect=$shadow
 $scale=$script:foxImage.Width/256;$m=$script:foxRoarMouth[$frame];$x=$f.X+$(if($f.Facing -gt 0){$m[0]*$scale}else{$script:foxImage.Width-$m[0]*$scale});$y=$f.Y+$m[1]*$scale
 $noteLeft=$x+$(if($f.Facing -gt 0){0}else{-$image.Width});$noteTop=$y-$image.Height*.5
 $n=[pscustomobject]@{Image=$image;Born=$now;X=$noteLeft;Y=$noteTop;MouthX=$x;MouthY=$y;Facing=$f.Facing;Drift=(18+$script:random.Next(18));Rise=(26+$script:random.Next(18));Symbol=$i}
 $script:foxRoarNotes.Add($n);$script:foxCanvas.Children.Add($image)|Out-Null
 [Windows.Controls.Canvas]::SetLeft($image,$noteLeft);[Windows.Controls.Canvas]::SetTop($image,$noteTop)
}
function Update-FoxRoarNotes([double]$now){
 for($i=$script:foxRoarNotes.Count-1;$i -ge 0;$i--){$n=$script:foxRoarNotes[$i];$t=[Math]::Max(0.0,($now-$n.Born)/1400.0)
  if($t -ge 1){$script:foxCanvas.Children.Remove($n.Image)|Out-Null;$script:foxRoarNotes.RemoveAt($i);continue}
  [Windows.Controls.Canvas]::SetLeft($n.Image,$n.X+$n.Facing*$n.Drift*$t);[Windows.Controls.Canvas]::SetTop($n.Image,$n.Y-$n.Rise*$t);$n.Image.Opacity=[Math]::Pow(1-$t,1.3)
 }
}
$script:foxV47Initialize=${function:Initialize-FoxAutonomyPhysics}
function Initialize-FoxAutonomy {& $script:foxV47Initialize;foreach($p in @{NextRoar=0.0;RoarNextNote=0.0;RoarLastNote=-1;RoarFrame=0}.GetEnumerator()){$script:fox|Add-Member NoteProperty $p.Key $p.Value -Force}}
$script:foxV47Action=${function:Set-FoxActionStationary}
function Set-FoxAction([string]$action,[double]$seconds=0){
 if($script:fox.Action -eq 'roar' -and $action -ne 'roar' -and -not $script:fox.Jump){$script:fox.LastPose=$script:fox.Poses.idle[0]}
 if($action -eq 'roar'){$seconds=1.54;if($script:fox.Rest -or $script:fox.Action -eq 'sleep'){return}}
 & $script:foxV47Action $action $seconds
 if($action -eq 'roar' -and $script:fox.Action -eq 'roar'){$script:fox.RoarNextNote=$script:fox.Born+700;$script:fox.NextRoar=$script:fox.Born+25000;$script:fox.NextCursor=[Math]::Max($script:fox.NextCursor,$script:fox.Until+20000)}
}
# Complete the closing animation before choosing another random activity.
$script:foxV48Motion=${function:Update-FoxMotionStationary}
function Update-FoxMotion([double]$now,[double]$dt,[double]$cursorX,[double]$cursorY){
 $f=$script:fox
 $canFinish=-not $f.Dragging -and -not $f.Jump -and $f.FlightPhase -ne 'landing' -and -not $script:foxImage.IsMouseCaptured -and -not $script:foxMenu.IsOpen -and -not $script:appearanceWindow -and $now -ge $f.PauseUntil
 if($canFinish -and $now -ge $f.Until){
  if($f.Action -eq 'roar'){
   Set-FoxAction 'roar_return' .48
   $f.Born=$now;$f.Until=$now+480;$f.NextCursor=[Math]::Max($f.NextCursor,$f.Until+20000)
  }elseif($f.Action -eq 'roar_return'){
   Set-FoxAction 'idle' 1.2;$f.Born=$now;$f.Until=$now+1200;$f.LastPose=$f.Poses.idle[0]
  }
 }
 & $script:foxV48Motion $now $dt $cursorX $cursorY
}
function Choose-FoxActivity {
 $roll=$script:random.Next(100);$now=$script:animationClock.Elapsed.TotalMilliseconds
 if($roll -lt 36){Set-FoxAction 'idle' (2+$script:random.Next(4))}
 elseif($roll -lt 48){if($now -ge $script:fox.NextRoar){Set-FoxAction 'roar'}else{Set-FoxAction 'idle' 2}}
 elseif($roll -lt 67){Set-FoxAction 'run' (3+$script:random.Next(4))}
 elseif($roll -lt 80){Start-FoxJump}
 elseif($roll -lt 87){Set-FoxAction 'idle' 2}
 elseif($roll -lt 93){Set-FoxAction 'sleep' 12}
 else{Set-FoxAction 'idle' 2}
}
$script:foxV47Pose=${function:Update-FoxPoseCarry}
function Update-FoxPose([double]$now){
 & $script:foxV47Pose $now
 $f=$script:fox
 if($f.Dragging){Clear-FoxRoarNotes;return}
 Update-FoxRoarNotes $now
 if($f.Action -notin @('roar','roar_return') -or -not $f.Grounded -or $f.Jump -or $script:foxImage.IsMouseCaptured -or $script:foxMenu.IsOpen -or $now -lt $f.PauseUntil -or $script:appearanceWindow){return}
 $frames=Get-FoxRoarFrames $script:palette
 $i=if($f.Action -eq 'roar_return'){11+[Math]::Min(2,[int][Math]::Floor([Math]::Max(0.0,$now-$f.Born)/160.0))}else{[Math]::Min(13,[int][Math]::Floor([Math]::Max(0.0,$now-$f.Born)/140.0))}
 $f.RoarFrame=$i;$f.LastPose=$frames[$i]
 $script:foxImage.Source=Get-FoxStyleFrame $f.LastPose $script:birdStyle;[Windows.Controls.Canvas]::SetTop($script:foxImage,$f.Y)
 if($i -ge 5 -and $i -le 10 -and $now -ge $f.RoarNextNote){Emit-FoxRoarNote $i $now;$f.RoarNextNote=$now+230+$script:random.Next(120)}
}
