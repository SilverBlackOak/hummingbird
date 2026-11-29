# User-supplied animated flowers and fly sprites. Motion stays separate from artwork.
function Set-GardenTheme($dialog) {
  $dialog.Background=[System.Windows.Media.BrushConverter]::new().ConvertFromString('#F7F4EA')
  $dialog.Foreground=[System.Windows.Media.BrushConverter]::new().ConvertFromString('#203D36')
  $dialog.FontFamily=[System.Windows.Media.FontFamily]::new('Segoe UI')
  $dialog.FontSize*=1.3
  Set-GardenControlTheme $dialog.Content
}

function Set-GardenControlTheme($node) {
  if ($node -isnot [System.Windows.DependencyObject]) { return }
  if ($node -is [System.Windows.Controls.TextBlock]) {
    $node.TextWrapping='Wrap'
    if ($node.ReadLocalValue([System.Windows.Controls.TextBlock]::FontSizeProperty) -ne [System.Windows.DependencyProperty]::UnsetValue) { $node.FontSize*=1.3 }
  } elseif ($node -is [System.Windows.Controls.Control]) {
    if ($node.ReadLocalValue([System.Windows.Controls.Control]::FontSizeProperty) -ne [System.Windows.DependencyProperty]::UnsetValue) { $node.FontSize*=1.3 }
    $node.FontFamily=[System.Windows.Media.FontFamily]::new('Segoe UI')
    if ($node -is [System.Windows.Controls.Button]) {
      $node.Background=[System.Windows.Media.BrushConverter]::new().ConvertFromString('#C14C68'); $node.Foreground=[System.Windows.Media.Brushes]::White; $node.FontWeight='SemiBold'
    } elseif ($node -is [System.Windows.Controls.ListBox] -or $node -is [System.Windows.Controls.ComboBox] -or $node -is [System.Windows.Controls.TextBox]) {
      $node.Background=[System.Windows.Media.Brushes]::White; $node.Foreground=[System.Windows.Media.BrushConverter]::new().ConvertFromString('#203D36')
    }
    $node.BorderBrush=[System.Windows.Media.BrushConverter]::new().ConvertFromString('#719B82')
    if ($node -is [System.Windows.Controls.ListBoxItem]) {
      $style=[System.Windows.Style]::new([System.Windows.Controls.ListBoxItem])
      $trigger=[System.Windows.Trigger]::new(); $trigger.Property=[System.Windows.Controls.ListBoxItem]::IsSelectedProperty; $trigger.Value=$true
      $trigger.Setters.Add([System.Windows.Setter]::new([System.Windows.Controls.Control]::BackgroundProperty,[System.Windows.Media.BrushConverter]::new().ConvertFromString('#DBEADC')))
      $trigger.Setters.Add([System.Windows.Setter]::new([System.Windows.Controls.Control]::ForegroundProperty,[System.Windows.Media.BrushConverter]::new().ConvertFromString('#203D36')))
      $style.Triggers.Add($trigger); $node.Style=$style
    }
  }
  foreach ($child in [System.Windows.LogicalTreeHelper]::GetChildren($node)) { Set-GardenControlTheme $child }
}

