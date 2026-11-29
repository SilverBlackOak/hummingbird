# A single controller owns a flower encounter; probability is rolled once, not each frame.
$script:flowerBee=$null
$script:beeFrames=@()
function Test-BeeAppearanceRoll([int]$roll){return $roll -ge 0 -and $roll -lt 40}
function Test-BirdBeeWinRoll([int]$roll){return $roll -ge 0 -and $roll -lt 50}

function Initialize-FlowerBee {
  $sheet=[Windows.Media.Imaging.BitmapImage]::new([Uri](Join-Path $script:root 'assets/Hummingbird_v9-bumblebee.png'))
  # The middle row contains seven complete wing poses; first/last partial entrance poses are excluded.
  $edges=@(24,250,456,664,874,1080,1286,1448)
  $script:beeFrames=@(foreach($i in 0..6){
    $w=$edges[$i+1]-$edges[$i];$h=236
    $crop=[Windows.Media.Imaging.CroppedBitmap]::new($sheet,[Windows.Int32Rect]::new($edges[$i],390,$w,$h))
    $bitmap=[Windows.Media.Imaging.FormatConvertedBitmap]::new($crop,[Windows.Media.PixelFormats]::Bgra32,$null,0)
    $bytes=New-Object byte[] ($w*$h*4);$bitmap.CopyPixels($bytes,$w*4,0)
    $bounds=[PetPixels]::Bounds($bytes,$w,$h)
    # Anchor on the yellow body, not on wings which change the silhouette in every frame.
    $sumX=0.0;$sumY=0.0;$count=0
    for($p=0;$p -lt $bytes.Length;$p+=4){if($bytes[$p+3] -gt 230 -and $bytes[$p+2] -gt 150 -and $bytes[$p+1] -gt 70 -and $bytes[$p+1] -lt 220 -and $bytes[$p] -lt 80){$sumX+=($p/4)%$w;$sumY+=[Math]::Floor(($p/4)/$w);$count++}}
    if($count -eq 0){throw 'Bumblebee body landmark is missing.'}
    $source=[Windows.Media.Imaging.BitmapSource]::Create($w,$h,96,96,[Windows.Media.PixelFormats]::Bgra32,$null,$bytes,$w*4)
    $visual=[Windows.Media.DrawingVisual]::new();$dc=$visual.RenderOpen()
    $scale=.50;$dc.DrawImage($source,[Windows.Rect]::new(64-$sumX/$count*$scale,78-$sumY/$count*$scale,$w*$scale,$h*$scale));$dc.Close()
    $frame=[Windows.Media.Imaging.RenderTargetBitmap]::new(128,128,96,96,[Windows.Media.PixelFormats]::Pbgra32);$frame.Render($visual);$frame.Freeze();$frame
  })
}
function Get-FlowerBeePoint([string]$source){
  if($source -eq 'garden'){
    $garden=$script:growingGarden;if(-not $garden -or $garden.Index -ge 3){return $null}
    $points=@(@(.30,.39),@(.51,.53),@(.82,.49));$p=$points[$garden.Index]
    return ,@(($garden.X+$garden.Size*$p[0]),($garden.Y+$garden.Size*$p[1]))
  }
  if(-not $script:gift){return $null}
  return ,@(($script:gift.X+$script:gift.Element.Width*.5),($script:gift.Y+$script:gift.Element.Height*.25))
}
function Stop-FlowerBee {
  $bee=$script:flowerBee;$script:flowerBee=$null
  if($bee){Cancel-ItemDragFor $bee.Element;foreach($element in @($bee.Element,$bee.Cues,$bee.Pollen)){$canvas.Children.Remove($element)}}
  $bird.Opacity=1
}
function Set-FlowerBeePhase([string]$phase,[long]$elapsed){
  $bee=$script:flowerBee;$bee.Stage=$phase;$bee.Born=$elapsed
  $prefix=if($bee.Source -eq 'garden'){'garden-bee-'}else{'bee-'}
  Show-State ($prefix+$phase) ''; $script:birdRuntime.StateUntil=[datetime]::MaxValue
}
function Start-FlowerBee([string]$source,[int]$appearanceRoll=-1,[int]$winnerRoll=-1,[int]$edge=-1){
  if($script:flowerBee -or $script:restMode -or $script:spiderActive -or $web.Visibility -eq 'Visible'){return $false}
  if($appearanceRoll -lt 0){if($SmokeTest){return $false};$appearanceRoll=$script:desktopContext.Random.Next(100)}
  if(-not (Test-BeeAppearanceRoll $appearanceRoll)){return $false}
  $point=Get-FlowerBeePoint $source;if(-not $point){return $false}
  if($winnerRoll -lt 0){$winnerRoll=$script:desktopContext.Random.Next(100)}
  $size=$bird.Width*.60;$spawn=New-EdgeFlight $size $edge
  $element=New-PetImage $script:beeFrames[0] $size $size
  $element.RenderTransformOrigin=[Windows.Point]::new(.5,.5);$element.RenderTransform=[Windows.Media.ScaleTransform]::new(1,1)
  $canvas.Children.Add($element) | Out-Null;[Windows.Controls.Panel]::SetZIndex($element,15);Set-Position $element $spawn.X $spawn.Y
  $cues=[Windows.Controls.Canvas]::new();$cues.IsHitTestVisible=$false;$cues.Visibility='Collapsed'
  # Orange agitation marks and blue sweat drops echo the supplied chase references.
  foreach($i in 0..2){$bolt=[Windows.Shapes.Polyline]::new();$bolt.Stroke=[Windows.Media.Brushes]::OrangeRed;$bolt.StrokeThickness=2;$bolt.Points=[Windows.Media.PointCollection]::new();foreach($p in @(@(5,0),@(0,6),@(5,6),@(1,12))){$bolt.Points.Add([Windows.Point]::new($p[0],$p[1]))};Set-Position $bolt ($i*10) (-$i*3);$cues.Children.Add($bolt) | Out-Null}
  $pollen=[Windows.Controls.Canvas]::new();$pollen.IsHitTestVisible=$false;$pollen.Visibility='Collapsed'
  foreach($i in 0..7){$dot=[Windows.Shapes.Ellipse]::new();$dot.Width=3;$dot.Height=3;$dot.Fill=[Windows.Media.Brushes]::Gold;$pollen.Children.Add($dot) | Out-Null}
  foreach($layer in @($cues,$pollen)){$canvas.Children.Add($layer) | Out-Null;[Windows.Controls.Panel]::SetZIndex($layer,16)}
  $elapsed=$script:desktopContext.Clock.ElapsedMilliseconds
  $escape=Get-SafeFlightTarget ($point[0]+$(if($point[0] -lt $window.Width/2){340}else{-340})) ($point[1]-180)
  $script:flowerBee=[pscustomobject]@{Source=$source;Owner=$(if($source -eq 'garden'){$script:growingGarden}else{$script:gift});Stage='enter';Born=$elapsed;LastTick=$elapsed;BirdWins=(Test-BirdBeeWinRoll $winnerRoll);Element=$element;Cues=$cues;Pollen=$pollen;Size=$size;X=$spawn.X;Y=$spawn.Y;Edge=$spawn.Edge;FlowerX=$point[0];FlowerY=$point[1];AwayX=$escape[0];AwayY=$escape[1];ExitX=$spawn.X;ExitY=$spawn.Y;Pollinated=$false}
  Register-DraggableItem $script:flowerBee 'Bumblebee'
  $script:cursorVisit=$null;$script:nectarBorn=$null;$nest.Visibility='Collapsed'
  Set-FlowerBeePhase 'enter' $elapsed;return $true
}
function Move-FlowerBee([double]$x,[double]$y,[double]$dt,[double]$speed=340){
  $bee=$script:flowerBee;$dx=$x-$bee.X;$dy=$y-$bee.Y;$distance=[Math]::Sqrt($dx*$dx+$dy*$dy)
  if($distance -gt .01){$step=[Math]::Min($distance,$speed*$dt);$bee.X+=$dx/$distance*$step;$bee.Y+=$dy/$distance*$step;if([Math]::Abs($dx) -gt .1){$bee.Element.RenderTransform.ScaleX=$(if($dx -lt 0){-1}else{1})}}
  Set-Position $bee.Element $bee.X $bee.Y;return $distance
}
function Get-ChaseFollowerPoint([double]$x,[double]$y,[double]$size,[double]$dx,[double]$dy,[double]$followerSize,[double]$gap){
  $length=[Math]::Sqrt($dx*$dx+$dy*$dy)
  if($length -lt .01){$dx=1;$dy=0;$length=1}
  return ,@(($x+$size*.5-$dx/$length*$gap-$followerSize*.5),($y+$size*.5-$dy/$length*$gap-$followerSize*.5))
}
function Complete-FlowerBee {
  $bee=$script:flowerBee;$source=$bee.Source;$won=$bee.BirdWins
  Stop-FlowerBee
  if($source -eq 'garden' -and $script:growingGarden){
    $garden=$script:growingGarden
    if(-not $won){$garden.History.Add(4000);$garden.Completed++;$garden.Index++}
    if($garden.Index -ge 3){$garden.Stage='done';$garden.VisitBorn=$script:desktopContext.Clock.ElapsedMilliseconds;Show-State 'garden-finished' '';Choose-RoamTarget}
    else{$garden.Stage='flying';Show-State 'garden-flying' ''}
  }elseif($script:gift){
    if($won){Show-State 'gift' ''; $script:birdRuntime.HoverUntil=[datetime]::MinValue}
    else{$canvas.Children.Remove($script:gift.Element);$script:gift=$null;Show-State 'idle' '';Choose-RoamTarget}
  }else{Show-State 'idle' '';Choose-RoamTarget}
  $script:birdRuntime.StateUntil=[datetime]::MaxValue
}
function Update-FlowerBee([double]$dt,[long]$elapsed){
  $bee=$script:flowerBee;if(-not $bee){return}
  $currentOwner=if($bee.Source -eq 'garden'){$script:growingGarden}else{$script:gift}
  if(-not [object]::ReferenceEquals($bee.Owner,$currentOwner) -or $script:birdRuntime.State -notmatch '^(garden-)?bee-'){Stop-FlowerBee;return}
  $bee.Element.Width=$bird.Width*.60;$bee.Element.Height=$bee.Element.Width;$bee.Size=$bee.Element.Width
  $bee.Element.Source=$script:beeFrames[[int][Math]::Floor($elapsed/55)%$script:beeFrames.Count]
  if((Test-MenuPause) -or $bird.IsMouseCaptured -or $script:birdRuntime.Dragging -or (Test-ItemHeld $bee.Element)){
    $bee.Born+=[Math]::Max(0,$elapsed-$bee.LastTick);$bee.LastTick=$elapsed
    if(Test-ItemHeld $bee.Element){Set-Position $bee.Cues ([Windows.Controls.Canvas]::GetLeft($bee.Element)+$bee.Size*.6) ([Windows.Controls.Canvas]::GetTop($bee.Element)+$bee.Size*.03);$bee.Pollen.Visibility='Collapsed'}
    return
  }
  $bee.LastTick=$elapsed;$age=$elapsed-$bee.Born
  $fx=$bee.FlowerX;$fy=$bee.FlowerY;$beeTarget=Get-ScreenPoint ($fx-$bee.Size*.76) ($fy-$bee.Size*.6) $bee.Size $bee.Size
  $waiting=Get-SafeFlightTarget ($fx-$bird.Width*1.25) ($fy-$bird.Height*.44)
  $bee.Cues.Visibility=if($bee.Stage -in @('annoyed','bee-chase')){'Visible'}else{'Collapsed'}
  Set-Position $bee.Cues ($bee.X+$bee.Size*.6) ($bee.Y+$bee.Size*.03)
  switch($bee.Stage){
    'enter' {
      $distance=Move-FlowerBee $beeTarget[0] $beeTarget[1] $dt
      Move-BirdToward $waiting[0] $waiting[1] $dt
      $birdDistance=[Math]::Abs([Windows.Controls.Canvas]::GetLeft($bird)-$waiting[0])+[Math]::Abs([Windows.Controls.Canvas]::GetTop($bird)-$waiting[1])
      if($distance -lt 8 -and $birdDistance -lt 8){Set-FlowerBeePhase 'wait' $elapsed}
    }
    'wait' {Move-FlowerBee $beeTarget[0] ($beeTarget[1]+[Math]::Sin($age/120.0)*1.2) $dt | Out-Null;if($age -ge 1500){Set-FlowerBeePhase $(if($bee.BirdWins){'bird-chase'}else{'annoyed'}) $elapsed}}
    'annoyed' {if($age -ge 650){Set-FlowerBeePhase 'bee-chase' $elapsed}}
    'bird-chase' {
      Move-FlowerBee $bee.ExitX $bee.ExitY $dt 400 | Out-Null
      # Follow behind the actual escape vector on every side, including vertical entry/exit.
      $follow=Get-ChaseFollowerPoint $bee.X $bee.Y $bee.Size ($bee.ExitX-$bee.X) ($bee.ExitY-$bee.Y) $bird.Width ($bird.Width*.70)
      $target=Get-SafeFlightTarget $follow[0] $follow[1];Move-BirdToward $target[0] $target[1] $dt
      $bee.Element.Opacity=[Math]::Min(1,[Math]::Max(0,(2600-$age)/450.0))
      if($age -ge 2600){Complete-FlowerBee}
    }
    'bee-chase' {
      Move-BirdToward $bee.AwayX $bee.AwayY $dt
      $bx=[Windows.Controls.Canvas]::GetLeft($bird);$by=[Windows.Controls.Canvas]::GetTop($bird)
      $follow=Get-ChaseFollowerPoint $bx $by $bird.Width ($bee.AwayX-$waiting[0]) ($bee.AwayY-$waiting[1]) $bee.Size ($bird.Width*.70)
      Move-FlowerBee $follow[0] $follow[1] $dt 420 | Out-Null
      $bird.Opacity=.45+.55*[Math]::Abs([Math]::Cos($age*[Math]::PI/400))
      if($age -ge 2600){$bird.Opacity=1;Set-FlowerBeePhase 'return' $elapsed}
    }
    'return' {if((Move-FlowerBee $beeTarget[0] $beeTarget[1] $dt 450) -lt 8){Set-FlowerBeePhase 'pollinate' $elapsed}}
    'pollinate' {
      Move-FlowerBee ($beeTarget[0]+[Math]::Sin($age/350.0)*4) ($beeTarget[1]+[Math]::Sin($age/180.0)*2) $dt | Out-Null
      $bee.Pollen.Visibility='Visible';Set-Position $bee.Pollen $fx $fy
      foreach($i in 0..7){$phase=(($age+$i*97)%900)/900.0;$dot=$bee.Pollen.Children[$i];Set-Position $dot ([Math]::Cos($i*2.399)*18*$phase) (-20*$phase);$dot.Opacity=1-$phase}
      if($age -ge 4000){$bee.Pollinated=$true;$bee.Pollen.Visibility='Collapsed';Set-FlowerBeePhase 'leave' $elapsed}
    }
    'leave' {Move-FlowerBee $bee.ExitX $bee.ExitY $dt 450 | Out-Null;$bee.Element.Opacity=[Math]::Min(1,[Math]::Max(0,(1800-$age)/500.0));if($age -ge 1800){Complete-FlowerBee}}
  }
}

