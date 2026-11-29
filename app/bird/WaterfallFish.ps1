$script:jumpingFish=[Collections.Generic.List[object]]::new()
$script:fishEscape=$null
function Initialize-WaterfallFish {
  $sheet=(Read-CompanionGif 'icy-waterfall-v5.png' $true)[0]
  $script:waterFrames=@(foreach($i in 0..7){$frame=[Windows.Media.Imaging.CroppedBitmap]::new($sheet,[Windows.Int32Rect]::new(438,$i*209+10,65,168));$frame.Freeze();$frame})
  # Keep a non-rendered sentinel for regression checks; no pool artwork is loaded or added to the scene.
  $script:waterPool=[Windows.Controls.Image]::new();$script:waterPool.Visibility='Collapsed'
  # Airborne washing sheds falling droplets, never a hovering pool of water.
  $script:bathDrips=[Windows.Controls.Canvas]::new();$script:bathDrips.IsHitTestVisible=$false;$script:bathDrips.Visibility='Collapsed'
  foreach($i in 0..11){$drop=[Windows.Shapes.Rectangle]::new();$drop.Fill=if($i%2){[Windows.Media.Brushes]::LightCyan}else{[Windows.Media.Brushes]::DeepSkyBlue};$script:bathDrips.Children.Add($drop) | Out-Null}
  $canvas.Children.Add($script:bathDrips) | Out-Null;[Windows.Controls.Panel]::SetZIndex($script:bathDrips,14)
  [Windows.Media.RenderOptions]::SetBitmapScalingMode($waterfall,[Windows.Media.BitmapScalingMode]::NearestNeighbor)
  $fishSheet=[Windows.Media.Imaging.BitmapImage]::new([Uri](Join-Path $script:root 'assets/jumping-trout-v5.png'))
  $script:fishFrames=@(foreach($i in 0..3){$crop=[Windows.Media.Imaging.CroppedBitmap]::new($fishSheet,[Windows.Int32Rect]::new($i*543,0,543,724)); Normalize-PetSprite $crop})
}

function Clear-WaterfallFish {
  foreach($fish in $script:jumpingFish){Cancel-ItemDragFor $fish.Element;$canvas.Children.Remove($fish.Element)}; $script:jumpingFish.Clear()
  if($script:waterPool){$script:waterPool.Visibility='Collapsed'}
  if($script:bathDrips){$script:bathDrips.Visibility='Collapsed'}
}

function Update-BathDrips([long]$elapsed){
  $bath=$script:bath;$script:waterPool.Visibility='Collapsed'
  if(-not $bath -or $bath.Stage -ne 'splash'){$script:bathDrips.Visibility='Collapsed';return}
  $script:bathDrips.Visibility='Visible'
  Set-Position $script:bathDrips ($bath.ActorX+$bird.Width*.5) ($bath.Y+$bird.Height*.63)
  foreach($i in 0..11){
    $drop=$script:bathDrips.Children[$i];$phase=(($elapsed-$bath.Born+$i*83)%1100)/1100.0
    $drop.Width=[Math]::Max(1,$bird.Width*.012);$drop.Height=$bird.Height*(.023+.035*$phase)
    # Gravity accelerates the vertical fall; restrained lateral spread starts directly beneath the bird.
    Set-Position $drop (($i%5-2)*$bird.Width*.035*(1+$phase)) ($bird.Height*(.015+.90*$phase*$phase))
    $drop.Opacity=(1-$phase)*.85
  }
}