function Initialize-GardenActivities {
  $script:flyDesigns=@((Get-GifSpriteFrames 'fly-023.gif'),(Get-GifSpriteFrames 'fly-019.gif'),(Get-GifSpriteFrames 'fly-009.gif'))
  $script:flowerChoices=@{ Lavender=$script:lavenderFrames; 'Pink roses'=(Read-CompanionGif 'pink-roses.gif' $true); 'Red rose'=(Read-CompanionGif 'red-rose.gif' $true); 'Blooming rose'=(Read-CompanionGif 'blooming-rose.gif' $true) }
  foreach ($entry in @($menu.Items | Where-Object Header -eq 'Give lavender')) { $menu.Items.Remove($entry) }
  foreach ($entry in @($trayMenu.Items | Where-Object Text -eq 'Give lavender')) { $trayMenu.Items.Remove($entry); $entry.Dispose() }
  $flowers=[System.Windows.Controls.MenuItem]::new(); $flowers.Header='Give flower'
  $trayFlowers=[System.Windows.Forms.ToolStripMenuItem]::new('Give flower')
  foreach ($name in @('Lavender','Pink roses','Red rose','Blooming rose')) {
    $option=[System.Windows.Controls.MenuItem]::new(); $option.Header=$name; $option.Add_Click({ param($sender,$args) Give-Flower ([string]$sender.Header) }); $flowers.Items.Add($option) | Out-Null
    $trayOption=[System.Windows.Forms.ToolStripMenuItem]::new($name); $trayOption.Add_Click({ param($sender,$args) Give-Flower ([string]$sender.Text) }); $trayFlowers.DropDownItems.Add($trayOption) | Out-Null
  }
  $menu.Items.Insert($menu.Items.Count-1,$flowers); $trayMenu.Items.Insert($trayMenu.Items.Count-1,$trayFlowers)
  $menu.FontSize=11.7; $menu.Background=[System.Windows.Media.BrushConverter]::new().ConvertFromString('#F7F4EA'); $menu.Foreground=[System.Windows.Media.BrushConverter]::new().ConvertFromString('#203D36')
  foreach ($entry in $menu.Items) { $entry.MinHeight=23; $entry.Padding=[System.Windows.Thickness]::new(4,3,4,3) }
  $trayMenu.Font=[System.Drawing.Font]::new('Segoe UI',11.7); $trayFlowers.DropDown.Font=$trayMenu.Font; $trayFood.DropDown.Font=$trayMenu.Font
  Update-RestMenus
}

function Give-Lavender { Give-Flower 'Lavender' }

function Give-Flower([string]$name) {
  if ($script:birdRuntime.State -eq 'resting') { return }
  if (-not $script:flowerChoices.ContainsKey($name)) { throw 'Choose a flower from the menu.' }
  Stop-FlowerBee
  if ($script:gift) { $canvas.Children.Remove($script:gift.Element) }
  $frames=$script:flowerChoices[$name]
  $height=switch($name) { 'Lavender' { 315.0 } 'Pink roses' { 280.0 } default { 150.0 } }
  $width=if ($name -eq 'Lavender') { 225.0 } else { [Math]::Min(245.0,$height*$frames[0].PixelWidth/$frames[0].PixelHeight) }
  $display=$screens[$script:desktopContext.Random.Next($screens.Count)].Bounds
  $x=$display.Left-$left+$script:desktopContext.Random.NextDouble()*[Math]::Max(0,$display.Width-$width)
  $y=$display.Top-$top+$script:desktopContext.Random.NextDouble()*[Math]::Max(0,$display.Height-$height)
  $safe=Get-SafeFlightTarget ($x-$bird.Width*.35) ($y-$bird.Height*.3)
  $flowerPoint=Get-ScreenPoint ($safe[0]+$bird.Width*.35) ($safe[1]+$bird.Height*.3) $width $height
  $element=New-PetImage $frames[0] $width $height
  $script:gift=[pscustomobject]@{ Element=$element; X=$flowerPoint[0]; Y=$flowerPoint[1]; Frames=$frames; FlowerName=$name }
  $canvas.Children.Add($element) | Out-Null; Set-Position $element $script:gift.X $script:gift.Y
  if (-not $script:spiderActive -and $web.Visibility -ne 'Visible') { $nest.Visibility='Collapsed'; Show-State 'gift' ''; $script:birdRuntime.StateUntil=[datetime]::MaxValue }
  $script:birdRuntime.HoverUntil=[datetime]::MinValue
  if($script:birdRuntime.State -eq 'gift'){Start-FlowerBee 'gift' | Out-Null}
}

