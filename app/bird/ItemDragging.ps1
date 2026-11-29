# Dragging owns only the held actor's position. Its animation clock remains independent.
$script:itemDrag=$null
function Get-DraggableActors {
  foreach($actor in $script:foodItems){$actor}
  foreach($actor in $script:playSprites){$actor}
  foreach($actor in $script:jumpingFish){$actor}
  if($script:flowerBee){$script:flowerBee}
}
function Test-DraggableAlive($actor){
  if(-not $actor -or -not $canvas.Children.Contains($actor.Element)){return $false}
  foreach($current in Get-DraggableActors){if([object]::ReferenceEquals($actor,$current)){return $true}}
  return $false
}
function Test-ItemHeld($element){return $script:itemDrag -and [object]::ReferenceEquals($element,$script:itemDrag.Element)}
function Test-FishHeld {return $script:itemDrag -and $script:itemDrag.Kind -eq 'Fish'}
function Get-ItemPointerBounds($element){
  $w=$element.Width;$h=$element.Height;$ox=$w*$element.RenderTransformOrigin.X;$oy=$h*$element.RenderTransformOrigin.Y
  $bounds=$element.RenderTransform.TransformBounds([Windows.Rect]::new(-$ox,-$oy,$w,$h))
  return [Windows.Rect]::new(([Windows.Controls.Canvas]::GetLeft($element)+$ox+$bounds.X),([Windows.Controls.Canvas]::GetTop($element)+$oy+$bounds.Y),$bounds.Width,$bounds.Height)
}
function Test-ItemPointerHit([double]$x,[double]$y){
  foreach($actor in Get-DraggableActors){
    $element=$actor.Element
    if(-not $element.IsHitTestVisible -or $element.Visibility -ne 'Visible'){continue}
    $ox=$element.Width*$element.RenderTransformOrigin.X;$oy=$element.Height*$element.RenderTransformOrigin.Y
    $inverse=$element.RenderTransform.Inverse;if(-not $inverse){continue}
    $local=$inverse.Transform([Windows.Point]::new(($x-[Windows.Controls.Canvas]::GetLeft($element)-$ox),($y-[Windows.Controls.Canvas]::GetTop($element)-$oy)))
    if(([Windows.Rect]::new(0,0,$element.Width,$element.Height)).Contains([Windows.Point]::new(($local.X+$ox),($local.Y+$oy)))){return $true}
  }
  return $false
}
function Get-OverlayPointerStyle([int]$style,[bool]$interactive){
  if($interactive){return $style -band (-bnot 0x20)}
  return $style -bor 0x20
}
function Register-DraggableItem($actor,[string]$kind){
  $element=$actor.Element
  if($actor.PSObject.Properties['Born']){$actor | Add-Member NoteProperty AnimationBorn $actor.Born -Force}
  $element.Tag=[pscustomobject]@{Actor=$actor;Kind=$kind;Element=$element}
  $element.IsHitTestVisible=$true;$element.Cursor=[Windows.Input.Cursors]::Hand
  $element.Add_PreviewMouseLeftButtonDown({param($sender,$eventArgs)
    if(Begin-ItemDrag $sender.Tag ($eventArgs.GetPosition($canvas))){$eventArgs.Handled=$true}
  })
  $element.Add_MouseMove({param($sender,$eventArgs)
    if(Test-ItemHeld $sender){Move-ItemDrag ($eventArgs.GetPosition($canvas));$eventArgs.Handled=$true}
  })
  $element.Add_PreviewMouseLeftButtonUp({param($sender,$eventArgs)
    if(Test-ItemHeld $sender){End-ItemDrag;$eventArgs.Handled=$true}
  })
  $element.Add_LostMouseCapture({param($sender,$eventArgs)
    if(Test-ItemHeld $sender){End-ItemDrag}
  })
}
function Begin-ItemDrag($metadata,[Windows.Point]$point){
  if(-not (Test-DraggableAlive $metadata.Actor)){return $false}
  if($script:itemDrag){End-ItemDrag}
  $element=$metadata.Element
  if($metadata.Kind -eq 'Fish' -and $script:bath -and -not $script:bath.PSObject.Properties['AnimationBorn']){$script:bath | Add-Member NoteProperty AnimationBorn $script:bath.Born}
  $script:itemDrag=[pscustomobject]@{Actor=$metadata.Actor;Kind=$metadata.Kind;Element=$element;OffsetX=$point.X-[Windows.Controls.Canvas]::GetLeft($element);OffsetY=$point.Y-[Windows.Controls.Canvas]::GetTop($element);LastClock=$script:desktopContext.Clock.ElapsedMilliseconds;Z=[Windows.Controls.Panel]::GetZIndex($element)}
  if(-not $element.CaptureMouse()){$script:itemDrag=$null;return $false}
  [Windows.Controls.Panel]::SetZIndex($element,30);$element.Cursor=[Windows.Input.Cursors]::SizeAll
  return $true
}
function Move-ItemDrag([Windows.Point]$point){
  $drag=$script:itemDrag;if(-not $drag){return}
  $bounds=Get-ItemPointerBounds $drag.Element
  $oldX=[Windows.Controls.Canvas]::GetLeft($drag.Element);$oldY=[Windows.Controls.Canvas]::GetTop($drag.Element)
  $dx=$bounds.X-$oldX;$dy=$bounds.Y-$oldY
  $safe=Get-ScreenPoint ($point.X-$drag.OffsetX+$dx) ($point.Y-$drag.OffsetY+$dy) $bounds.Width $bounds.Height
  Set-Position $drag.Element ($safe[0]-$dx) ($safe[1]-$dy)
}
function Update-ItemDragging([long]$elapsed){
  $drag=$script:itemDrag;if(-not $drag){return}
  if(-not (Test-DraggableAlive $drag.Actor)){End-ItemDrag $false;return}
  $delta=[Math]::Max(0,$elapsed-$drag.LastClock);$drag.LastClock=$elapsed
  # The bee controller already pauses its phase using LastTick; never double-pause it.
  if($drag.Kind -ne 'Bumblebee' -and $drag.Actor.PSObject.Properties['Born']){$drag.Actor.Born+=$delta}
  if($drag.Kind -eq 'Flies'){$drag.Actor.CatchAfter+=$delta;$drag.Actor.LastEscape+=$delta}
  if($drag.Kind -eq 'Fish' -and $script:bath -and $script:bath.Stage -eq 'splash'){$script:bath.Born+=$delta}
}
function End-ItemDrag([bool]$commit=$true){
  $drag=$script:itemDrag;if(-not $drag){return}
  $releaseClock=$script:desktopContext.Clock.ElapsedMilliseconds
  Update-ItemDragClockOnRelease $drag $releaseClock
  if($commit){
    $bounds=Get-ItemPointerBounds $drag.Element;$safe=Get-ScreenPoint $bounds.X $bounds.Y $bounds.Width $bounds.Height
    Set-Position $drag.Element ([Windows.Controls.Canvas]::GetLeft($drag.Element)+$safe[0]-$bounds.X) ([Windows.Controls.Canvas]::GetTop($drag.Element)+$safe[1]-$bounds.Y)
  }
  $script:itemDrag=$null # Clear before releasing capture to prevent reentrant LostMouseCapture.
  $element=$drag.Element;$actor=$drag.Actor
  if($commit -and (Test-DraggableAlive $actor)){
    $x=[Windows.Controls.Canvas]::GetLeft($element);$y=[Windows.Controls.Canvas]::GetTop($element)
    if($drag.Kind -eq 'Fish'){
      $t=[Math]::Max(0.0,[Math]::Min(1.0,($releaseClock-$actor.Born)/1800.0))
      $old=Get-FishJumpPoint $actor $t;$actor.X+=$x-$old[0];$actor.Y+=$y-$old[1]
    }else{
      $actor.X=$x;$actor.Y=$y
      if($drag.Kind -in @('Fruit','Berries')){$actor.Landing=[Math]::Max($actor.Landing,$y)}
      if($actor.PSObject.Properties['Bounds']){
        foreach($display in $screens){$b=$display.Bounds
          if($b.Contains([Windows.Point]::new(($left+$x+$element.Width*.5),($top+$y+$element.Height*.5)))){$actor.Bounds=[Windows.Rect]::new(($b.Left-$left),($b.Top-$top),$b.Width,$b.Height);break}
        }
      }
    }
  }
  [Windows.Controls.Panel]::SetZIndex($element,$drag.Z);$element.Cursor=[Windows.Input.Cursors]::Hand
  if($element.IsMouseCaptured){$element.ReleaseMouseCapture()}
}
function Update-ItemDragClockOnRelease($drag,[long]$elapsed){
  if(Test-DraggableAlive $drag.Actor){Update-ItemDragging $elapsed}
  if($drag.Kind -eq 'Bumblebee'){
    $drag.Actor.Born+=[Math]::Max(0,$elapsed-$drag.Actor.LastTick);$drag.Actor.LastTick=$elapsed
  }
}
function Cancel-ItemDragFor($element){if(Test-ItemHeld $element){End-ItemDrag $false}}