function Test-FlowerBee {
  Assert-Refinement (@(0..99 | Where-Object {Test-BeeAppearanceRoll $_}).Count -eq 40) 'Bee chance is not forty percent.'
  Assert-Refinement (@(0..99 | Where-Object {Test-BirdBeeWinRoll $_}).Count -eq 50) 'Bee competition is not fifty/fifty.'
  Assert-Refinement ($script:beeFrames.Count -eq 7 -and $script:beeFrames[0] -ne $script:beeFrames[1]) 'Bee wings are not animated.'
  foreach($vector in @(@(1,0),@(-1,0),@(0,1),@(0,-1))){
    $follow=Get-ChaseFollowerPoint 300 300 60 $vector[0] $vector[1] 120 84
    $dot=($follow[0]+60-330)*$vector[0]+($follow[1]+60-330)*$vector[1]
    Assert-Refinement ($dot -lt 0) 'Chasing actor is ahead of the fleeing actor.'
  }
  $savedVisits=$script:flowerVisits
  foreach($edge in 0..3){
    Give-Flower 'Red rose';Assert-Refinement (-not (Start-FlowerBee 'gift' 40 0 $edge)) 'Ineligible bee appeared.'
    Assert-Refinement (Start-FlowerBee 'gift' 0 0 $edge) 'Eligible bee did not appear.'
    Assert-Refinement ($script:flowerBee.Edge -eq $edge -and $script:flowerBee.BirdWins) 'Random-side entrance or winning roll failed.'
    Assert-Refinement (-not (Start-FlowerBee 'gift' 0 0)) 'Duplicate bees appeared for one event.'
    $bee=$script:flowerBee;Set-FlowerBeePhase 'wait' $bee.Born
    Update-FlowerBee .015 ($bee.Born+1499);Assert-Refinement ($bee.Stage -eq 'wait') 'The bird did not wait.'
    $script:menuPauseUntil=(Get-Date).AddSeconds(3);$born=$bee.Born;Update-FlowerBee .015 ($bee.LastTick+1000)
    Assert-Refinement ($bee.Born -ge $born+1000) 'Menu pause did not suspend the bee encounter.'
    $script:menuPauseUntil=[datetime]::MinValue
    Update-FlowerBee .015 ($bee.Born+1500);Assert-Refinement ($bee.Stage -eq 'bird-chase') 'Bird chase did not start.'
    Update-FlowerBee .015 ($bee.Born+2600);Assert-Refinement (-not $script:flowerBee -and $script:birdRuntime.State -eq 'gift') 'Winning bird did not return to nectar.'
    $target=Get-NectarTarget;$script:birdRuntime.TargetX=$target[0];$script:birdRuntime.TargetY=$target[1];Begin-NectarVisit;Update-NectarVisit ($script:nectarBorn+5000)
    Assert-Refinement (-not $script:gift) 'Winning bird failed to drink nectar.'
  }
  Give-Flower 'Pink roses';Start-FlowerBee 'gift' 0 50 0 | Out-Null;$bee=$script:flowerBee
  Set-FlowerBeePhase 'wait' $bee.Born;Update-FlowerBee .015 ($bee.Born+1500);Assert-Refinement ($bee.Stage -eq 'annoyed') 'Annoyed bee animation was skipped.'
  Update-FlowerBee .015 ($bee.Born+650);Update-FlowerBee .015 ($bee.Born+200)
  Assert-Refinement ($bee.Stage -eq 'bee-chase' -and $bee.Cues.Visibility -eq 'Visible' -and $bird.Opacity -lt .5) 'Annoyed bee did not scare the bird.'
  Save-PrototypeScene 'Hummingbird_v9-bee-chase-preview'
  Update-FlowerBee .015 ($bee.Born+2600);Assert-Refinement ($bee.Stage -eq 'return' -and $bird.Opacity -eq 1) 'Bee did not return after scaring the bird.'
  Set-FlowerBeePhase 'pollinate' $script:desktopContext.Clock.ElapsedMilliseconds;Update-FlowerBee .015 ($bee.Born+3999)
  Assert-Refinement ($bee.Stage -eq 'pollinate' -and $bee.Pollen.Visibility -eq 'Visible') 'Pollination ended too early.'
  Update-FlowerBee .015 ($bee.Born+4000);Assert-Refinement ($bee.Pollinated -and $bee.Stage -eq 'leave') 'Bee did not pollinate the flower.'
  Update-FlowerBee .015 ($bee.Born+1800);Assert-Refinement (-not $script:flowerBee -and -not $script:gift) 'Bee-owned flower cleanup failed.'
  foreach($winner in @(0,50)){
    Start-GrowingGarden;$garden=$script:growingGarden;$garden.Born-=4800
    Start-FlowerBee 'garden' 0 $winner 2 | Out-Null;$garden.BeeChecked=$true
    Update-GrowingGarden .05 $script:desktopContext.Clock.ElapsedMilliseconds
    Assert-Refinement ($script:growingGarden -eq $garden -and $garden.Stage -eq 'growing') 'Garden and bee controllers competed for movement.'
    Complete-FlowerBee
    Assert-Refinement ($garden.Index -eq $(if($winner -eq 0){0}else{1}) -and $garden.Stage -eq 'flying') 'Garden flower ownership did not resume correctly.'
    Stop-GrowingGarden
  }
  Give-Flower 'Red rose';Start-FlowerBee 'gift' 0 0 3 | Out-Null;Start-Rest
  Assert-Refinement (-not $script:flowerBee -and $script:restMode) 'Rest did not cancel the bee.'
  Wake-Pet;$script:flowerVisits=$savedVisits
  [Console]::WriteLine('PASS: forty-percent bee arrival, four sides, animated wings, waiting, fair chase outcomes, nectar return, scared flashing, pollination, garden ownership, pause and Rest cleanup.')
}