function New-EdgeFlight([double]$size,[int]$edge=-1) {
  $b=$screens[$script:desktopContext.Random.Next($screens.Count)].Bounds
  $x0=$b.Left-$left; $y0=$b.Top-$top
  $x=$x0+$script:desktopContext.Random.NextDouble()*[Math]::Max(1,$b.Width-$size); $y=$y0+$script:desktopContext.Random.NextDouble()*[Math]::Max(1,$b.Height-$size)
  if ($edge -lt 0) { $edge=$script:desktopContext.Random.Next(4) }
  $angle=switch($edge) { 0 { $x=$x0-$size; ($script:desktopContext.Random.NextDouble()-.5)*.7 } 1 { $x=$x0+$b.Width; [Math]::PI+($script:desktopContext.Random.NextDouble()-.5)*.7 } 2 { $y=$y0-$size; [Math]::PI/2+($script:desktopContext.Random.NextDouble()-.5)*.7 } 3 { $y=$y0+$b.Height; -[Math]::PI/2+($script:desktopContext.Random.NextDouble()-.5)*.7 } }
  return [pscustomobject]@{ X=$x; Y=$y; VX=85.0*[Math]::Cos($angle); VY=85.0*[Math]::Sin($angle); Edge=$edge; Bounds=[System.Windows.Rect]::new($x0,$y0,$b.Width,$b.Height) }
}

function Start-FlyFeeding {
  foreach ($old in @($script:foodItems.ToArray() | Where-Object Kind -eq 'Flies')) { Cancel-ItemDragFor $old.Element; $canvas.Children.Remove($old.Element); $script:foodItems.Remove($old) | Out-Null }
  $elapsed=$script:desktopContext.Clock.ElapsedMilliseconds
  for($i=0;$i -lt 6;$i++) {
    $frames=$script:flyDesigns[$i%3]; $spawn=New-EdgeFlight 42
    $image=New-PetImage $frames[0] 42 42; $image.RenderTransformOrigin=[System.Windows.Point]::new(.5,.5); $image.RenderTransform=[System.Windows.Media.RotateTransform]::new(0)
    $canvas.Children.Add($image) | Out-Null; Set-Position $image $spawn.X $spawn.Y
    $actor=[pscustomobject]@{ Kind='Flies'; Element=$image; X=$spawn.X; Y=$spawn.Y; Landing=0; Frames=$frames; Born=$elapsed; VX=$spawn.VX; VY=$spawn.VY; Bounds=$spawn.Bounds; Edge=$spawn.Edge; CatchAfter=$elapsed+1800; Escapes=0; LastEscape=$elapsed-1000; Design=$i%3 }
    $script:foodItems.Add($actor);Register-DraggableItem $actor 'Flies'
  }
  $nest.Visibility='Collapsed'; $script:cursorVisit=$null; Show-State 'chasing flies' ''; $script:birdRuntime.HoverUntil=[datetime]::MinValue
}