function Reset-BathFishEvents([bool]$allowRandom=(-not $SmokeTest)) {
  Clear-WaterfallFish
  $count=if($allowRandom){$script:desktopContext.Random.Next(3)}else{0}
  $script:bath | Add-Member -NotePropertyName FishLimit -NotePropertyValue $count -Force
  $script:bath | Add-Member -NotePropertyName FishSpawned -NotePropertyValue 0 -Force
  $script:bath | Add-Member -NotePropertyName FishTimes -NotePropertyValue @((1800+$script:desktopContext.Random.Next(1800)),(5800+$script:desktopContext.Random.Next(1700))) -Force
  $script:bath | Add-Member -NotePropertyName FishOrigins -NotePropertyValue ([Collections.Generic.List[double]]::new()) -Force
  # One roll per waterfall, never a repeated per-frame or per-fish probability.
  $script:bath | Add-Member -NotePropertyName ScareAllowed -NotePropertyValue (Test-FishScareRoll ($script:desktopContext.Random.Next(100))) -Force
}

function Test-FishScareRoll([int]$roll){return $roll -ge 0 -and $roll -lt 30}
function Get-FishJumpPoint($fish,[double]$t){
  $radius=$bird.Width*.85
  return ,@(($fish.X+$fish.Side*$radius*(1-[Math]::Cos([Math]::PI*$t))),($fish.Y-$radius*[Math]::Sin([Math]::PI*$t)+$bird.Height*.35*$t))
}

function Start-WaterfallFishJump([long]$elapsed) {
  $bath=$script:bath
  if(-not $bath -or $bath.Stage -ne 'splash' -or $bath.FishSpawned -ge $bath.FishLimit -or $bath.FishSpawned -ge 2){return $false}
  $size=$bird.Width*.60
  $near=$script:desktopContext.Random.Next(100) -lt 40
  $y=if($near){$bath.Y+$bird.Height*.9}else{$bath.WaterY+$script:desktopContext.Random.NextDouble()*[Math]::Max(1,$waterfall.Height-$size)}
  $y=[Math]::Max($bath.WaterY+$size,[Math]::Min($bath.WaterY+$waterfall.Height-$size,$y))
  if($bath.FishOrigins.Count){
    $previous=$bath.FishOrigins[$bath.FishOrigins.Count-1]
    $minimum=$bath.WaterY+$size; $maximum=$bath.WaterY+$waterfall.Height-$size
    $gap=[Math]::Min($size*1.5,($maximum-$minimum)*.4)
    for($attempt=0;$attempt -lt 30 -and [Math]::Abs($y-$previous) -lt $gap;$attempt++){$y=$minimum+$script:desktopContext.Random.NextDouble()*($maximum-$minimum)}
    if([Math]::Abs($y-$previous) -lt $gap){$y=if($previous- $minimum -gt $maximum-$previous){$minimum}else{$maximum}}
  }
  $x=$bath.WaterX+$waterfall.Width*.5-$size*.5
  $element=New-PetImage $script:fishFrames[0] $size $size; $element.RenderTransformOrigin=[Windows.Point]::new(.5,.5)
  $side=-$bath.Mirror; $element.RenderTransform=[Windows.Media.ScaleTransform]::new($side,1)
  $canvas.Children.Add($element) | Out-Null; [Windows.Controls.Panel]::SetZIndex($element,15)
  $actor=[pscustomobject]@{Element=$element;Born=$elapsed;X=$x;Y=$y;Side=$side;Size=$size}
  $script:jumpingFish.Add($actor);Register-DraggableItem $actor 'Fish'
  Set-Position $element $x $y; $bath.FishOrigins.Add($y); $bath.FishSpawned++; return $true
}

function Test-FishProximity([double]$x,[double]$y,[double]$size) {
  $bx=[Windows.Controls.Canvas]::GetLeft($bird)+$bird.Width*.5; $by=[Windows.Controls.Canvas]::GetTop($bird)+$bird.Height*.52
  $dx=$x+$size*.5-$bx; $dy=$y+$size*.5-$by
  return ($dx*$dx+$dy*$dy) -le [Math]::Pow($bird.Width*.30+$size*.25,2)
}