function Save-FlowerBeeDetail([string]$name){
  $bee=$script:flowerBee;$bx=[Windows.Controls.Canvas]::GetLeft($bird);$by=[Windows.Controls.Canvas]::GetTop($bird)
  $x=[Math]::Min($bx,$bee.X)-40;$y=[Math]::Min($by,$bee.Y)-50
  $x1=[Math]::Max($bx+$bird.Width,$bee.X+$bee.Size)+60;$y1=[Math]::Max($by+$bird.Height,$bee.Y+$bee.Size)+100
  if($script:gift){$x=[Math]::Min($x,$script:gift.X-20);$y=[Math]::Min($y,$script:gift.Y-20);$x1=[Math]::Max($x1,$script:gift.X+$script:gift.Element.Width+20);$y1=[Math]::Max($y1,$script:gift.Y+$script:gift.Element.Height+20)}
  $width=$x1-$x;$height=$y1-$y
  $window.UpdateLayout();$brush=[Windows.Media.VisualBrush]::new($canvas);$brush.ViewboxUnits='Absolute';$brush.Viewbox=[Windows.Rect]::new($x,$y,$width,$height)
  $visual=[Windows.Media.DrawingVisual]::new();$dc=$visual.RenderOpen();$rect=[Windows.Rect]::new(0,0,$width*2,$height*2)
  $dc.DrawRectangle([Windows.Media.Brushes]::WhiteSmoke,$null,$rect);$dc.DrawRectangle($brush,$null,$rect);$dc.Close()
  $bitmap=[Windows.Media.Imaging.RenderTargetBitmap]::new([int]($width*2),[int]($height*2),96,96,[Windows.Media.PixelFormats]::Pbgra32);$bitmap.Render($visual)
  $encoder=[Windows.Media.Imaging.PngBitmapEncoder]::new();$encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bitmap));$stream=[IO.File]::Create((Join-Path $script:root ($name+'.png')));$encoder.Save($stream);$stream.Dispose()
}
function Begin-LiveBeeScenario([int]$winner){
  Set-FlightMode 'Active';$script:menuPauseUntil=[datetime]::MinValue
  $safe=Get-SafeFlightTarget ($window.Width*.45) ($window.Height*.4);Set-Position $bird $safe[0] $safe[1]
  Give-Flower 'Red rose'
  $script:gift.X=$safe[0]+$bird.Width*.8;$script:gift.Y=$safe[1]+$bird.Height*.44-$script:gift.Element.Height*.25
  Set-Position $script:gift.Element $script:gift.X $script:gift.Y
  Start-FlowerBee 'gift' 0 $winner $(if($winner -eq 0){2}else{3}) | Out-Null
  $script:beeLiveBorn=$script:desktopContext.Clock.ElapsedMilliseconds;$script:beeLiveSeen=@{}
}
function Start-FlowerBeeLiveTest {
  $script:beeLiveWinner=0;$script:beeLiveVisits=$script:flowerVisits;Begin-LiveBeeScenario 0
  $script:beeLiveTimer=[Windows.Threading.DispatcherTimer]::new();$script:beeLiveTimer.Interval=[TimeSpan]::FromMilliseconds(75)
  $script:beeLiveTimer.Add_Tick({param($sender,$args)
    $elapsed=$script:desktopContext.Clock.ElapsedMilliseconds
    Assert-Refinement ($elapsed-$script:beeLiveBorn -lt 35000) 'Live bee encounter did not complete.'
    $bee=$script:flowerBee
    if($bee){
      Assert-Refinement (Test-ScreenCoverage ([Windows.Controls.Canvas]::GetLeft($bird)) ([Windows.Controls.Canvas]::GetTop($bird)) $bird.Width $bird.Height) 'Bee chase sent the bird outside connected screens.'
      if($bee.Stage -in @('wait','bird-chase','bee-chase','pollinate') -and -not $script:beeLiveSeen.ContainsKey($bee.Stage) -and $elapsed-$bee.Born -ge 400){
        $script:beeLiveSeen[$bee.Stage]=$true;Save-FlowerBeeDetail ('Hummingbird_v9-'+$bee.Stage+'-detail')
      }
      return
    }
    if($script:beeLiveWinner -eq 0){
      if($script:gift){return}
      Assert-Refinement ($script:flowerVisits -eq $script:beeLiveVisits+1 -and $script:beeLiveSeen.ContainsKey('wait') -and $script:beeLiveSeen.ContainsKey('bird-chase')) 'Live winning bird did not chase and complete its nectar visit.'
      $script:beeLiveWinner=50;Begin-LiveBeeScenario 50;return
    }
    Assert-Refinement (-not $script:gift -and $script:beeLiveSeen.ContainsKey('bee-chase') -and $script:beeLiveSeen.ContainsKey('pollinate') -and $bird.Opacity -eq 1) 'Live bee did not scare, return, pollinate and leave.'
    [Console]::WriteLine('PASS: real-timer entrance, waiting, bird chase and five-second nectar return; annoyed bee chase, return, four-second pollination, departure; screen containment throughout both encounters.')
    $sender.Stop();Start-GrowingGardenTest
  });$script:beeLiveTimer.Start()
}
