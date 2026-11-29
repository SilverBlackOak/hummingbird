# Sprite effects and autonomous play share the main animation clock.
function Read-CompanionGif([string]$fileName,[bool]$removeWhiteBackground=$false) {
  $gif=[System.Drawing.Image]::FromFile((Join-Path $script:root ('assets\'+$fileName)))
  $dimension=[System.Drawing.Imaging.FrameDimension]::new($gif.FrameDimensionsList[0]); $frames=@()
  for ($i=0;$i -lt $gif.GetFrameCount($dimension);$i++) {
    $gif.SelectActiveFrame($dimension,$i) | Out-Null
    $canvasFrame=[System.Drawing.Bitmap]::new($gif.Width,$gif.Height); $graphics=[System.Drawing.Graphics]::FromImage($canvasFrame); $graphics.Clear([System.Drawing.Color]::Transparent); $graphics.DrawImage($gif,0,0,$gif.Width,$gif.Height)
    if ($removeWhiteBackground) {
      # Remove only near-white pixels connected to an outer edge. Keep flower details.
      $visited=New-Object bool[] ($gif.Width*$gif.Height)
      $queue=[Collections.Generic.Queue[int]]::new()
      for ($x=0;$x -lt $gif.Width;$x++) { $queue.Enqueue($x); $queue.Enqueue(($gif.Height-1)*$gif.Width+$x) }
      for ($y=0;$y -lt $gif.Height;$y++) { $queue.Enqueue($y*$gif.Width); $queue.Enqueue($y*$gif.Width+$gif.Width-1) }
      while ($queue.Count -gt 0) {
        $index=$queue.Dequeue(); if ($visited[$index]) { continue }; $visited[$index]=$true
        $x=$index%$gif.Width; $y=[int][Math]::Floor($index/$gif.Width); $color=$canvasFrame.GetPixel($x,$y)
        $white=$color.R -ge 235 -and $color.G -ge 235 -and $color.B -ge 235
        $backgroundShadow=$fileName -eq 'red-rose.gif' -and $color.R -ge 110 -and [Math]::Abs([int]$color.R-$color.G) -le 12 -and [Math]::Abs([int]$color.R-$color.B) -le 12
        if ($color.A -ne 0 -and -not $white -and -not $backgroundShadow) { continue }
        $canvasFrame.SetPixel($x,$y,[Drawing.Color]::Transparent)
        if ($x -gt 0) { $queue.Enqueue($index-1) }; if ($x -lt $gif.Width-1) { $queue.Enqueue($index+1) }
        if ($y -gt 0) { $queue.Enqueue($index-$gif.Width) }; if ($y -lt $gif.Height-1) { $queue.Enqueue($index+$gif.Width) }
      }
    }
    $stream=[IO.MemoryStream]::new(); $canvasFrame.Save($stream,[System.Drawing.Imaging.ImageFormat]::Png); $stream.Position=0
    $bitmap=[System.Windows.Media.Imaging.BitmapImage]::new(); $bitmap.BeginInit(); $bitmap.CacheOption='OnLoad'; $bitmap.StreamSource=$stream; $bitmap.EndInit(); $bitmap.Freeze(); $frames+=$bitmap
    $graphics.Dispose(); $canvasFrame.Dispose(); $stream.Dispose()
  }
  $gif.Dispose(); return ,$frames
}

function Get-PlaySprite([int]$column,[int]$row) {
  $sheet=[System.Windows.Media.Imaging.BitmapImage]::new([Uri](Join-Path $script:root 'assets\play-sprites.png'))
  $w=[int][Math]::Floor($sheet.PixelWidth/3); $h=[int][Math]::Floor($sheet.PixelHeight/2)
  $crop=[System.Windows.Media.Imaging.CroppedBitmap]::new($sheet,[System.Windows.Int32Rect]::new($column*$w,$row*$h,$w,$h))
  $source=[System.Windows.Media.Imaging.FormatConvertedBitmap]::new($crop,[System.Windows.Media.PixelFormats]::Bgra32,$null,0)
  $stride=$w*4; $pixels=New-Object byte[] ($stride*$h); $source.CopyPixels($pixels,$stride,0)
  # Clip soft transparent fringes at display time; keep the generated pixel art.
  for ($p=3;$p -lt $pixels.Length;$p+=4) { $pixels[$p]=if ($pixels[$p] -lt 240) { 0 } else { 255 } }
  $sprite=[System.Windows.Media.Imaging.BitmapSource]::Create($w,$h,96,96,[System.Windows.Media.PixelFormats]::Bgra32,$null,$pixels,$stride); $sprite.Freeze(); return $sprite
}

function New-PetImage($source,[double]$width,[double]$height) {
  $image=[System.Windows.Controls.Image]::new(); $image.Source=$source; $image.Width=$width; $image.Height=$height; $image.IsHitTestVisible=$false
  [System.Windows.Media.RenderOptions]::SetBitmapScalingMode($image,[System.Windows.Media.BitmapScalingMode]::NearestNeighbor)
  return $image
}

function Initialize-CompanionInteractions {
  $script:sleepSprite=Get-SleepPalette $script:sleepSprite $script:companionSettings.Palette
  $script:heartFrames=Read-CompanionGif 'click-hearts.gif'
  $script:starFrames=Read-CompanionGif 'flight-stars.gif'
  $script:flowerFrames=Read-CompanionGif 'flower-love.gif'
  $script:lavenderFrames=Read-CompanionGif 'lavender-gift.gif'
  # Reduce effect sources to a fixed pixel grid before nearest-neighbor display.
  foreach ($name in @('heartFrames','starFrames','flowerFrames')) {
    $frames=Get-Variable $name -Scope Script -ValueOnly
    $small=@(foreach ($frame in $frames) { $scaled=[System.Windows.Media.Imaging.TransformedBitmap]::new($frame,[System.Windows.Media.ScaleTransform]::new(32.0/$frame.PixelWidth,32.0/$frame.PixelHeight)); $scaled.Freeze(); $scaled })
    Set-Variable $name $small -Scope Script
  }
  Initialize-Bath
  $script:butterflyFrames=@((Get-PlaySprite 0 0),(Get-PlaySprite 1 0))
  $script:leafFrames=@((Get-PlaySprite 2 0),(Get-PlaySprite 0 1))
  $script:clouds=[Collections.Generic.List[object]]::new()
  $script:playSprites=[Collections.Generic.List[object]]::new()
  $script:gift=$null
  $script:cursorVisit=$null
  $script:nextCursorVisit=(Get-Date).AddSeconds(20)
  $script:nextNatureVisit=(Get-Date).AddSeconds(55+$script:desktopContext.Random.Next(55))
  $script:heartBursts=0; $script:flowerVisits=0
  $script:starCloud=New-PetImage $script:starFrames[0] ($bird.Width*1.65) ($bird.Height*1.65)
  $script:starCloud.Visibility='Collapsed'
  $script:nextSparkle=(Get-Date).AddSeconds(20)
  $canvas.Children.Add($script:starCloud) | Out-Null; [System.Windows.Controls.Panel]::SetZIndex($script:starCloud,5)
  $script:zzz=[System.Windows.Controls.Canvas]::new(); $script:zzz.Width=130; $script:zzz.Height=75; $script:zzz.IsHitTestVisible=$false
  $script:zzzLetters=@()
  foreach ($letterSize in @(18,25,32)) {
    $letter=[System.Windows.Controls.TextBlock]::new(); $letter.Text='Z'; $letter.FontFamily=[System.Windows.Media.FontFamily]::new('Consolas'); $letter.FontSize=$letterSize; $letter.FontWeight='Bold'; $letter.Foreground=[System.Windows.Media.Brushes]::White
    $shadow=[System.Windows.Media.Effects.DropShadowEffect]::new(); $shadow.Color=[System.Windows.Media.Colors]::Black; $shadow.BlurRadius=0; $shadow.ShadowDepth=2; $letter.Effect=$shadow
    $script:zzz.Children.Add($letter) | Out-Null; $script:zzzLetters+=$letter
  }
  $canvas.Children.Add($script:zzz) | Out-Null; [System.Windows.Controls.Panel]::SetZIndex($script:zzz,12)
  [System.Windows.Controls.Panel]::SetZIndex($nest,8); [System.Windows.Controls.Panel]::SetZIndex($bird,10); [System.Windows.Controls.Panel]::SetZIndex($web,15)
  $web.Width=$bird.Width*1.15; $web.Height=$bird.Height*1.15
  $script:zzz.Visibility='Collapsed'
}

function Get-SleepPalette($source,[string]$palette) {
  $bitmap=[System.Windows.Media.Imaging.FormatConvertedBitmap]::new($source,[System.Windows.Media.PixelFormats]::Bgra32,$null,0)
  $stride=$bitmap.PixelWidth*4; $pixels=New-Object byte[] ($stride*$bitmap.PixelHeight); $bitmap.CopyPixels($pixels,$stride,0)
  for ($p=0;$p -lt $pixels.Length;$p+=4) {
    $b=[int]$pixels[$p]; $g=[int]$pixels[$p+1]; $r=[int]$pixels[$p+2]
    if ($g -gt $r*1.15 -and $g -gt $b*1.1) {
      switch ($palette) {
        "Anna's" { $pixels[$p]=[byte]$g; $pixels[$p+1]=[byte]($g*0.65); $pixels[$p+2]=[byte]($g*0.28) }
        'Rufous' { $pixels[$p]=[byte]($g*0.25); $pixels[$p+1]=[byte]($g*0.56); $pixels[$p+2]=[byte]([Math]::Min(255,$g*1.1)) }
        'Violet-crowned' { $pixels[$p]=[byte]$g; $pixels[$p+1]=[byte]($g*0.45); $pixels[$p+2]=[byte]($g*0.64) }
      }
    } elseif ($r -gt $g*1.35 -and $r -gt $b*1.2) {
      switch ($palette) {
        "Anna's" { $pixels[$p]=[byte]($r*0.65); $pixels[$p+1]=[byte]($r*0.2) }
        'Black-chinned' { $pixels[$p]=[byte]($r*0.38); $pixels[$p+1]=[byte]($r*0.12); $pixels[$p+2]=[byte]($r*0.25) }
        'Violet-crowned' { $pixels[$p]=[byte]$r; $pixels[$p+1]=[byte]$r }
        'Rufous' { $pixels[$p]=[byte]($r*0.22); $pixels[$p+1]=[byte]($r*0.5) }
      }
    }
  }
  $result=[System.Windows.Media.Imaging.BitmapSource]::Create($bitmap.PixelWidth,$bitmap.PixelHeight,96,96,[System.Windows.Media.PixelFormats]::Bgra32,$null,$pixels,$stride); $result.Freeze(); return $result
}

function Place-SleepingBird {
  $nest.Width=$bird.Width*0.95; $nest.Height=$bird.Height*0.65
  Set-Position $nest ([System.Windows.Controls.Canvas]::GetLeft($bird)) ([System.Windows.Controls.Canvas]::GetTop($bird)+$bird.Height*0.5)
  $nest.Visibility='Visible'
}

function Initialize-Bath {
  $script:waterFrames=Read-CompanionGif 'waterfall.gif'
  $script:bathFrames=@($script:paletteFrames[$script:companionSettings.Palette][0])
  $script:bathActor=New-PetImage $script:bathFrames[0] $bird.Width $bird.Height
  $script:bathActor.RenderTransformOrigin=[System.Windows.Point]::new(0.5,0.5); $script:bathActor.RenderTransform=[System.Windows.Media.ScaleTransform]::new(1,1)
  $script:bathActor.Visibility='Collapsed'; $canvas.Children.Add($script:bathActor) | Out-Null
  [System.Windows.Controls.Panel]::SetZIndex($script:bathActor,11)
  $script:bath=$null
}

function Begin-Bath {
  $screen=$screens[$script:desktopContext.Random.Next($screens.Count)]; $onLeft=$script:desktopContext.Random.Next(2) -eq 0
  $waterfall.Height=$screen.Bounds.Height
  $waterfall.Stretch='Fill'
  $x=if ($onLeft) { $screen.Bounds.Left-$left } else { $screen.Bounds.Right-$left-$waterfall.Width }
  $y=$screen.Bounds.Top-$top
  Set-Position $waterfall $x $y; $waterfall.Visibility='Visible'
  $targetX=if ($onLeft) { $x } else { $x+$waterfall.Width-$bird.Width }
  $targetX=[Math]::Max(0,[Math]::Min($window.Width-$bird.Width,$targetX))
  $actorX=$targetX
  $bathY=$y+$script:desktopContext.Random.Next(15,[Math]::Max(16,[int]($waterfall.Height-$bird.Height-15)))
  $script:bath=[pscustomobject]@{ X=$targetX; Y=$bathY; Born=0.0; Stage='approach'; Mirror=$(if ($onLeft) { -1 } else { 1 }); WaterX=$x; WaterY=$y; ActorX=$actorX; ExitX=$(if ($onLeft) { $targetX+$bird.Width*1.8 } else { $targetX-$bird.Width*1.8 }); Entries=0 }
  Show-State 'washing' ''; $nest.Visibility='Collapsed'; $script:cursorVisit=$null; $script:birdRuntime.StateUntil=[datetime]::MaxValue
  Reset-BathFishEvents
}

function Update-Bath([double]$dt,[double]$elapsed) {
  $waterfall.Source=$script:waterFrames[([int][Math]::Floor($elapsed/100)%$script:waterFrames.Count)]
  if (-not $script:bath) { return }
  if ($script:birdRuntime.State -ne 'washing' -or $bird.IsMouseCaptured) { $script:bath=$null; $waterfall.Visibility='Collapsed'; $script:bathActor.Visibility='Collapsed'; $bird.Opacity=1; return }
  $bath=$script:bath
  if ($bath.Stage -eq 'approach') {
    Move-BirdToward $bath.X $bath.Y $dt
    if ([Math]::Abs([System.Windows.Controls.Canvas]::GetLeft($bird)-$bath.X) -lt 8 -and [Math]::Abs([System.Windows.Controls.Canvas]::GetTop($bird)-$bath.Y) -lt 8) { $bath.Stage='splash'; $bath.Born=$elapsed; $bath.Entries++ }
  } elseif ($bath.Stage -eq 'splash') {
    $animationBorn=if($bath.PSObject.Properties['AnimationBorn']){$bath.AnimationBorn}else{$bath.Born}
    $bird.Opacity=0; $script:bathActor.Visibility='Visible'; $script:bathActor.Source=Get-StyledBirdFrame $script:bathFrames[([int][Math]::Floor(($elapsed-$animationBorn)/160)%$script:bathFrames.Count)]
    ([System.Windows.Media.ScaleTransform]$script:bathActor.RenderTransform).ScaleX=$bath.Mirror
    $waterfall.Visibility='Visible'
    Set-Position $script:bathActor $bath.ActorX $bath.Y
    if ($elapsed-$bath.Born -ge 10000) { $bath.Stage='exit'; $script:bathActor.Visibility='Collapsed'; $bird.Opacity=1 }
  } else {
    Move-BirdToward $bath.ExitX $bath.Y $dt
    if ([Math]::Abs([System.Windows.Controls.Canvas]::GetLeft($bird)-[Math]::Max(0,[Math]::Min($window.Width-$bird.Width,$bath.ExitX))) -lt 8) { $script:bath=$null; $waterfall.Visibility='Collapsed'; $script:bathActor.Visibility='Collapsed'; Clear-WaterfallFish; $bird.Opacity=1; Start-BranchRoutine 'dry'; $script:birdRuntime.HoverUntil=[datetime]::MinValue }
  }
}

function Add-PetCloud([string]$kind,[double]$seconds=3) {
  if ($script:birdRuntime.State -eq 'resting') { return }
  $old=@($script:clouds.ToArray() | Where-Object Kind -eq $kind) | Select-Object -First 1
  if ($old) {
    # Extend the existing effect without replacing a visible sprite with zero opacity.
    $old.Lifetime=$script:desktopContext.Clock.ElapsedMilliseconds-$old.Born+3000
    if ($kind -eq 'Hearts') { $script:heartBursts++ }
    return
  }
  $frames=if ($kind -eq 'Flowers') { $script:flowerFrames } elseif ($kind -eq 'Stars') { $script:starFrames } else { $script:heartFrames }
  $element=[System.Windows.Controls.Canvas]::new(); $element.Width=$bird.Width*0.4; $element.Height=$bird.Height*0.4; $element.IsHitTestVisible=$false; $element.Opacity=0
  $element.RenderTransformOrigin=[System.Windows.Point]::new(0.5,0.5)
  $element.RenderTransform=[System.Windows.Media.RotateTransform]::new($(if ($kind -eq 'Stars') { 25 } else { -20 }))
  $sprite=New-PetImage $frames[0] ($bird.Width*0.4) ($bird.Height*0.4)
  $part=New-PetImage $frames[0] $sprite.Width $sprite.Height; Set-Position $part 0 0; $element.Children.Add($part) | Out-Null
  $canvas.Children.Add($element) | Out-Null; [System.Windows.Controls.Panel]::SetZIndex($element,12)
  Set-Position $element ([System.Windows.Controls.Canvas]::GetLeft($bird)+($bird.Width-$element.Width)/2) ([System.Windows.Controls.Canvas]::GetTop($bird)-$element.Height*.65)
  $script:clouds.Add([pscustomobject]@{ Element=$element; Frames=$frames; Born=$script:desktopContext.Clock.ElapsedMilliseconds; Lifetime=3000; Phase=0; Kind=$kind })
  if ($kind -eq 'Hearts') { $script:heartBursts++ }
}

function Give-Lavender {
  if ($script:birdRuntime.State -eq 'resting') { return }
  if ($script:gift) { $canvas.Children.Remove($script:gift.Element) }
  $element=New-PetImage $script:lavenderFrames[0] 225 315
  $x=$script:desktopContext.Random.Next(35,[Math]::Max(36,[int]$window.Width-260)); $y=$script:desktopContext.Random.Next(90,[Math]::Max(91,[int]$window.Height-350))
  $safe=Get-SafeFlightTarget ($x-$bird.Width*.35) ($y-$bird.Height*.3); $x=[Math]::Min($window.Width-225,$safe[0]+$bird.Width*.35); $y=[Math]::Min($window.Height-315,$safe[1]+$bird.Height*.3)
  $script:gift=[pscustomobject]@{ Element=$element; X=[double]$x; Y=[double]$y }
  $canvas.Children.Add($element) | Out-Null; Set-Position $element $x $y
  if (-not $script:spiderActive -and $web.Visibility -ne 'Visible') { $nest.Visibility='Collapsed'; Show-State 'gift' '*'; $script:birdRuntime.StateUntil=[datetime]::MaxValue }
  $script:birdRuntime.HoverUntil=[datetime]::MinValue
}

function Start-NaturePlay([string]$kind) {
  if ($script:birdRuntime.State -eq 'resting') { return }
  foreach ($old in $script:playSprites) { Cancel-ItemDragFor $old.Element; $canvas.Children.Remove($old.Element) }; $script:playSprites.Clear()
  $count=if ($kind -eq 'Butterflies') { 9 } else { 18 }
  for ($i=0;$i -lt $count;$i++) {
    $source=if ($kind -eq 'Butterflies') { $script:butterflyPalettes[$i%4][0] } else { $script:leafFrames[$i%6] }
    $element=New-PetImage $source 42 42; $element.RenderTransformOrigin=[System.Windows.Point]::new(0.5,0.5); $element.RenderTransform=[System.Windows.Media.RotateTransform]::new(0)
    $spawn=New-EdgeFlight 42
    $x=if ($kind -eq 'Butterflies') { $spawn.X } else { $script:desktopContext.Random.Next(10,[Math]::Max(11,[int]$window.Width-60)) }
    $y=if ($kind -eq 'Butterflies') { $spawn.Y } else { -45.0-$i*40 }
    $canvas.Children.Add($element) | Out-Null
    $actor=[pscustomobject]@{ Element=$element; X=[double]$x; Y=[double]$y; Kind=$kind; Born=$script:desktopContext.Clock.ElapsedMilliseconds; Phase=$i*1.3; ColorIndex=$i%4; VX=$spawn.VX; VY=$spawn.VY; Edge=$spawn.Edge; Bounds=$spawn.Bounds }
    $script:playSprites.Add($actor);Register-DraggableItem $actor $kind
  }
  if (-not $script:spiderActive -and $web.Visibility -ne 'Visible') { $nest.Visibility='Collapsed'; Show-State 'playing' '*'; $script:birdRuntime.HoverUntil=[datetime]::MinValue }
  $script:cursorVisit=$null
}

function Start-CursorVisit([double]$x,[double]$y) {
  $radius=[Math]::Max(70,$bird.Width*0.6)
  $cx=[Math]::Max($radius+$bird.Width/2,[Math]::Min($window.Width-$radius-$bird.Width/2,$x))
  $cy=[Math]::Max($radius+$bird.Height/2,[Math]::Min($window.Height-$radius-$bird.Height/2,$y))
  $script:cursorVisit=[pscustomobject]@{ X=$cx; Y=$cy; Radius=$radius; Angle=0.0; Stage='approach'; Born=$script:desktopContext.Clock.ElapsedMilliseconds }
  $script:birdRuntime.HoverUntil=[datetime]::MinValue
}

function Update-CompanionInteractions([double]$dt,[double]$elapsed,[double]$bx,[double]$by) {
  # Independent heart clouds mean successive clicks add to, rather than reset, hearts.
  for ($i=$script:clouds.Count-1;$i -ge 0;$i--) {
    $cloud=$script:clouds[$i]; $age=$elapsed-$cloud.Born
    if ($age -gt $cloud.Lifetime) { $canvas.Children.Remove($cloud.Element); $script:clouds.RemoveAt($i); continue }
    foreach ($part in $cloud.Element.Children) { $part.Source=$cloud.Frames[([int][Math]::Floor($age/540)+$cloud.Phase)%$cloud.Frames.Count] }
    $desiredOpacity=Get-EffectOpacity $age $cloud.Lifetime
    $delta=$desiredOpacity-$cloud.Element.Opacity
    $cloud.Element.Opacity+=[Math]::Max(-4.0*$dt,[Math]::Min(4.0*$dt,$delta))
    $offset=($cloud.Phase-1.5)*10
    Set-Position $cloud.Element ($bx+($bird.Width-$cloud.Element.Width)/2) ($by-$cloud.Element.Height*.65-1.5*[Math]::Sin($age/1200))
  }
  $awake=$script:birdRuntime.State -notin @('sleeping','nesting','trapped','resting','washing','scared','counterattack','victorious') -and -not $script:flowerBee
  $script:starCloud.Visibility='Collapsed'
  if ((Get-Date) -ge $script:nextSparkle -and $awake) { Add-PetCloud 'Hearts'; $script:nextSparkle=(Get-Date).AddSeconds(20) }
  $script:starCloud.Source=$script:starFrames[([int][Math]::Floor($elapsed/230)%$script:starFrames.Count)]
  Set-Position $script:starCloud ($bx-$bird.Width*0.3) ($by-$bird.Height*0.3)
  $asleep=$script:branchRoutine -and $script:branchRoutine.Kind -eq 'sleep' -and -not $script:branchRoutine.Waking -and $elapsed-$script:branchRoutine.Born -ge 1000
  $script:zzz.Visibility=if ($asleep -or ($script:birdRuntime.State -eq 'sleeping' -and -not $script:branchRoutine)) { 'Visible' } else { 'Collapsed' }
  $zzzPoint=Get-ScreenPoint ($bx+$bird.Width*.70) ($by+$bird.Height*.1) $script:zzz.Width $script:zzz.Height
  Set-Position $script:zzz $zzzPoint[0] $zzzPoint[1]
  for ($i=0;$i -lt 3;$i++) { $phase=($elapsed/1100+$i*0.25)%1; Set-Position $script:zzzLetters[$i] ($i*26+$phase*14) (38-$i*12-$phase*18); $script:zzzLetters[$i].Opacity=0.3+0.7*[Math]::Sin($phase*[Math]::PI) }
  if ($script:gift) { $script:gift.Element.Source=$script:gift.Frames[([int][Math]::Floor($elapsed/180)%$script:gift.Frames.Count)] }
  for ($i=$script:playSprites.Count-1;$i -ge 0;$i--) {
    $actor=$script:playSprites[$i]; $age=$elapsed-$actor.Born
    if(Test-ItemHeld $actor.Element){
      if($actor.Kind -eq 'Butterflies'){Update-Butterfly $actor $dt $elapsed}
      else{([Windows.Media.RotateTransform]$actor.Element.RenderTransform).Angle=[Math]::Sin($elapsed/500+$actor.Phase)*35}
      continue
    }
    if ($age -gt 22000 -or ($actor.Kind -ne 'Butterflies' -and ($actor.X -gt $window.Width+80 -or $actor.Y -gt $window.Height+70))) { $canvas.Children.Remove($actor.Element); $script:playSprites.RemoveAt($i); continue }
    if ($actor.Kind -eq 'Butterflies') {
      Update-Butterfly $actor $dt $elapsed
    } else {
      $actor.Y+=80*$dt; $actor.X+=[Math]::Sin($elapsed/650+$actor.Phase)*48*$dt
      ([System.Windows.Media.RotateTransform]$actor.Element.RenderTransform).Angle=[Math]::Sin($elapsed/500+$actor.Phase)*35
    }
    Set-Position $actor.Element $actor.X $actor.Y
  }
}

function Get-PetSpeed {
  if ($script:birdRuntime.State -eq 'fish-scared') { return 792.0 }
  if ($script:growingGarden -and $script:growingGarden.Stage -ne 'done') { return 792.0 }
  if ($script:spiderActive) { if ($script:spiderPhase -in @('counter','feathered')) { return 792.0 }; return 300.0 }
  if ($script:foodItems.Count -gt 0 -or $script:gift) { return 792.0 }
  if ($script:playSprites.Count -gt 0 -or $script:cursorVisit -or $script:birdRuntime.State -eq 'washing') { return 396.0 }
  if ((Get-Date) -ge $script:nextSpeedChange) {
    $script:idleSpeed=@(396.0,264.0,198.0)[$script:desktopContext.Random.Next(3)]
    $script:nextSpeedChange=(Get-Date).AddSeconds(8+$script:desktopContext.Random.Next(8))
  }
  return $script:idleSpeed
}

function Move-BirdToward([double]$x,[double]$y,[double]$dt) {
  $bx=[System.Windows.Controls.Canvas]::GetLeft($bird); $by=[System.Windows.Controls.Canvas]::GetTop($bird)
  $target=Get-FlightWaypoint $bx $by $x $y; $x=$target[0]; $y=$target[1]
  $dx=$x-$bx; $dy=$y-$by; $distance=[Math]::Sqrt($dx*$dx+$dy*$dy)
  if ($distance -lt 0.1) { return }
  $step=[Math]::Min((Get-PetSpeed)*$dt,$distance)
  if ([Math]::Abs($dx) -gt 0.3) { $script:birdRuntime.Facing=if ($dx -lt 0) { -1 } else { 1 }; $script:mirrorDirection=$script:birdRuntime.Facing }
  $ratio=[Math]::Abs($dy)/[Math]::Max(0.01,[Math]::Abs($dx))
  $script:direction=if ($ratio -gt 2.414) { if ($dy -lt 0) { 'Up' } else { 'Down' } } elseif ($ratio -gt 0.414) { if ($dy -lt 0) { 'UpDiagonal' } else { 'DownDiagonal' } } else { 'Right' }
  if ($script:direction -in @('Up','Down')) { $script:mirrorDirection=1 }
  $nx=$bx+$dx/$distance*$step; $ny=$by+$dy/$distance*$step
  $safe=Get-ScreenPoint $nx $ny $bird.Width $bird.Height
  if ([Math]::Abs($safe[0]-$bx)+[Math]::Abs($safe[1]-$by) -lt .01 -and $distance -gt 20) {
    # Disconnected monitor islands have no visible corridor. Transfer at the edge.
    $safe=Get-ScreenPoint $x $y $bird.Width $bird.Height
  }
  Set-Position $bird $safe[0] $safe[1]
}

function Save-PrototypeScene([string]$name) {
  $window.UpdateLayout()
  $bitmap=[System.Windows.Media.Imaging.RenderTargetBitmap]::new([int]$window.Width,[int]$window.Height,96,96,[System.Windows.Media.PixelFormats]::Pbgra32)
  $bitmap.Render($canvas); $encoder=[System.Windows.Media.Imaging.PngBitmapEncoder]::new(); $encoder.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($bitmap))
  $stream=[IO.File]::Create((Join-Path $script:root ($name+'.png'))); $encoder.Save($stream); $stream.Dispose()
}

function Start-InteractionTest {
  $script:testStep=0
  $script:testEndStep=13
  $script:interactionTestTimer=[System.Windows.Threading.DispatcherTimer]::new(); $script:interactionTestTimer.Interval=[TimeSpan]::FromSeconds(1.2)
  $script:interactionTestTimer.Add_Tick({ param($sender,$eventArgs)
    switch ($script:testStep) {
      0 {
        if ($script:birdRuntime.EatenCount -ne 3) { throw 'Three food pickups did not complete.' }
        if ((Get-PetSpeed) -ne 135) { throw 'Default flight speed is incorrect.' }
        1..3 | ForEach-Object { Add-PetCloud 'Hearts'; Add-PetCloud 'Stars' }
        if (@($script:clouds | Where-Object Kind -eq 'Hearts').Count -ne 1 -or @($script:clouds | Where-Object Kind -eq 'Stars').Count -ne 1) { throw 'Duplicate effect clouds exist.' }
      }
      1 {
        Save-PrototypeScene 'preview-click-hearts'; Give-Lavender
        if ((Get-PetSpeed) -ne 270) { throw 'Gift flight speed is incorrect.' }
        $script:gift.X=[System.Windows.Controls.Canvas]::GetLeft($bird)+$bird.Width*0.35; $script:gift.Y=[System.Windows.Controls.Canvas]::GetTop($bird)+$bird.Height*0.3
      }
      2 {
        if ($script:flowerVisits -ne 1) { throw 'Lavender was not reached.' }
        if (@($script:clouds | Where-Object Kind -eq 'Flowers').Count -eq 0) { throw 'Flower arrival effect is missing.' }
        Save-PrototypeScene 'preview-lavender'; Start-NaturePlay 'Butterflies'
        if ($script:playSprites.Count -ne 9) { throw 'Nine butterflies are required.' }
      }
      3 { Save-PrototypeScene 'preview-butterflies'; Start-NaturePlay 'Leaves'; if ($script:playSprites.Count -ne 18) { throw 'Eighteen leaves are required.' } }
      4 { Save-PrototypeScene 'preview-leaves'; Start-Nest; if (($script:birdRuntime.StateUntil-(Get-Date)).TotalSeconds -gt 5.1) { throw 'Nest duration exceeds five seconds.' } }
      5 {
        if ($bird.Source -ne $script:paletteFrames[$script:companionSettings.Palette][2]) { throw 'Nesting bird is still flapping.' }
        if ([System.Windows.Controls.Panel]::GetZIndex($bird) -le [System.Windows.Controls.Panel]::GetZIndex($nest)) { throw 'Bird is behind the nest.' }
        Save-PrototypeScene 'preview-nesting'; Show-State 'sleeping' 'Z'; $script:birdRuntime.StateUntil=(Get-Date).AddSeconds(15)
      }
      6 {
        if ($script:branchRoutine.Kind -ne 'sleep' -or $bird.Width -ne $script:companionSettings.PetSize -or $nest.Visibility -ne 'Visible') { throw 'Animated sleep, size, or nest is incorrect.' }
        if ($script:zzz.Visibility -ne 'Visible') { throw 'Animated ZZZ is missing.' }
        Save-PrototypeScene 'preview-sleeping'; Show-State 'idle' '*'; $script:birdRuntime.StateUntil=[datetime]::MaxValue
        $nest.Visibility='Collapsed'; Start-CursorVisit ($window.Width/2) ($window.Height/2)
        $p=New-Object OverlayNative+POINT; [OverlayNative]::GetCursorPos([ref]$p) | Out-Null
        Set-Position $bird ([Math]::Max(0,[Math]::Min($window.Width-$bird.Width,$p.X-$left-$bird.Width/2))) ([Math]::Max(0,[Math]::Min($window.Height-$bird.Height,$p.Y-$top-$bird.Height/2)))
        $script:testEndStep=11
      }
      7 { if ($script:cursorVisit) { throw 'Cursor was not reached.' }; Save-PrototypeScene 'preview-cursor-follow'; Start-Waterfall; $script:bath.Stage='splash'; $script:bath.Born=$script:desktopContext.Clock.ElapsedMilliseconds }
      8 { if ($script:bathActor.Visibility -ne 'Visible') { throw 'Bathing animation is missing.' }; Save-PrototypeScene 'preview-waterfall'; $script:bath.Born=$script:desktopContext.Clock.ElapsedMilliseconds-30100 }
      9 { if ($script:bath -or $bird.Opacity -ne 1) { throw 'Bath did not restore the bird.' }; Start-Waterfall; $script:bath.Mirror=-1; $script:bath.Stage='splash'; $script:bath.Born=$script:desktopContext.Clock.ElapsedMilliseconds }
      10 { if ($script:bathActor.RenderTransform.ScaleX -ne -1) { throw 'Bath mirroring failed.' }; Save-PrototypeScene 'preview-waterfall-mirrored'; $script:bath.Born=$script:desktopContext.Clock.ElapsedMilliseconds-30100 }
    }
    if ($script:testStep -eq $script:testEndStep) {
        if ($trayMenu.ImageScalingSize.Width -ne 16) { throw 'Compact tray menu is missing.' }
        if (@($trayMenu.Items | Where-Object Text -eq 'Visit cursor').Count -ne 0 -or @($trayMenu.Items | Where-Object Text -eq 'Bye bye').Count -ne 1) { throw 'Menu labels are incorrect.' }
        if ($effects.Visibility -ne 'Collapsed' -or $speech.Visibility -ne 'Collapsed') { throw 'Unwanted speech or mood signs are visible.' }
        [Console]::WriteLine(('PASS (size {0}): single three-second effects; lavender; nine butterflies; eighteen leaves; nest; closed-eye sleep and ZZZ; cursor following; animated bath and restoration; compact menu.' -f $script:companionSettings.PetSize))
        $sender.Stop(); $window.Close()
    }
    $script:testStep++
  }); $script:interactionTestTimer.Start()
}
