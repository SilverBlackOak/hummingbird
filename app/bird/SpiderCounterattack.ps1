# A three-phase spider encounter: pursuit, counterattack, feather-covered exit.
Add-Type @'
public static class CounterColors {
  public static void Red(byte[] p) {
    for(int i=0;i<p.Length;i+=4){
      if(p[i+3]==0)continue;
      double v=System.Math.Max(p[i],System.Math.Max(p[i+1],p[i+2]));
      if(v<35)continue;
      p[i+2]=(byte)v;p[i+1]=(byte)(v*.20);p[i]=(byte)(v*.18);
    }
  }
}
'@
$script:spiderPhase='none'
$script:redBirdFrames=@{}

function Initialize-Counterattack {
  $sheet=[System.Windows.Media.Imaging.BitmapImage]::new([Uri](Join-Path $script:root 'assets/counter-feathers.png'))
  $script:featherSprites=@(foreach($box in @(@(0,0,340,730),@(340,0,155,730),@(495,0,210,730),@(705,0,255,730),@(960,0,245,730),@(1205,0,243,730),@(195,745,275,341),@(470,745,220,341),@(730,745,260,341),@(995,745,300,341))) {
    $crop=[System.Windows.Media.Imaging.CroppedBitmap]::new($sheet,[System.Windows.Int32Rect]::new($box[0],$box[1],$box[2],$box[3])); Normalize-PetSprite $crop
  })
  $script:lightning=[System.Windows.Controls.Canvas]::new(); $script:lightning.IsHitTestVisible=$false; $script:lightning.Visibility='Collapsed'
  for($i=0;$i -lt 4;$i++) {
    $bolt=[System.Windows.Shapes.Polygon]::new(); $bolt.Points=[System.Windows.Media.PointCollection]::new()
    foreach($p in @(@(13,0),@(4,16),@(11,16),@(1,34),@(21,12),@(13,12),@(23,0))) { $bolt.Points.Add([System.Windows.Point]::new($p[0],$p[1])) }
    $bolt.Fill=[System.Windows.Media.Brushes]::Gold; $bolt.Stroke=[System.Windows.Media.Brushes]::DarkGoldenrod; $bolt.StrokeThickness=1
    [System.Windows.Media.RenderOptions]::SetEdgeMode($bolt,[System.Windows.Media.EdgeMode]::Aliased)
    $script:lightning.Children.Add($bolt) | Out-Null
  }
  $script:featherCover=[System.Windows.Controls.Canvas]::new(); $script:featherCover.IsHitTestVisible=$false; $script:featherCover.Visibility='Collapsed'
  foreach($layer in @($script:lightning,$script:featherCover)) { $canvas.Children.Add($layer) | Out-Null; [System.Windows.Controls.Panel]::SetZIndex($layer,17) }
}

function Get-RedBirdFrame($source) {
  if (-not $script:redBirdFrames.ContainsKey($source)) {
    $bitmap=[System.Windows.Media.Imaging.FormatConvertedBitmap]::new($source,[System.Windows.Media.PixelFormats]::Bgra32,$null,0)
    $stride=$bitmap.PixelWidth*4; $pixels=New-Object byte[] ($stride*$bitmap.PixelHeight); $bitmap.CopyPixels($pixels,$stride,0); [CounterColors]::Red($pixels)
    $frame=[System.Windows.Media.Imaging.BitmapSource]::Create($bitmap.PixelWidth,$bitmap.PixelHeight,96,96,[System.Windows.Media.PixelFormats]::Bgra32,$null,$pixels,$stride); $frame.Freeze(); $script:redBirdFrames[$source]=$frame
  }
  return $script:redBirdFrames[$source]
}

function Start-Counterattack {
  if (-not $script:spiderActive -or $script:spiderPhase -ne 'pursuit') { return }
  $script:spiderPhase='counter'; $script:birdRuntime.State='counterattack'; $script:birdRuntime.StateUntil=[datetime]::MaxValue
  $script:spiderUntil=(Get-Date).AddSeconds(20); $script:cursorVisit=$null; $script:birdRuntime.HoverUntil=[datetime]::MinValue
  foreach($cloud in $script:clouds) { $canvas.Children.Remove($cloud.Element) }; $script:clouds.Clear()
  Update-BirdPose 0; Update-CounterEffects $script:desktopContext.Clock.ElapsedMilliseconds
}

function Get-SpiderSpawn {
  $bx=[System.Windows.Controls.Canvas]::GetLeft($bird); $by=[System.Windows.Controls.Canvas]::GetTop($bird)
  $angle=$script:desktopContext.Random.NextDouble()*2*[Math]::PI; $best=$null; $bestDistance=-1.0
  for($i=0;$i -lt 12;$i++) {
    $a=$angle+$i*[Math]::PI/6
    $point=Get-ScreenPoint ($bx+450*[Math]::Cos($a)) ($by+450*[Math]::Sin($a)) $spider.Width $spider.Height
    $distance=[Math]::Sqrt([Math]::Pow($point[0]-$bx,2)+[Math]::Pow($point[1]-$by,2))
    if ($distance -ge 300 -and $distance -le 600) { return ,$point }
    if ($distance -gt $bestDistance) { $best=$point; $bestDistance=$distance }
  }
  return ,$best
}

