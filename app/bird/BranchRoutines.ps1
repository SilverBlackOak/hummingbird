# Full-body poses share one neutral sprite and a fixed foot anchor; tails are never perch-clipped.
$script:branchRoutine=$null
$script:restBag=[Collections.Generic.List[string]]::new()
$script:branchPoses=@{}
$script:nectarFlapCache=@{}
$script:nextQuietRoutine=(Get-Date).AddSeconds(90)
$script:restMode=$false
$script:perchBlendCache=@{}
function Read-PerchedAtlas([string]$file,[int]$columns,[int]$rows,[string]$palette){
  $sheet=[Windows.Media.Imaging.BitmapImage]::new([Uri](Join-Path $script:root ('assets/'+$file)))
  $headWidth=switch($file){'shake-dry-v6.png'{75.0};'branch-sleep-v7.png'{65.0};'branch-preen-v7.png'{65.0};'branch-sun-v7.png'{65.0}}
  $w=[int][Math]::Floor($sheet.PixelWidth/$columns);$h=[int][Math]::Floor($sheet.PixelHeight/$rows)
  $cells=@(foreach($row in 0..($rows-1)){foreach($column in 0..($columns-1)){
    $cy=$row*$h;$ch=$h
    if($file -eq 'branch-preen-v7.png'){$edges=@(0,315,560,808,1086);$cy=$edges[$row];$ch=$edges[$row+1]-$cy}
    $crop=[Windows.Media.Imaging.CroppedBitmap]::new($sheet,[Windows.Int32Rect]::new($column*$w,$cy,$w,$ch))
    $bitmap=[Windows.Media.Imaging.FormatConvertedBitmap]::new($crop,[Windows.Media.PixelFormats]::Bgra32,$null,0)
    $pixels=New-Object byte[] ($w*$ch*4);$bitmap.CopyPixels($pixels,$w*4,0);[PetPixels]::ClearChecker($pixels)
    $anchor=[PetPixels]::PerchLandmarks($pixels,$w,$ch,$headWidth);[PetPixels]::RemovePerch($pixels,$w,$ch,$anchor[0],$anchor[1],$anchor[2])
    [pscustomobject]@{Pixels=$pixels;Anchor=$anchor;Height=$ch}
  }})
  # A head is a better scale landmark than the differently painted red bibs.
  $scale=$script:perchHeadSize/$cells[0].Anchor[2]
  $script:atlasMetrics[$file]=[pscustomobject]@{Scale=$scale;BodySize=$cells[0].Anchor[2]*$scale;Radius=0;Foot=$cells[0].Anchor[1];Center=$cells[0].Anchor[0]}
  return ,@(foreach($cell in $cells){
    [PetPixels]::Palette($cell.Pixels,$palette)
    $source=[Windows.Media.Imaging.BitmapSource]::Create($w,$cell.Height,96,96,[Windows.Media.PixelFormats]::Bgra32,$null,$cell.Pixels,$w*4)
    $visual=[Windows.Media.DrawingVisual]::new();$dc=$visual.RenderOpen()
    if($file -eq 'branch-sleep-v7.png'){$dc.PushTransform([Windows.Media.MatrixTransform]::new(-1,0,0,1,256,0))}
    $dc.DrawImage($source,[Windows.Rect]::new(128-$cell.Anchor[0]*$scale,178-$cell.Anchor[1]*$scale,$w*$scale,$cell.Height*$scale))
    if($file -eq 'branch-sleep-v7.png'){$dc.Pop()};$dc.Close()
    $frame=[Windows.Media.Imaging.RenderTargetBitmap]::new(256,256,96,96,[Windows.Media.PixelFormats]::Pbgra32);$frame.Render($visual);$frame.Freeze();$frame
  })
}
function Initialize-BranchRoutines {
  foreach($paletteName in @('Ruby-throated',"Anna's",'Rufous','Violet-crowned','Black-chinned')){
    $all=Read-UnifiedPerchAtlas $paletteName
    # One literal neutral sprite is shared by Rest and every animation endpoint.
    foreach($index in @(8,15,16,23,24,31)){$all[$index]=$all[0]}
    $script:branchPoses[$paletteName]=@{
      neutral=$all[0]
      dry=@($all[24],$all[24],$all[25],$all[25],$all[26],$all[26],$all[27],$all[28],$all[29],$all[29],$all[30],$all[30],$all[31],$all[31],$all[31])
      sleep=@($all[0],$all[1],$all[3],$all[4],$all[5],$all[6],$all[6],$all[6],$all[6],$all[5],$all[3],$all[0])
      preen=(Read-GroomingAtlas $paletteName $all[0])
      sunbathe=@($all[16],$all[17],$all[18],$all[19],$all[20],$all[20],$all[20],$all[21],$all[21],$all[22],$all[23],$all[23])
    }
  }
  $script:restSprite=$script:branchPoses[$script:companionSettings.Palette].neutral
  $script:sleepSprite=$script:branchPoses[$script:companionSettings.Palette].sleep[7]
}
function Read-GroomingAtlas([string]$palette,$neutral){
  $file='Hummingbird_v9-grooming.png';$sheet=[Windows.Media.Imaging.BitmapImage]::new([Uri](Join-Path $script:root ('assets/'+$file)))
  $cells=@(foreach($row in 0..3){foreach($column in 0..4){
    # Wide wing/tail grooming poses extend into transparent gutters beyond their nominal columns.
    $x0=[Math]::Max(0,[int][Math]::Round($column*$sheet.PixelWidth/5.0)-96);$x1=[Math]::Min($sheet.PixelWidth,[int][Math]::Round(($column+1)*$sheet.PixelWidth/5.0)+96)
    $y0=[int][Math]::Round($row*$sheet.PixelHeight/4.0);$y1=[int][Math]::Round(($row+1)*$sheet.PixelHeight/4.0);$w=$x1-$x0;$h=$y1-$y0
    $crop=[Windows.Media.Imaging.CroppedBitmap]::new($sheet,[Windows.Int32Rect]::new($x0,$y0,$w,$h))
    $source=[Windows.Media.Imaging.FormatConvertedBitmap]::new($crop,[Windows.Media.PixelFormats]::Bgra32,$null,0)
    $pixels=New-Object byte[] ($w*$h*4);$source.CopyPixels($pixels,$w*4,0);[PetPixels]::KeepSpriteComponent($pixels,$w,$h);$bounds=[PetPixels]::Bounds($pixels,$w,$h)
    try{$feet=[PetPixels]::SpriteFeet($pixels,$w,$h);$lastGroomFeet=$feet}catch{
      # In the curled tail-groom pose the tail covers the feet; retain the prior foot baseline.
      if(-not $lastGroomFeet){throw "Grooming foot anchor missing in the neutral cell: $_"};$feet=$lastGroomFeet
    };$body=[PetPixels]::Body($pixels,$w,$h)
    [pscustomobject]@{Pixels=$pixels;Feet=$feet;Body=$body;Width=$w;Height=$h}
  }})
  $scale=20.5/$cells[0].Body[2];$script:atlasMetrics[$file]=[pscustomobject]@{Scale=$scale;BodySize=20.5;Foot=178;Center=128}
  $frames=@(foreach($cell in $cells){
    [PetPixels]::Palette($cell.Pixels,$palette)
    $source=[Windows.Media.Imaging.BitmapSource]::Create($cell.Width,$cell.Height,96,96,[Windows.Media.PixelFormats]::Bgra32,$null,$cell.Pixels,$cell.Width*4)
    $visual=[Windows.Media.DrawingVisual]::new();$dc=$visual.RenderOpen()
    $dc.DrawImage($source,[Windows.Rect]::new(128-$cell.Feet[0]*$scale,178-$cell.Feet[1]*$scale,$cell.Width*$scale,$cell.Height*$scale));$dc.Close()
    $frame=[Windows.Media.Imaging.RenderTargetBitmap]::new(256,256,96,96,[Windows.Media.PixelFormats]::Pbgra32);$frame.Render($visual);$frame.Freeze();$frame
  })
  # Enter/leave with the literal existing neutral model; no static/animated redesign.
  $frames[0]=$neutral;$frames[$frames.Count-1]=$neutral;return ,$frames
}
function Read-UnifiedPerchAtlas([string]$palette){
  $file='Hummingbird_v8-perch-atlas-wide.png';$sheet=[Windows.Media.Imaging.BitmapImage]::new([Uri](Join-Path $script:root ('assets/'+$file)))
  $cells=@(foreach($row in 0..3){foreach($column in 0..7){
    $x0=[Math]::Max(0,[int][Math]::Round($column*$sheet.PixelWidth/8.0)-16);$y0=[int][Math]::Round($row*$sheet.PixelHeight/4.0)
    $x1=[Math]::Min($sheet.PixelWidth,[int][Math]::Round(($column+1)*$sheet.PixelWidth/8.0)+16);$y1=[int][Math]::Round(($row+1)*$sheet.PixelHeight/4.0)
    $w=$x1-$x0;$h=$y1-$y0
    $crop=[Windows.Media.Imaging.CroppedBitmap]::new($sheet,[Windows.Int32Rect]::new($x0,$y0,$w,$h))
    $source=[Windows.Media.Imaging.FormatConvertedBitmap]::new($crop,[Windows.Media.PixelFormats]::Bgra32,$null,0)
    $pixels=New-Object byte[] ($w*$h*4);$source.CopyPixels($pixels,$w*4,0)
    # Expand horizontal gutters for spread wings; discard only neighboring cells' fragments.
    $bounds=[PetPixels]::Bounds($pixels,$w,$h)
    $feet=[PetPixels]::SpriteFeet($pixels,$w,$h);$body=[PetPixels]::Body($pixels,$w,$h)
    [pscustomobject]@{Pixels=$pixels;Feet=$feet;Body=$body;Width=$w;Height=$h;Bounds=$bounds}
  }})
  $metric=$cells[0].Body[2];$scale=20.5/$metric
  $script:atlasMetrics[$file]=[pscustomobject]@{Scale=$scale;BodySize=$metric*$scale;Foot=178;Center=128}
  return ,@(foreach($cell in $cells){
    [PetPixels]::Palette($cell.Pixels,$palette)
    $source=[Windows.Media.Imaging.BitmapSource]::Create($cell.Width,$cell.Height,96,96,[Windows.Media.PixelFormats]::Bgra32,$null,$cell.Pixels,$cell.Width*4)
    $visual=[Windows.Media.DrawingVisual]::new();$dc=$visual.RenderOpen()
    # Translate complete cells by their feet; never trim below the perch line.
    $dc.DrawImage($source,[Windows.Rect]::new(128-$cell.Feet[0]*$scale,178-$cell.Feet[1]*$scale,$cell.Width*$scale,$cell.Height*$scale));$dc.Close()
    $frame=[Windows.Media.Imaging.RenderTargetBitmap]::new(256,256,96,96,[Windows.Media.PixelFormats]::Pbgra32);$frame.Render($visual);$frame.Freeze();$frame
  })
}
function Get-NextRestRoutine {
  if($script:restBag.Count -eq 0){
    $order=@('sleep','sunbathe','preen') | Sort-Object {$script:desktopContext.Random.Next()}
    foreach($kind in $order){$script:restBag.Add($kind)}
  }
  $kind=$script:restBag[0]; $script:restBag.RemoveAt(0); return $kind
}
function Stop-BranchRoutine {
  $script:branchRoutine=$null
  if($script:branch){$script:branch.Visibility='Collapsed'}
  if($script:dryDrops){$script:dryDrops.Visibility='Collapsed'}
  if($script:zzz){$script:zzz.Visibility='Collapsed'}
}
function Start-BranchRoutine([string]$kind,[string]$mode='awake') {
  Stop-BranchRoutine
  $script:restMode=$mode -eq 'rest'
  $script:branchRoutine=[pscustomobject]@{Kind=$kind;Mode=$mode;Born=$script:desktopContext.Clock.ElapsedMilliseconds;Waking=$false;ResumeRest=$false;Location='branch';Pending=$null;GroomAfter=$false;Duration=$(if($kind -eq 'dry'){5000}elseif($kind -eq 'sleep'){15000}elseif($kind -eq 'neutral'){2000}else{8500})}
  $script:birdRuntime.State=if($mode -eq 'rest'){'resting'}elseif($mode -eq 'nap'){'sleeping'}elseif($kind -eq 'dry'){'drying'}else{'perch-action'}
  $script:birdRuntime.StateUntil=[datetime]::MaxValue; $script:cursorVisit=$null; $bird.Opacity=1
  $script:branchLastTick=$script:desktopContext.Clock.ElapsedMilliseconds
  Place-RestBranch; $nest.Visibility='Collapsed'
}
function Start-AnimatedNap([string]$location='random',[string]$groom='random'){
  if($script:restMode){return}
  Start-BranchRoutine 'sleep' 'nap'
  if($location -eq 'random'){$location=if(-not $SmokeTest -and $script:desktopContext.Random.Next(2)){'branch'}else{'nest'}}
  $script:branchRoutine.Location=$location
  if($location -eq 'nest'){
    if($groom -eq 'random'){$groom=if($SmokeTest -or $script:desktopContext.Random.Next(2) -eq 0){'none'}elseif($script:desktopContext.Random.Next(2) -eq 0){'before'}else{'after'}}
    if($groom -eq 'before'){$script:branchRoutine.Kind='preen';$script:branchRoutine.Duration=8500;$script:branchRoutine.Pending='sleep'}
    elseif($groom -eq 'after'){$script:branchRoutine.GroomAfter=$true}
    $script:branch.Visibility='Collapsed';Place-SleepingBird
  }
}
function Get-SmoothPerchPose($frames,[double]$position,[string]$kind){
  $index=[int][Math]::Floor($position);$next=[Math]::Min($frames.Count-1,$index+1);$step=[int][Math]::Floor(($position-$index)*6)
  if($step -eq 0 -or $index -eq $next){return $frames[$index]}
  $key=$script:companionSettings.Palette+':'+$kind+':'+$index+':'+$step
  if(-not $script:perchBlendCache.ContainsKey($key)){
    # Blend premultiplied pixels directly: ordinary overlay cross-fades dim opaque body pixels.
    $a=New-Object byte[] (256*256*4);$b=New-Object byte[] (256*256*4)
    $frames[$index].CopyPixels($a,1024,0);$frames[$next].CopyPixels($b,1024,0)
    $pixels=[PetPixels]::Blend($a,$b,$step/6.0)
    $frame=[Windows.Media.Imaging.BitmapSource]::Create(256,256,96,96,[Windows.Media.PixelFormats]::Pbgra32,$null,$pixels,1024);$frame.Freeze();$script:perchBlendCache[$key]=$frame
  };return $script:perchBlendCache[$key]
}
function Get-BranchRoutinePose([long]$elapsed=$script:desktopContext.Clock.ElapsedMilliseconds) {
  $routine=$script:branchRoutine; $age=[Math]::Max(0,$elapsed-$routine.Born)
  $poses=$script:branchPoses[$script:companionSettings.Palette]
  switch($routine.Kind){
    'neutral' {return $poses.preen[0]}
    'sleep' {$position=if($routine.Waking){[Math]::Min(11,8+$age/240.0)}else{[Math]::Min(7,$age/260.0)};return Get-SmoothPerchPose $poses.sleep $position 'sleep'}
    'dry' {
      $position=if($age -lt 900){[Math]::Min(4,$age/180.0)}elseif($age -lt 3900){5+(($age-900)%500)/125.0}else{10+[Math]::Min(4,($age-3900)/220.0)}
      return Get-SmoothPerchPose $poses.dry $position 'dry'
    }
    'sunbathe' {if($age -lt 2000){return $poses.preen[0]};return Get-SmoothPerchPose $poses.sunbathe ([Math]::Min(11,($age-2000)/550.0)) 'sunbathe'}
    default {if($age -lt 2000){return $poses.preen[0]};return Get-SmoothPerchPose $poses.preen ([Math]::Min($poses.preen.Count-1,($age-2000)*($poses.preen.Count-1)/6200.0)) 'preen'}
  }
}
function Update-BranchRoutines([long]$elapsed) {
  $routine=$script:branchRoutine
  if($routine){
    if($script:birdRuntime.State -notin @('resting','sleeping','drying','perch-action')){Stop-BranchRoutine;return}
    if((Test-MenuPause) -or $bird.IsMouseCaptured -or $script:birdRuntime.Dragging){$routine.Born+=[Math]::Max(0,$elapsed-$script:branchLastTick);$script:branchLastTick=$elapsed;Place-RestBranch;if($routine.Location -eq 'nest'){$script:branch.Visibility='Collapsed';Place-SleepingBird};return}
    # Nap callers may request a five/15-second sleep. Grooming must not consume that sleep interval.
    if($routine.Mode -eq 'nap' -and $routine.Pending -eq 'sleep' -and $script:birdRuntime.StateUntil -ne [datetime]::MaxValue){$routine.Pending='sleep:'+([Math]::Max(1000,($script:birdRuntime.StateUntil-(Get-Date)).TotalMilliseconds));$script:birdRuntime.StateUntil=[datetime]::MaxValue}
    if($routine.Mode -eq 'nap' -and $routine.Kind -eq 'sleep' -and (Get-Date) -gt $script:birdRuntime.StateUntil){$routine.Waking=$true;$routine.Born=$elapsed;$script:birdRuntime.StateUntil=[datetime]::MaxValue}
    $script:branchLastTick=$elapsed
    if($routine.Kind -eq 'dry'){Update-DryingDrops ($elapsed-$routine.Born)}
    if($routine.Waking -and $elapsed-$routine.Born -ge 960){
      if($routine.Mode -eq 'nap'){
        if($routine.GroomAfter){Start-BranchRoutine 'preen' 'nap';$script:branchRoutine.Location='nest';$script:branchRoutine.Pending='finish';$script:branch.Visibility='Collapsed';Place-SleepingBird}
        else{Stop-BranchRoutine;$nest.Visibility='Collapsed';Show-State 'idle' '';Choose-RoamTarget}
      }
      elseif($routine.ResumeRest){Start-BranchRoutine 'neutral' 'rest'}else{Wake-Pet};return
    }
    if(-not $routine.Waking -and $elapsed-$routine.Born -ge $routine.Duration){
      if($routine.Mode -eq 'rest'){
        if($routine.Kind -eq 'sleep'){$routine.Waking=$true;$routine.ResumeRest=$true;$routine.Born=$elapsed}
        elseif($routine.Kind -eq 'neutral'){Start-BranchRoutine (Get-NextRestRoutine) 'rest'}else{Start-BranchRoutine 'neutral' 'rest'}
      }elseif($routine.Mode -eq 'nap'){
        if($routine.Kind -eq 'preen'){
          if($routine.Pending -like 'sleep*'){
            $duration=if($routine.Pending -like 'sleep:*'){[double]$routine.Pending.Substring(6)}else{15000}
            Start-BranchRoutine 'sleep' 'nap';$script:branchRoutine.Location='nest';$script:branchRoutine.Duration=$duration;$script:branch.Visibility='Collapsed';Place-SleepingBird
          }else{Stop-BranchRoutine;$nest.Visibility='Collapsed';Show-State 'idle' '';Choose-RoamTarget}
        }else{$routine.Waking=$true;$routine.Born=$elapsed}
      }else{Stop-BranchRoutine;Show-State 'idle' '';Choose-RoamTarget;$script:nextQuietRoutine=(Get-Date).AddSeconds(60+$script:desktopContext.Random.Next(90))}
    }
    return
  }
  if(-not $SmokeTest -and (Get-Date) -ge $script:nextQuietRoutine -and $script:birdRuntime.State -eq 'idle' -and -not $script:spiderActive -and -not $script:gift -and -not $script:bath -and -not $script:cursorVisit -and $script:foodItems.Count -eq 0 -and $script:playSprites.Count -eq 0 -and -not $bird.IsMouseCaptured -and -not (Test-MenuPause)){
    Start-BranchRoutine $(if($script:desktopContext.Random.Next(2)){'sunbathe'}else{'preen'})
  }
}
function Update-DryingDrops([double]$age){
  if(-not $script:dryDrops){
    $script:dryDrops=[Windows.Controls.Canvas]::new();$script:dryDrops.IsHitTestVisible=$false
    foreach($i in 0..23){$drop=[Windows.Shapes.Ellipse]::new();$drop.Fill=if($i%2){[Windows.Media.Brushes]::LightCyan}else{[Windows.Media.Brushes]::DeepSkyBlue};$script:dryDrops.Children.Add($drop) | Out-Null}
    $canvas.Children.Add($script:dryDrops) | Out-Null;[Windows.Controls.Panel]::SetZIndex($script:dryDrops,16)
  }
  $script:dryDrops.Visibility=if($age -ge 900 -and $age -lt 4200){'Visible'}else{'Collapsed'}
  Set-Position $script:dryDrops ([Windows.Controls.Canvas]::GetLeft($bird)) ([Windows.Controls.Canvas]::GetTop($bird))
  foreach($i in 0..23){
    $drop=$script:dryDrops.Children[$i];$phase=(($age+$i*61)%650)/650.0;$angle=$i*2.39996
    $radius=$bird.Width*(.15+$phase*.55);$drop.Width=$bird.Width*.018;$drop.Height=$bird.Height*.03
    Set-Position $drop ($bird.Width*.5+[Math]::Cos($angle)*$radius) ($bird.Height*.48+[Math]::Sin($angle)*$radius+$bird.Height*.22*$phase*$phase)
    $drop.Opacity=1-$phase
  }
}
function Get-NectarFlappingPose([int]$frameIndex) {
  $wing=$frameIndex%8; $tongue=[int][Math]::Floor(($script:desktopContext.Clock.ElapsedMilliseconds-$script:nectarBorn)/90)%4
  $key=$script:companionSettings.Palette+':'+$wing+':'+$tongue
  if(-not $script:nectarFlapCache.ContainsKey($key)){
    $visual=[Windows.Media.DrawingVisual]::new();$dc=$visual.RenderOpen()
    $dc.DrawImage($script:directionFrames[$script:companionSettings.Palette].Right[$wing],[Windows.Rect]::new(0,0,256,256))
    if($tongue -in @(1,2)){
      $source=[Windows.Media.Imaging.FormatConvertedBitmap]::new($script:directionFrames[$script:companionSettings.Palette].Right[$wing],[Windows.Media.PixelFormats]::Bgra32,$null,0)
      $pixels=New-Object byte[] (256*256*4);$source.CopyPixels($pixels,1024,0);$tip=[PetPixels]::Beak($pixels,256,256)
      $pen=[Windows.Media.Pen]::new([Windows.Media.Brushes]::HotPink,2)
      $dc.DrawLine($pen,[Windows.Point]::new($tip[0]-2,$tip[1]),[Windows.Point]::new($tip[0]+6*$tongue,$tip[1]))
    }
    $dc.Close();$frame=[Windows.Media.Imaging.RenderTargetBitmap]::new(256,256,96,96,[Windows.Media.PixelFormats]::Pbgra32);$frame.Render($visual);$frame.Freeze();$script:nectarFlapCache[$key]=$frame
  }
  return $script:nectarFlapCache[$key]
}
function Test-BranchRoutines {
  $blend=[PetPixels]::Blend([byte[]]@(80,120,140,255),[byte[]]@(120,100,140,255),.5)
  Assert-Refinement ($blend[0] -eq 100 -and $blend[3] -eq 255) 'Smooth pose interpolation fades the opaque body.'
  Assert-Refinement ([Math]::Abs($script:atlasMetrics['Hummingbird_v8-perch-atlas-wide.png'].BodySize-20.5) -lt .1) 'Unified perch calibration differs from flight.'
  foreach($paletteName in $script:branchPoses.Keys){
    $poses=$script:branchPoses[$paletteName]
    foreach($kind in @('dry','sleep','preen','sunbathe')){
      Assert-Refinement ([object]::ReferenceEquals($poses.neutral,$poses[$kind][0])) 'Static and animated neutral sprites differ.'
      foreach($pose in $poses[$kind]){
        $source=[Windows.Media.Imaging.FormatConvertedBitmap]::new($pose,[Windows.Media.PixelFormats]::Bgra32,$null,0)
        $bytes=New-Object byte[] (256*256*4);$source.CopyPixels($bytes,1024,0);$bounds=[PetPixels]::VisibleBounds($bytes,256,256)
        Assert-Refinement ($bounds[3] -ge 191 -and $bounds[3] -lt 250 -and $bounds[0] -gt 2 -and $bounds[2] -lt 253) "Missing tail or clipped silhouette in $paletteName $kind."
      }
    }
    Assert-Refinement ([object]::ReferenceEquals($poses.neutral,$poses.preen[$poses.preen.Count-1]) -and [object]::ReferenceEquals($poses.neutral,$poses.sunbathe[11]) -and [object]::ReferenceEquals($poses.neutral,$poses.dry[14]) -and [object]::ReferenceEquals($poses.neutral,$poses.sleep[11])) 'Animation endpoints do not use the static model.'
  }
  Start-BranchRoutine 'neutral' 'rest';$sharedBranch=$script:branch;$branchX=[Windows.Controls.Canvas]::GetLeft($sharedBranch);$branchY=[Windows.Controls.Canvas]::GetTop($sharedBranch)
  Start-BranchRoutine 'preen' 'awake'
  Assert-Refinement ([object]::ReferenceEquals($sharedBranch,$script:branch) -and [Windows.Controls.Canvas]::GetLeft($script:branch) -eq $branchX -and [Windows.Controls.Canvas]::GetTop($script:branch) -eq $branchY) 'Rest and Awake use different branches.'
  $script:restBag.Clear();$order=@(Get-NextRestRoutine;Get-NextRestRoutine;Get-NextRestRoutine)
  Assert-Refinement (@($order | Select-Object -Unique).Count -eq 3) 'Rest does not cycle through all three activities.'
  foreach($kind in @('sleep','sunbathe','preen','dry')){
    Start-BranchRoutine $kind 'rest';$first=Get-BranchRoutinePose;$script:branchRoutine.Born-=2700;$second=Get-BranchRoutinePose
    Assert-Refinement ($first -ne $second -and $second.PixelWidth -eq 256) "Animated $kind pose failed."
  }
  Start-BranchRoutine 'sleep' 'rest';Wake-Pet
  Assert-Refinement ($script:branchRoutine.Waking -and $script:birdRuntime.State -eq 'resting') 'Reverse wake did not start.'
  Update-BranchRoutines ($script:branchRoutine.Born+960)
  Assert-Refinement ($script:birdRuntime.State -eq 'idle' -and -not $script:branchRoutine) 'Reverse wake did not finish.'
  Start-BranchRoutine 'sleep' 'rest';Update-BranchRoutines ($script:branchRoutine.Born+15000)
  Assert-Refinement ($script:branchRoutine.Waking -and $script:branchRoutine.ResumeRest) 'Rest sleep skipped its reverse transition.'
  Update-BranchRoutines ($script:branchRoutine.Born+960)
  Assert-Refinement ($script:birdRuntime.State -eq 'resting' -and -not $script:branchRoutine.Waking) 'Rest cycle was interrupted by natural waking.'
  Start-BranchRoutine 'dry';$born=$script:branchRoutine.Born;Update-BranchRoutines ($born+4999)
  Assert-Refinement ($script:birdRuntime.State -eq 'drying') 'Drying stopped before five seconds.'
  Update-DryingDrops 1500
  Assert-Refinement ($script:dryDrops.Visibility -eq 'Visible' -and $script:dryDrops.Children.Count -eq 24) 'Shake droplets are missing.'
  Update-BranchRoutines ($born+5000)
  Assert-Refinement ($script:birdRuntime.State -eq 'idle') 'Drying did not finish at five seconds.'
  foreach($kind in @('preen','sunbathe')){
    Start-BranchRoutine $kind 'rest';$first=Get-BranchRoutinePose;$branchX=[Windows.Controls.Canvas]::GetLeft($script:branch);$branchY=[Windows.Controls.Canvas]::GetTop($script:branch)
    Assert-Refinement ((Get-BranchRoutinePose ($script:branchRoutine.Born+1999)) -eq $first) 'Neutral perch did not last two seconds.'
    $script:branchRoutine.Born-=2900;Update-BirdPose 0
    Assert-Refinement ([Windows.Controls.Canvas]::GetLeft($script:branch) -eq $branchX -and [Windows.Controls.Canvas]::GetTop($script:branch) -eq $branchY) 'Animated branch moved.'
  }
  Begin-PetDrag;Assert-Refinement ($script:restMode -and $script:birdRuntime.State -eq 'resting' -and $script:branch.Visibility -eq 'Visible') 'Dragging woke Rest.'
  $release=[Windows.Input.MouseButtonEventArgs]::new([Windows.Input.Mouse]::PrimaryDevice,0,[Windows.Input.MouseButton]::Left);$release.RoutedEvent=[Windows.UIElement]::MouseLeftButtonUpEvent;$bird.RaiseEvent($release);Update-RestMenus
  Assert-Refinement ($script:restMode -and $script:birdRuntime.State -eq 'resting' -and -not $script:birdRuntime.Dragging) 'Releasing a Rest drag woke the bird.'
  Assert-Refinement ($script:wakeItem.Visibility -eq 'Visible') 'Rest drag removed Wake up.'
  Wake-Pet
  foreach($location in @('branch','nest')){
    Start-AnimatedNap $location;$first=Get-BranchRoutinePose;$script:branchRoutine.Born-=900;$second=Get-BranchRoutinePose
    Assert-Refinement ($first -ne $second -and $script:birdRuntime.State -eq 'sleeping' -and $script:branchRoutine.Location -eq $location) 'Nap animation or location failed.'
    Stop-BranchRoutine;$nest.Visibility='Collapsed';$script:birdRuntime.State='idle'
  }
  $script:nectarBorn=$script:desktopContext.Clock.ElapsedMilliseconds
  Assert-Refinement ((Get-NectarFlappingPose 0) -ne (Get-NectarFlappingPose 4)) 'Nectar wings are frozen.'
  foreach($timing in @('before','after')){
    Start-AnimatedNap 'nest' $timing
    if($timing -eq 'before'){
      Assert-Refinement ($script:branchRoutine.Kind -eq 'preen') 'Before-sleep nest grooming is missing.'
      Update-BranchRoutines ($script:branchRoutine.Born+8500)
      Assert-Refinement ($script:branchRoutine.Kind -eq 'sleep' -and $script:branchRoutine.Location -eq 'nest') 'Nest grooming did not transition into sleep.'
    }
    $script:branchRoutine.Born-=2200;Update-BirdPose 0
    Update-CompanionInteractions .015 $script:desktopContext.Clock.ElapsedMilliseconds ([Windows.Controls.Canvas]::GetLeft($bird)) ([Windows.Controls.Canvas]::GetTop($bird))
    Assert-Refinement ($script:zzz.Visibility -eq 'Visible' -and $nest.Visibility -eq 'Visible' -and $script:branch.Visibility -eq 'Collapsed') 'Nest sleep ZZZ or fixed nest failed.'
    Update-BranchRoutines ($script:branchRoutine.Born+$script:branchRoutine.Duration);Update-BranchRoutines ($script:branchRoutine.Born+960)
    if($timing -eq 'after'){
      Assert-Refinement ($script:branchRoutine.Kind -eq 'preen' -and $script:branchRoutine.Location -eq 'nest') 'After-sleep nest grooming is missing.'
      Update-BranchRoutines ($script:branchRoutine.Born+8500)
    }
    Assert-Refinement (-not $script:branchRoutine -and $nest.Visibility -eq 'Collapsed') 'Nest sleep/grooming lifecycle did not finish.'
  }
  Start-BranchRoutine 'sleep' 'rest';$script:branchRoutine.Born-=2200;Update-BirdPose 0
  Update-CompanionInteractions .015 $script:desktopContext.Clock.ElapsedMilliseconds ([Windows.Controls.Canvas]::GetLeft($bird)) ([Windows.Controls.Canvas]::GetTop($bird))
  Assert-Refinement ($script:zzz.Visibility -eq 'Visible') 'Rest sleep lacks the same side ZZZ as an Awake nap.'
  Save-PrototypeScene 'Hummingbird_v9-rest-ZZZ-preview';Wake-Pet;Update-BranchRoutines ($script:branchRoutine.Born+960)
  [Console]::WriteLine('PASS: branch sleep/reverse wake, preen, sunbathe, five-second shake dry, and flapping nectar.')
}