function Update-Fly($fly,[double]$dt,[double]$elapsed,[double]$bx,[double]$by) {
  $fly.Element.Source=$fly.Frames[([int][Math]::Floor(($elapsed-$fly.AnimationBorn)/90)%$fly.Frames.Count)]
  if(Test-ItemHeld $fly.Element){return}
  $dx=$fly.X-($bx+$bird.Width*.4); $dy=$fly.Y-($by+$bird.Height*.4); $distance=[Math]::Sqrt($dx*$dx+$dy*$dy)
  if ($distance -lt 110 -and $elapsed-$fly.LastEscape -gt 650 -and $fly.Escapes -lt 3) {
    $length=[Math]::Max(1.0,$distance)
    $fly.VX=$dx/$length*440; $fly.VY=$dy/$length*440
    if ($distance -lt 1) { $fly.VX=440; $fly.VY=0 }
    $fly.LastEscape=$elapsed; $fly.CatchAfter=$elapsed+700; $fly.Escapes++
  }
  $fly.X+=$fly.VX*$dt; $fly.Y+=$fly.VY*$dt
  if ($elapsed-$fly.Born -gt 1100) {
    $b=$fly.Bounds
    if ($fly.X -lt $b.Left -or $fly.X -gt $b.Right-42) { $fly.VX=-$fly.VX; $fly.X=[Math]::Max($b.Left,[Math]::Min($b.Right-42,$fly.X)) }
    if ($fly.Y -lt $b.Top -or $fly.Y -gt $b.Bottom-42) { $fly.VY=-$fly.VY; $fly.Y=[Math]::Max($b.Top,[Math]::Min($b.Bottom-42,$fly.Y)) }
    $reachable=Get-SafeFlightTarget ($fly.X-$bird.Width*.4) ($fly.Y-$bird.Height*.4)
    $fly.X=$reachable[0]+$bird.Width*.4; $fly.Y=$reachable[1]+$bird.Height*.4
  }
  if ($elapsed-$fly.LastEscape -gt 700) { $fly.VX*=.97; $fly.VY*=.97; if ([Math]::Abs($fly.VX)+[Math]::Abs($fly.VY) -lt 90) { $fly.VX=70*[Math]::Cos($fly.Design+($elapsed-$fly.Born)/1100); $fly.VY=70*[Math]::Sin($fly.Design+($elapsed-$fly.Born)/1100) } }
  Set-Position $fly.Element $fly.X $fly.Y
}

function Update-Butterfly($actor,[double]$dt,[double]$elapsed) {
  $actor.Element.Source=$script:butterflyPalettes[$actor.ColorIndex][([int][Math]::Floor($elapsed/140)%2)]
  ([System.Windows.Media.RotateTransform]$actor.Element.RenderTransform).Angle=[Math]::Atan2($actor.VY,$actor.VX)*180/[Math]::PI+90
  if(Test-ItemHeld $actor.Element){return}
  $actor.X+=$actor.VX*$dt; $actor.Y+=$actor.VY*$dt
  if ($elapsed-$actor.Born -gt 1100) {
    $b=$actor.Bounds
    if ($actor.X -lt $b.Left -or $actor.X -gt $b.Right-42) { $actor.VX=-$actor.VX; $actor.X=[Math]::Max($b.Left,[Math]::Min($b.Right-42,$actor.X)) }
    if ($actor.Y -lt $b.Top -or $actor.Y -gt $b.Bottom-42) { $actor.VY=-$actor.VY; $actor.Y=[Math]::Max($b.Top,[Math]::Min($b.Bottom-42,$actor.Y)) }
  }
  $actor.Element.Source=$script:butterflyPalettes[$actor.ColorIndex][([int][Math]::Floor($elapsed/140)%2)]
  # The source butterfly head points upward. Rotate that heading into its velocity.
  ([System.Windows.Media.RotateTransform]$actor.Element.RenderTransform).Angle=[Math]::Atan2($actor.VY,$actor.VX)*180/[Math]::PI+90
}

function Get-GifSpriteFrames([string]$file) {
  $frames=Read-CompanionGif $file
  $bounds=@(); $size=1
  foreach ($frame in $frames) {
    $bitmap=[System.Windows.Media.Imaging.FormatConvertedBitmap]::new($frame,[System.Windows.Media.PixelFormats]::Bgra32,$null,0)
    $stride=$bitmap.PixelWidth*4; $pixels=New-Object byte[] ($stride*$bitmap.PixelHeight); $bitmap.CopyPixels($pixels,$stride,0)
    $b=[PetPixels]::VisibleBounds($pixels,$bitmap.PixelWidth,$bitmap.PixelHeight)
    $bounds+=,$b; $size=[Math]::Max($size,[Math]::Max($b[2]-$b[0]+1,$b[3]-$b[1]+1))
  }
  # Remove canvas travel from the GIF. The app supplies travel; scale stays fixed across frames.
  return ,@(for($i=0;$i -lt $frames.Count;$i++) {
    $b=$bounds[$i]; $w=$b[2]-$b[0]+1; $h=$b[3]-$b[1]+1
    $crop=[System.Windows.Media.Imaging.CroppedBitmap]::new($frames[$i],[System.Windows.Int32Rect]::new($b[0],$b[1],$w,$h))
    $visual=[System.Windows.Media.DrawingVisual]::new(); $dc=$visual.RenderOpen(); $dc.DrawImage($crop,[System.Windows.Rect]::new(($size-$w)/2,($size-$h)/2,$w,$h)); $dc.Close()
    $frame=[System.Windows.Media.Imaging.RenderTargetBitmap]::new($size,$size,96,96,[System.Windows.Media.PixelFormats]::Pbgra32); $frame.Render($visual); $frame.Freeze(); $frame
  })
}