function Start-FishEscape {
  if(-not $script:bath){return}
  $bath=$script:bath; $bx=[Windows.Controls.Canvas]::GetLeft($bird); $by=[Windows.Controls.Canvas]::GetTop($bird)
  $target=Get-SafeFlightTarget ($bx-$bath.Mirror*[Math]::Max(320,$bird.Width*3)) ($by-$bird.Height*.5)
  $script:fishEscape=[pscustomobject]@{Born=$script:desktopContext.Clock.ElapsedMilliseconds;X=$target[0];Y=$target[1]}
  $script:bath=$null; Clear-WaterfallFish; $waterfall.Visibility='Collapsed'; $script:bathActor.Visibility='Collapsed'; $script:splashLayer.Visibility='Collapsed'
  $bird.Opacity=1; $script:cursorVisit=$null
  Show-State 'fish-scared' ''; $script:birdRuntime.StateUntil=[datetime]::MaxValue; $script:birdRuntime.HoverUntil=[datetime]::MinValue
}

function Update-WaterfallFish([double]$dt,[long]$elapsed) {
  if($script:fishEscape){
    if($script:birdRuntime.State -ne 'fish-scared'){$script:fishEscape=$null;$bird.Opacity=1;return}
    if(Test-MenuPause){return}
    $escape=$script:fishEscape; $age=$elapsed-$escape.Born
    $bird.Opacity=.35+.65*[Math]::Abs([Math]::Cos($age*[Math]::PI/500))
    Move-BirdToward $escape.X $escape.Y $dt
    if($age -ge 2500){$script:fishEscape=$null;$bird.Opacity=1;Show-State 'idle' '';Choose-RoamTarget}
    return
  }
  $bath=$script:bath
  if(-not $bath -or $script:birdRuntime.State -ne 'washing'){Clear-WaterfallFish;return}
  Update-BathDrips $elapsed
  if(Test-MenuPause){return}
  if($bath.Stage -eq 'splash' -and $bath.FishSpawned -lt $bath.FishLimit -and $elapsed-$bath.Born -ge $bath.FishTimes[$bath.FishSpawned]){Start-WaterfallFishJump $elapsed | Out-Null}
  foreach($fish in @($script:jumpingFish.ToArray())){
    if(Test-ItemHeld $fish.Element){$fish.Element.Source=$script:fishFrames[[int][Math]::Floor(($elapsed-$fish.AnimationBorn)/100)%$script:fishFrames.Count];continue}
    $t=($elapsed-$fish.Born)/1800.0
    if($t -ge 1){$canvas.Children.Remove($fish.Element);$script:jumpingFish.Remove($fish) | Out-Null;continue}
    $jump=Get-FishJumpPoint $fish $t; $x=$jump[0];$y=$jump[1]
    $point=Get-ScreenPoint $x $y $fish.Size $fish.Size; $x=$point[0];$y=$point[1]
    $fish.Element.Source=$script:fishFrames[[Math]::Min(3,[int][Math]::Floor($t*4))]
    Set-Position $fish.Element $x $y
    if(-not (Test-FishHeld) -and $bath.Stage -eq 'splash' -and $bath.ScareAllowed -and (Test-FishProximity $x $y $fish.Size)){Start-FishEscape;break}
  }
}