# Exercise the same actors and routed handlers used by the running desktop app.
function Reset-ItemDragTestScene {
  End-ItemDrag $false;Stop-FlowerBee;Clear-WaterfallFish
  foreach($actor in @($script:foodItems.ToArray())+@($script:playSprites.ToArray())){$canvas.Children.Remove($actor.Element)}
  $script:foodItems.Clear();$script:playSprites.Clear()
  if($script:gift){$canvas.Children.Remove($script:gift.Element);$script:gift=$null}
  $script:bath=$null;$waterfall.Visibility='Collapsed';$script:bathActor.Visibility='Collapsed';$bird.Opacity=1
  $script:branchRoutine=$null;$script:restMode=$false;$script:branch.Visibility='Collapsed';$nest.Visibility='Collapsed'
  $script:birdRuntime.State='idle';$script:birdRuntime.StateUntil=[datetime]::MaxValue;$script:menuPauseUntil=[datetime]::MinValue;$menu.IsOpen=$false
}
function New-ItemDragTestActor([string]$kind){
  Reset-ItemDragTestScene
  switch($kind){
    'Bumblebee' {Give-Flower 'Red rose';Start-FlowerBee 'gift' 0 0 0 | Out-Null;$actor=$script:flowerBee}
    'Fish' {Begin-Bath;$script:bath.Stage='splash';$script:bath.Born=$script:desktopContext.Clock.ElapsedMilliseconds;$script:bath.FishLimit=1;$script:bath.ScareAllowed=$false;Start-WaterfallFishJump $script:desktopContext.Clock.ElapsedMilliseconds | Out-Null;$actor=$script:jumpingFish[0]}
    'Flies' {Start-FlyFeeding;$actor=$script:foodItems[0]}
    {$_ -in @('Fruit','Berries')} {Drop-Thing $kind;$actor=$script:foodItems[0]}
    default {Start-NaturePlay $kind;$actor=$script:playSprites[0]}
  }
  $safe=Get-ScreenPoint 220 220 $actor.Element.Width $actor.Element.Height
  $actor.X=$safe[0];$actor.Y=$safe[1];Set-Position $actor.Element $actor.X $actor.Y
  $canvas.UpdateLayout();return $actor
}
function Raise-ItemDragButton($element,[bool]$down){
  $eventArgs=[Windows.Input.MouseButtonEventArgs]::new([Windows.Input.Mouse]::PrimaryDevice,0,[Windows.Input.MouseButton]::Left)
  $eventArgs.RoutedEvent=if($down){[Windows.UIElement]::PreviewMouseLeftButtonDownEvent}else{[Windows.UIElement]::PreviewMouseLeftButtonUpEvent}
  $element.RaiseEvent($eventArgs);return $eventArgs.Handled
}
function Test-ItemDragging {
  foreach($kind in @('Bumblebee','Fish','Leaves','Flies','Fruit','Berries','Butterflies')){
    $actor=New-ItemDragTestActor $kind;$element=$actor.Element
    Assert-Refinement (Test-ItemPointerHit ($actor.X+$element.Width*.5) ($actor.Y+$element.Height*.5)) ('Missing item pointer bounds: '+$kind)
    Assert-Refinement (Raise-ItemDragButton $element $true) ('Missing routed press handler: '+$kind)
    Assert-Refinement ($element.IsMouseCaptured -and (Test-ItemHeld $element)) ('Item capture failed: '+$kind)
    $originalX=$actor.X;$script:itemDrag.OffsetX=10;$script:itemDrag.OffsetY=10
    Move-ItemDrag ([Windows.Point]::new(340,300));$dropX=[Windows.Controls.Canvas]::GetLeft($element);$dropY=[Windows.Controls.Canvas]::GetTop($element)
    $canvas.UpdateLayout();$hit=$canvas.InputHitTest([Windows.Point]::new(($dropX+$element.Width*.5),($dropY+$element.Height*.5)))
    Assert-Refinement ([object]::ReferenceEquals($hit,$element)) ('Native WPF hit testing misses item: '+$kind)
    Assert-Refinement ($actor.X -eq $originalX -and $dropX -ne $originalX) ('Script competed with drag position: '+$kind)
    Move-ItemDrag ([Windows.Point]::new(-100000,100000));$bounds=Get-ItemPointerBounds $element
    Assert-Refinement (Test-ScreenCoverage $bounds.X $bounds.Y $bounds.Width $bounds.Height) ('Dragged item escaped displays: '+$kind)
    Move-ItemDrag ([Windows.Point]::new(340,300));$dropX=[Windows.Controls.Canvas]::GetLeft($element);$dropY=[Windows.Controls.Canvas]::GetTop($element)
    $dropClock=$script:desktopContext.Clock.ElapsedMilliseconds;Update-ItemDragging $dropClock
    $dropT=if($kind -eq 'Fish'){($dropClock-$actor.Born)/1800.0}else{0}
    Assert-Refinement (Raise-ItemDragButton $element $false) ('Missing routed release handler: '+$kind)
    Assert-Refinement (-not $script:itemDrag -and -not $element.IsMouseCaptured) ('Capture leaked: '+$kind)
    if($kind -eq 'Fish'){$p=Get-FishJumpPoint $actor $dropT;Assert-Refinement ([Math]::Abs($p[0]-$dropX) -lt .01 -and [Math]::Abs($p[1]-$dropY) -lt .01) ('Fish arc snapped at release: '+$p[0]+','+$p[1]+' expected '+$dropX+','+$dropY+' t '+$dropT+' origin '+$actor.X+','+$actor.Y)}
    else{Assert-Refinement ($actor.X -eq $dropX -and $actor.Y -eq $dropY) ('Drop did not commit: '+$kind)}
    if($kind -in @('Flies','Butterflies')){Assert-Refinement ($actor.Bounds.Contains([Windows.Point]::new($dropX,$dropY))) 'Flight bounds were not rehomed.'}
    Assert-Refinement (Begin-ItemDrag $element.Tag ([Windows.Point]::new($dropX,$dropY))) 'Recapture failed.'
    $element.ReleaseMouseCapture();Assert-Refinement (-not $script:itemDrag) 'Lost capture leaked a drag.'
    Begin-ItemDrag $element.Tag ([Windows.Point]::new($dropX,$dropY)) | Out-Null
    $canvas.Children.Remove($element);Update-ItemDragging $script:desktopContext.Clock.ElapsedMilliseconds
    Assert-Refinement (-not $script:itemDrag -and -not $element.IsMouseCaptured) 'Removal leaked a drag.'
  }
  $actor=New-ItemDragTestActor 'Leaves';Begin-ItemDrag $actor.Element.Tag ([Windows.Point]::new($actor.X,$actor.Y)) | Out-Null
  $born=$actor.Born;$script:itemDrag.LastClock-=23000;Update-ItemDragging $script:desktopContext.Clock.ElapsedMilliseconds
  Update-CompanionInteractions .015 $script:desktopContext.Clock.ElapsedMilliseconds 0 0
  Assert-Refinement ($script:playSprites.Contains($actor) -and $actor.Born -ge $born+23000) 'Held leaf expired.'
  Start-Rest;Assert-Refinement ($script:restMode -and -not $script:itemDrag) 'Rest did not cancel item capture.'
  Reset-ItemDragTestScene
  $actor=New-ItemDragTestActor 'Butterflies';Begin-ItemDrag $actor.Element.Tag ([Windows.Point]::new($actor.X,$actor.Y)) | Out-Null
  $savedScreens=$screens;$savedLeft=$left;$savedTop=$top
  try{
    $script:left=-800.0;$script:top=-200.0
    $script:screens=@([pscustomobject]@{Bounds=[Windows.Rect]::new(-800,-200,800,600)},[pscustomobject]@{Bounds=[Windows.Rect]::new(100,100,1000,800)})
    Move-ItemDrag ([Windows.Point]::new(850,0));$bounds=Get-ItemPointerBounds $actor.Element
    Assert-Refinement (Test-ScreenCoverage $bounds.X $bounds.Y $bounds.Width $bounds.Height) 'Item drag crossed a monitor gap.'
    $script:screens=@($script:screens[0]);Move-ItemDrag ([Windows.Point]::new(1900,900));$bounds=Get-ItemPointerBounds $actor.Element
    Assert-Refinement (Test-ScreenCoverage $bounds.X $bounds.Y $bounds.Width $bounds.Height) 'Item drop escaped after display removal.'
    End-ItemDrag
  }finally{$script:screens=$savedScreens;$script:left=$savedLeft;$script:top=$savedTop;Reset-ItemDragTestScene}
  Assert-Refinement (((Get-OverlayPointerStyle 0 $false) -band 0x20) -ne 0 -and ((Get-OverlayPointerStyle 0x20 $true) -band 0x20) -eq 0) 'Desktop input routing broke click-through.'
  [Console]::WriteLine('PASS: all seven routed item drags, transformed hit bounds, screen-safe drops, fish arc rebase, capture loss, removal, held lifetime and Rest cleanup.')
}
function Save-ItemDragDetail([string]$name){
  $drag=$script:itemDrag;$x=[Windows.Controls.Canvas]::GetLeft($drag.Element);$y=[Windows.Controls.Canvas]::GetTop($drag.Element)
  $brush=[Windows.Media.VisualBrush]::new($canvas);$brush.ViewboxUnits='Absolute';$brush.Viewbox=[Windows.Rect]::new(($x-50),($y-50),200,200);$brush.Stretch='Fill'
  $visual=[Windows.Media.DrawingVisual]::new();$dc=$visual.RenderOpen();$dc.DrawRectangle([Windows.Media.Brushes]::WhiteSmoke,$null,[Windows.Rect]::new(0,0,600,600));$dc.DrawRectangle($brush,$null,[Windows.Rect]::new(0,0,600,600));$dc.Close()
  $bitmap=[Windows.Media.Imaging.RenderTargetBitmap]::new(600,600,96,96,[Windows.Media.PixelFormats]::Pbgra32);$bitmap.Render($visual)
  $encoder=[Windows.Media.Imaging.PngBitmapEncoder]::new();$encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bitmap));$stream=[IO.File]::Create((Join-Path $script:root ($name+'.png')));try{$encoder.Save($stream)}finally{$stream.Dispose()}
}
function Begin-ItemDragLiveScenario {
  $kind=@('Bumblebee','Fish','Leaves','Flies','Fruit','Berries','Butterflies')[$script:itemLiveIndex]
  $script:itemLiveActor=New-ItemDragTestActor $kind;$actor=$script:itemLiveActor
  # Keep the unheld bird elsewhere while testing collection protection.
  $safe=Get-SafeFlightTarget 600 450;Set-Position $bird $safe[0] $safe[1]
  Assert-Refinement (Begin-ItemDrag $actor.Element.Tag ([Windows.Point]::new(($actor.X+10),($actor.Y+10)))) 'Live item capture failed.'
  # Capture can generate native MouseMove. Use the actual pointer, not an unrelated synthetic point.
  $pointer=[Windows.Input.Mouse]::GetPosition($canvas);$script:itemDrag.OffsetX=$pointer.X-330;$script:itemDrag.OffsetY=$pointer.Y-290
  Move-ItemDrag $pointer;$script:itemLiveX=[Windows.Controls.Canvas]::GetLeft($actor.Element);$script:itemLiveY=[Windows.Controls.Canvas]::GetTop($actor.Element)
  $script:itemLiveBorn=$script:desktopContext.Clock.ElapsedMilliseconds;$script:itemLiveSource=$actor.Element.Source;$script:itemLiveAnimated=$false;$script:itemLiveReleased=$false
  $script:itemLiveStage=if($kind -eq 'Bumblebee'){$actor.Stage}else{''}
}
function Start-ItemDragLiveTest {
  $script:itemLiveIndex=0;Begin-ItemDragLiveScenario
  $script:itemLiveTimer=[Windows.Threading.DispatcherTimer]::new();$script:itemLiveTimer.Interval=[timespan]::FromMilliseconds(75)
  $script:itemLiveTimer.Add_Tick({param($sender,$eventArgs)
    $actor=$script:itemLiveActor;$elapsed=$script:desktopContext.Clock.ElapsedMilliseconds;$age=$elapsed-$script:itemLiveBorn;$kind=$actor.Element.Tag.Kind
    if(-not $script:itemLiveReleased){
      Assert-Refinement (([OverlayNative]::GetWindowLong($script:handle,-20) -band 0x20) -eq 0) 'Native overlay became click-through during capture.'
      Assert-Refinement ((Test-ItemHeld $actor.Element) -and (Test-DraggableAlive $actor)) ('Held item disappeared: '+$kind)
      Assert-Refinement ([Windows.Controls.Canvas]::GetLeft($actor.Element) -eq $script:itemLiveX -and [Windows.Controls.Canvas]::GetTop($actor.Element) -eq $script:itemLiveY) ('Animation moved held item: '+$kind+' expected '+$script:itemLiveX+','+$script:itemLiveY+' actual '+[Windows.Controls.Canvas]::GetLeft($actor.Element)+','+[Windows.Controls.Canvas]::GetTop($actor.Element))
      if(-not [object]::ReferenceEquals($script:itemLiveSource,$actor.Element.Source)){$script:itemLiveAnimated=$true}
      if($age -ge 2200){
        if($kind -in @('Bumblebee','Fish','Flies','Butterflies')){Assert-Refinement $script:itemLiveAnimated ('Held animation froze: '+$kind)}
        if($kind -eq 'Bumblebee'){Assert-Refinement ($actor.Stage -eq $script:itemLiveStage -and $actor.BirdWins) 'Bee script/outcome changed during drag.'}
        Save-ItemDragDetail ('Hummingbird_v10-drag-'+$kind);End-ItemDrag;$script:itemLiveReleased=$true;$script:itemLiveBorn=$elapsed
      }
    }elseif($age -ge 225){
      Assert-Refinement ([Windows.Controls.Canvas]::GetLeft($actor.Element) -ne $script:itemLiveX -or [Windows.Controls.Canvas]::GetTop($actor.Element) -ne $script:itemLiveY -or $kind -in @('Fruit','Berries')) ('Item did not resume movement: '+$kind)
      Assert-Refinement (-not $script:itemDrag -and -not $actor.Element.IsMouseCaptured) 'Live item capture leaked.'
      [Console]::WriteLine(('PASS: live {0} drag held 2.2 seconds, animation continued and behavior resumed.' -f $kind))
      $script:itemLiveIndex++
      if($script:itemLiveIndex -ge 7){$sender.Stop();Reset-ItemDragTestScene;if($ItemDragTest){$window.Close()}else{Start-FlowerBeeLiveTest}}
      else{Begin-ItemDragLiveScenario}
    }
  });$script:itemLiveTimer.Start()
}