function Test-GardenActivities {
  Test-SpiderEscape
  Assert-Refinement ([Math]::Abs($setup.FontSize-15.6) -lt .01 -and $trayMenu.Font.Size -gt 11.6) ('Text enlargement failed: setup {0}, menu {1}.' -f $setup.FontSize,$trayMenu.Font.Size)
  $flowerMenu=@($menu.Items | Where-Object Header -eq 'Give flower')[0]
  Assert-Refinement ($flowerMenu.Items.Count -eq 4 -and @($menu.Items | Where-Object Header -eq 'Give lavender').Count -eq 0) 'Flower submenu failed.'
  foreach ($name in @('Lavender','Pink roses','Red rose','Blooming rose')) {
    Give-Flower $name
    Assert-Refinement ($script:gift.FlowerName -eq $name -and $script:gift.Frames.Count -gt 1) 'Animated flower choice failed.'
  }
  $canvas.Children.Remove($script:gift.Element); $script:gift=$null
  foreach ($edge in 0..3) {
    $spawn=New-EdgeFlight 42 $edge
    $inward=switch($edge) { 0 { $spawn.VX -gt 0 } 1 { $spawn.VX -lt 0 } 2 { $spawn.VY -gt 0 } 3 { $spawn.VY -lt 0 } }
    Assert-Refinement $inward 'Edge entrance velocity points outward.'
  }
  Feed 'Flies'
  Assert-Refinement ($script:foodItems.Count -eq 6 -and @($script:foodItems | ForEach-Object Design | Select-Object -Unique).Count -eq 3) 'Six-fly designs failed.'
  Assert-Refinement (@($script:foodItems | Where-Object { $_.Frames.Count -gt 1 }).Count -eq 6) 'Fly animation frames are missing.'
  $fly=$script:foodItems[0]; $bx=[System.Windows.Controls.Canvas]::GetLeft($bird); $by=[System.Windows.Controls.Canvas]::GetTop($bird)
  $fly.X=$bx+$bird.Width*.4+30; $fly.Y=$by+$bird.Height*.4+20
  Update-Fly $fly .02 ($fly.Born+2000) $bx $by
  Assert-Refinement ($fly.Escapes -eq 1 -and $fly.CatchAfter -gt $fly.Born+2000) 'Fly did not evade the bird.'
  foreach ($item in $script:foodItems) { $canvas.Children.Remove($item.Element) }; $script:foodItems.Clear()
  Start-NaturePlay 'Butterflies'
  $butterfly=$script:playSprites[0]; $butterfly.VX=-70; $butterfly.VY=0
  Update-Butterfly $butterfly .01 $butterfly.Born
  Assert-Refinement ([Math]::Abs($butterfly.Element.RenderTransform.Angle-270) -lt .01) 'Butterfly head does not follow its heading.'
  foreach ($actor in $script:playSprites) { $canvas.Children.Remove($actor.Element) }; $script:playSprites.Clear()
  Show-State 'happy' ''; $script:birdRuntime.StateUntil=(Get-Date).AddSeconds(3)
  Save-GardenPreview
  [Console]::WriteLine('PASS: enlarged themed text, four animated flower choices, six animated flies, four inward entrances, fly evasion and head-first butterfly rotation.')
}