function Test-WaterfallFish {
  $script:birdRuntime.State='idle'; Begin-Bath
  Assert-Refinement ([Math]::Abs($waterfall.Width-$bird.Width*.95*.7) -lt .01 -and $script:waterFrames.Count -eq 8) 'Waterfall width or animation failed.'
  foreach($side in @(-1,1)){
    $script:bath.Mirror=$side; $script:bath.Stage='splash'; $script:bath.FishLimit=2; $script:bath.FishSpawned=0
    Assert-Refinement (Start-WaterfallFishJump $script:desktopContext.Clock.ElapsedMilliseconds) 'First fish failed.'
    Assert-Refinement (Start-WaterfallFishJump $script:desktopContext.Clock.ElapsedMilliseconds) 'Second fish failed.'
    Assert-Refinement (-not (Start-WaterfallFishJump $script:desktopContext.Clock.ElapsedMilliseconds)) 'More than two fish spawned.'
    Assert-Refinement ($script:jumpingFish[0].Side -eq -$side) 'Fish jumped toward the outside edge.'
    Assert-Refinement ([Math]::Abs($script:jumpingFish[0].Y-$script:jumpingFish[1].Y) -gt $bird.Height*.3) 'Fish reused the same launch location.'
    $a=Get-FishJumpPoint $script:jumpingFish[0] 0; $b=Get-FishJumpPoint $script:jumpingFish[0] .5; $c=Get-FishJumpPoint $script:jumpingFish[0] 1
    Assert-Refinement ([Math]::Abs($c[0]-$a[0]) -gt [Math]::Abs($b[0]-$a[0]) -and $c[1] -gt $a[1] -and $b[1] -lt $a[1]) 'Fish does not complete a forward descending semicircle.'
    Clear-WaterfallFish
  }
  $bx=[Windows.Controls.Canvas]::GetLeft($bird);$by=[Windows.Controls.Canvas]::GetTop($bird)
  Assert-Refinement (Test-FishProximity ($bx+$bird.Width*.25) ($by+$bird.Height*.27) ($bird.Width*.5)) 'Nearby fish did not scare the bird.'
  Assert-Refinement (-not (Test-FishProximity ($bx+600) ($by+600) 60)) 'Distant fish scared the bird.'
  $script:bath.FishLimit=1; $script:bath.FishSpawned=0
  $elapsed=$script:desktopContext.Clock.ElapsedMilliseconds
  Update-BathDrips ($script:bath.Born+100)
  $firstY=[Windows.Controls.Canvas]::GetTop($script:bathDrips.Children[0])
  Update-BathDrips ($script:bath.Born+500)
  Assert-Refinement ($script:waterPool.Visibility -eq 'Collapsed' -and $script:bathDrips.Visibility -eq 'Visible' -and $script:bathDrips.Children.Count -eq 12 -and [Windows.Controls.Canvas]::GetTop($script:bathDrips.Children[0]) -gt $firstY) 'Washing must drip downward with no puddle.'
  Assert-Refinement ($null -eq $script:waterPool.Source -and -not $canvas.Children.Contains($script:waterPool)) 'Puddle artwork is still present in the scene.'
  Start-WaterfallFishJump ($elapsed-450) | Out-Null
  $fish=$script:jumpingFish[0];$jump=Get-FishJumpPoint $fish .25
  $fish.X+=$bx+$bird.Width*.5-$fish.Size*.5-$jump[0]
  $fish.Y+=$by+$bird.Height*.52-$fish.Size*.5-$jump[1]
  $script:bath.ScareAllowed=$false
  Update-WaterfallFish .015 $elapsed
  Assert-Refinement ($script:birdRuntime.State -eq 'washing') 'Ineligible fish scared the bird.'
  Assert-Refinement (@(0..99 | Where-Object {Test-FishScareRoll $_}).Count -eq 30) 'Scare probability is not thirty percent.'
  $script:bath.ScareAllowed=$true
  Update-WaterfallFish .015 $elapsed
  Assert-Refinement ($script:birdRuntime.State -eq 'fish-scared' -and -not $script:bath -and $waterfall.Visibility -eq 'Collapsed' -and $script:bathActor.Visibility -eq 'Collapsed') 'Fish escape cleanup failed.'
  Assert-Refinement ($script:bathDrips.Visibility -eq 'Collapsed' -and $script:waterPool.Visibility -eq 'Collapsed') 'Water drips leaked after the waterfall disappeared.'
  Update-WaterfallFish .015 ($script:fishEscape.Born+250)
  Assert-Refinement ($bird.Opacity -lt .5) 'Scared bird does not flash.'
  Update-WaterfallFish .015 ($script:fishEscape.Born+2500)
  Assert-Refinement ($bird.Opacity -eq 1 -and -not $script:fishEscape) 'Flashing did not stop.'
  [Console]::WriteLine('PASS: narrower eight-frame waterfall, at most two fish, both jump directions, proximity detection, scared flashing escape and cleanup.')
}