function Update-CounterEffects([double]$elapsed) {
  if ($script:spiderPhase -notin @('counter','feathered')) { return }
  $bird.Opacity=.65+.35*(.5+.5*[Math]::Sin($elapsed/1000.0*2*[Math]::PI))
  $script:lightning.Visibility='Visible'; $script:lightning.Opacity=.55+.35*[Math]::Abs([Math]::Sin($elapsed/600))
  $bx=[System.Windows.Controls.Canvas]::GetLeft($bird); $by=[System.Windows.Controls.Canvas]::GetTop($bird)
  Set-Position $script:lightning $bx $by
  for($i=0;$i -lt 4;$i++) {
    $angle=$i*[Math]::PI/2+.2*[Math]::Sin($elapsed/700)
    $bolt=$script:lightning.Children[$i]; $scale=$bird.Width/120.8*.7; $bolt.RenderTransform=[System.Windows.Media.ScaleTransform]::new($scale,$scale)
    Set-Position $bolt ($bird.Width*.5+[Math]::Cos($angle)*$bird.Width*.4-10*$scale) ($bird.Height*.5+[Math]::Sin($angle)*$bird.Height*.4-15*$scale)
  }
  if ($script:spiderPhase -eq 'feathered') {
    $age=$elapsed-$script:featherBorn; $opacity=[Math]::Max(0.0,[Math]::Min(1.0,(1800-$age)/600.0))
    $spider.Opacity=$opacity; $script:featherCover.Opacity=$opacity
    if ($age -ge 1800) { Save-Bird }
  }
}

function Update-CounterChase([double]$dt,[double]$elapsed) {
  $bx=[System.Windows.Controls.Canvas]::GetLeft($bird); $by=[System.Windows.Controls.Canvas]::GetTop($bird)
  $sx=[System.Windows.Controls.Canvas]::GetLeft($spider); $sy=[System.Windows.Controls.Canvas]::GetTop($spider)
  $dx=$sx-$bx; $dy=$sy-$by; $distance=[Math]::Sqrt($dx*$dx+$dy*$dy)
  if ($distance -lt 65) { Cover-SpiderInFeathers $elapsed; return }
  $best=$null; $bestDistance=-1.0; $away=[Math]::Atan2($dy,$dx)
  foreach($offset in @(0,.6,-.6,1.2,-1.2,1.8,-1.8,[Math]::PI)) {
    $angle=$away+$offset
    $reachable=Get-SafeFlightTarget ($sx+360*$dt*[Math]::Cos($angle)) ($sy+360*$dt*[Math]::Sin($angle))
    $point=Get-ScreenPoint $reachable[0] $reachable[1] $spider.Width $spider.Height
    $score=[Math]::Pow($point[0]-$bx,2)+[Math]::Pow($point[1]-$by,2)
    if ($score -gt $bestDistance) { $bestDistance=$score; $best=$point }
  }
  Set-Position $spider $best[0] $best[1]
  if ((Get-Date) -gt $script:spiderUntil) { Save-Bird }
}

function Cover-SpiderInFeathers([double]$elapsed) {
  $script:spiderPhase='feathered'; $script:birdRuntime.State='victorious'; $script:featherBorn=$elapsed
  $script:featherCover.Children.Clear(); $script:featherCover.Visibility='Visible'; $script:featherCover.Opacity=1
  Set-Position $script:featherCover ([System.Windows.Controls.Canvas]::GetLeft($spider)) ([System.Windows.Controls.Canvas]::GetTop($spider))
  for($i=0;$i -lt 16;$i++) {
    $size=$spider.Width*(.25+$script:desktopContext.Random.NextDouble()*.18)
    $feather=New-PetImage $script:featherSprites[$script:desktopContext.Random.Next($script:featherSprites.Count)] $size $size
    $feather.RenderTransformOrigin=[System.Windows.Point]::new(.5,.5); $feather.RenderTransform=[System.Windows.Media.RotateTransform]::new($script:desktopContext.Random.Next(360))
    Set-Position $feather ($script:desktopContext.Random.NextDouble()*[Math]::Max(0,$spider.Width-$size)) ($script:desktopContext.Random.NextDouble()*[Math]::Max(0,$spider.Height-$size))
    $script:featherCover.Children.Add($feather) | Out-Null
  }
}

function Reset-Counterattack {
  $script:spiderPhase='none'; $bird.Opacity=1; $spider.Opacity=1
  if ($script:lightning) { $script:lightning.Visibility='Collapsed' }
  if ($script:featherCover) { $script:featherCover.Visibility='Collapsed'; $script:featherCover.Children.Clear() }
}

function Save-CounterDetail([string]$name) {
  $window.UpdateLayout()
  $x=([System.Windows.Controls.Canvas]::GetLeft($bird)+[System.Windows.Controls.Canvas]::GetLeft($spider))/2-100
  $y=[System.Windows.Controls.Canvas]::GetTop($bird)-70
  $brush=[System.Windows.Media.VisualBrush]::new($canvas); $brush.ViewboxUnits='Absolute'; $brush.Viewbox=[System.Windows.Rect]::new($x,$y,400,300); $brush.Stretch='Fill'
  $visual=[System.Windows.Media.DrawingVisual]::new(); $dc=$visual.RenderOpen()
  $dc.DrawRectangle([System.Windows.Media.Brushes]::WhiteSmoke,$null,[System.Windows.Rect]::new(0,0,800,600)); $dc.DrawRectangle($brush,$null,[System.Windows.Rect]::new(0,0,800,600)); $dc.Close()
  $bitmap=[System.Windows.Media.Imaging.RenderTargetBitmap]::new(800,600,96,96,[System.Windows.Media.PixelFormats]::Pbgra32); $bitmap.Render($visual)
  $encoder=[System.Windows.Media.Imaging.PngBitmapEncoder]::new(); $encoder.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($bitmap)); $stream=[IO.File]::Create((Join-Path $script:root ($name+'.png'))); $encoder.Save($stream); $stream.Dispose()
}