function Update-SpiderEscape {
  if (-not $script:spiderActive -or (Get-Date) -lt $script:nextEscapeTarget) { return }
  $script:nextEscapeTarget=(Get-Date).AddMilliseconds(100)
  $bx=[System.Windows.Controls.Canvas]::GetLeft($bird); $by=[System.Windows.Controls.Canvas]::GetTop($bird)
  $sx=[System.Windows.Controls.Canvas]::GetLeft($spider)+($spider.Width-$bird.Width)/2
  $sy=[System.Windows.Controls.Canvas]::GetTop($spider)+($spider.Height-$bird.Height)/2
  $away=[Math]::Atan2($by-$sy,$bx-$sx); $bestScore=[double]::NegativeInfinity; $best=@($bx,$by)
  $oldDistance=[Math]::Sqrt([Math]::Pow($bx-$sx,2)+[Math]::Pow($by-$sy,2))
  for($i=0;$i -lt 16;$i++) {
    $angle=$away+$i*[Math]::PI/8
    $target=Get-SafeFlightTarget ($bx+400*[Math]::Cos($angle)) ($by+400*[Math]::Sin($angle))
    $waypoint=Get-FlightWaypoint $bx $by $target[0] $target[1]
    $dx=$waypoint[0]-$bx; $dy=$waypoint[1]-$by; $length=[Math]::Sqrt($dx*$dx+$dy*$dy)
    if ($length -lt 1) { continue }
    $step=[Math]::Min(20.0,$length)
    $near=Get-ScreenPoint ($bx+$dx/$length*$step) ($by+$dy/$length*$step) $bird.Width $bird.Height
    $gain=[Math]::Sqrt([Math]::Pow($near[0]-$sx,2)+[Math]::Pow($near[1]-$sy,2))-$oldDistance
    $far=[Math]::Sqrt([Math]::Pow($target[0]-$sx,2)+[Math]::Pow($target[1]-$sy,2))
    $score=$gain*100+$far*.02
    if ($score -gt $bestScore) { $bestScore=$score; $best=$target }
  }
  $script:birdRuntime.TargetX=$best[0]; $script:birdRuntime.TargetY=$best[1]; $script:birdRuntime.HoverUntil=[datetime]::MinValue
}

function Test-SpiderEscape {
  $savedBird=@([System.Windows.Controls.Canvas]::GetLeft($bird),[System.Windows.Controls.Canvas]::GetTop($bird))
  $savedSpider=@([System.Windows.Controls.Canvas]::GetLeft($spider),[System.Windows.Controls.Canvas]::GetTop($spider))
  $savedMode=$script:companionSettings.FlightMode; $savedRect=$script:activeRect
  try {
    $script:companionSettings.FlightMode='Active'; $script:activeRect=$null
    $b=$screens[0].Bounds; $cx=$b.Left-$left+($b.Width-$bird.Width)/2; $cy=$b.Top-$top+($b.Height-$bird.Height)/2
    Set-Position $bird $cx $cy
    foreach ($side in @(-1,1)) {
      Set-Position $spider ($cx+$side*220) $cy
      $script:spiderActive=$true; $script:nextEscapeTarget=[datetime]::MinValue; Update-SpiderEscape
      Assert-Refinement (($script:birdRuntime.TargetX-$cx)*$side -lt 0) 'Escape target points toward the spider.'
      Assert-Refinement (Test-ScreenCoverage $script:birdRuntime.TargetX $script:birdRuntime.TargetY $bird.Width $bird.Height) 'Escape target leaves the screen.'
      $oldX=[System.Windows.Controls.Canvas]::GetLeft($bird); Move-BirdToward $script:birdRuntime.TargetX $script:birdRuntime.TargetY .03
      Assert-Refinement (([System.Windows.Controls.Canvas]::GetLeft($bird)-$oldX)*$side -lt 0) 'Bird did not fly away.'
      Set-Position $bird $cx $cy
    }
    Set-Position $bird ($b.Left-$left) $cy; Set-Position $spider ($b.Left-$left+180) $cy
    $script:nextEscapeTarget=[datetime]::MinValue; Update-SpiderEscape
    Assert-Refinement (Test-ScreenCoverage $script:birdRuntime.TargetX $script:birdRuntime.TargetY $bird.Width $bird.Height) 'Edge escape leaves the screen.'
    $script:companionSettings.FlightMode='Not-disturb'; $script:activeRect=[System.Windows.Rect]::new(0,0,$window.Width,$window.Height)
    $edge=Get-SafeFlightTarget 0 $cy; Set-Position $bird $edge[0] $edge[1]
    Set-Position $spider ($edge[0]+180) $edge[1]
    $script:nextEscapeTarget=[datetime]::MinValue; Update-SpiderEscape
    Move-BirdToward $script:birdRuntime.TargetX $script:birdRuntime.TargetY .03
    Assert-Refinement ([Math]::Abs([System.Windows.Controls.Canvas]::GetLeft($bird)-$edge[0])+[Math]::Abs([System.Windows.Controls.Canvas]::GetTop($bird)-$edge[1]) -gt .01) 'Maximized-window perimeter escape stalled.'
  } finally {
    $script:spiderActive=$false; $script:companionSettings.FlightMode=$savedMode; $script:activeRect=$savedRect
    Set-Position $bird $savedBird[0] $savedBird[1]; Set-Position $spider $savedSpider[0] $savedSpider[1]
  }
  [Console]::WriteLine('PASS: bird flees spiders on either side, moves away immediately, and uses a screen-safe edge escape.')
}

function Save-GardenPreview {
  $visual=[System.Windows.Media.DrawingVisual]::new(); $dc=$visual.RenderOpen()
  $dc.DrawRectangle([System.Windows.Media.BrushConverter]::new().ConvertFromString('#F7F4EA'),$null,[System.Windows.Rect]::new(0,0,1000,460))
  $names=@('Lavender','Pink roses','Red rose','Blooming rose')
  for($i=0;$i -lt 4;$i++) {
    $frames=$script:flowerChoices[$names[$i]]
    $maxHeight=if ($i -ge 2) { 150.0 } elseif ($i -eq 1) { 280.0 } else { 315.0 }
    $scale=[Math]::Min(190.0/$frames[0].PixelWidth,$maxHeight/$frames[0].PixelHeight)
    $dw=$frames[0].PixelWidth*$scale; $dh=$frames[0].PixelHeight*$scale
    $dc.DrawImage($frames[0],[System.Windows.Rect]::new($i*250+30+(190-$dw)/2,20+(315-$dh)/2,$dw,$dh))
    $text=[System.Windows.Media.FormattedText]::new($names[$i],[Globalization.CultureInfo]::InvariantCulture,[System.Windows.FlowDirection]::LeftToRight,[System.Windows.Media.Typeface]::new('Segoe UI'),18,[System.Windows.Media.BrushConverter]::new().ConvertFromString('#203D36'))
    $dc.DrawText($text,[System.Windows.Point]::new($i*250+30,350))
  }
  for($i=0;$i -lt 6;$i++) { $dc.DrawImage($script:flyDesigns[$i%3][0],[System.Windows.Rect]::new(250+$i*70,400,42,42)) }
  $dc.Close(); $bitmap=[System.Windows.Media.Imaging.RenderTargetBitmap]::new(1000,460,96,96,[System.Windows.Media.PixelFormats]::Pbgra32); $bitmap.Render($visual)
  $encoder=[System.Windows.Media.Imaging.PngBitmapEncoder]::new(); $encoder.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($bitmap)); $stream=[IO.File]::Create((Join-Path $script:root 'garden-preview.png')); $encoder.Save($stream); $stream.Dispose()
}
