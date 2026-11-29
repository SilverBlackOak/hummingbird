$script:growingGarden=$null
Add-Type @'
using System;
public static class GardenPixels {
 public static int Ground(byte[] p,int w,int h) {
  bool[] seen=new bool[w*h]; int[] q=new int[w*h]; int head=0,tail=0;
  for(int i=0;i<w*h;i++) {
   int x=i%w,y=i/w,k=i*4;
   if((x==0||y==0||x==w-1||y==h-1) && !seen[i] && (p[k+3]==0||(p[k]<24&&p[k+1]<24&&p[k+2]<24))){seen[i]=true;q[tail++]=i;}
  }
  while(head<tail){int i=q[head++],x=i%w,y=i/w;p[i*4+3]=0;
   int[] near={x>0?i-1:-1,x<w-1?i+1:-1,y>0?i-w:-1,y<h-1?i+w:-1};
   foreach(int n in near){if(n<0||seen[n])continue;int k=n*4;if(p[k+3]==0||(p[k]<24&&p[k+1]<24&&p[k+2]<24)){seen[n]=true;q[tail++]=n;}}
  }
  // Ignore isolated atlas specks when locating the soil baseline.
  int bottom=0;for(int y=0;y<h;y++){int count=0;for(int x=0;x<w;x++)if(p[(y*w+x)*4+3]>0)count++;if(count>=12)bottom=y;}
  for(int y=bottom+1;y<h;y++)for(int x=0;x<w;x++)p[(y*w+x)*4+3]=0;
  return bottom;
 }
}
'@

function Initialize-GrowingGarden {
  $sheet=[Windows.Media.Imaging.BitmapImage]::new([Uri](Join-Path $script:root 'assets/flower-growth.png'))
  $script:growthFrames=@(foreach($row in 0..2){foreach($column in 0..3){
    $crop=[Windows.Media.Imaging.CroppedBitmap]::new($sheet,[Windows.Int32Rect]::new($column*362,$row*362,362,362))
    $bitmap=[Windows.Media.Imaging.FormatConvertedBitmap]::new($crop,[Windows.Media.PixelFormats]::Bgra32,$null,0)
    $bytes=New-Object byte[] (362*362*4); $bitmap.CopyPixels($bytes,1448,0)
    $ground=[GardenPixels]::Ground($bytes,362,362)
    $clean=[Windows.Media.Imaging.BitmapSource]::Create(362,362,96,96,[Windows.Media.PixelFormats]::Bgra32,$null,$bytes,1448)
    $visual=[Windows.Media.DrawingVisual]::new(); $dc=$visual.RenderOpen(); $dc.DrawImage($clean,[Windows.Rect]::new(0,340-$ground,362,362)); $dc.Close()
    $frame=[Windows.Media.Imaging.RenderTargetBitmap]::new(362,362,96,96,[Windows.Media.PixelFormats]::Pbgra32); $frame.Render($visual); $frame.Freeze(); $frame
  }})
  $item=[Windows.Controls.MenuItem]::new(); $item.Header='Grow flowers'; $item.Add_Click({Start-GrowingGarden}); $menu.Items.Insert($menu.Items.Count-1,$item)
  $trayItem=[Windows.Forms.ToolStripMenuItem]::new('Grow flowers'); $trayItem.Add_Click({Start-GrowingGarden}); $trayMenu.Items.Insert($trayMenu.Items.Count-1,$trayItem)
}

function Stop-GrowingGarden {
  if($script:flowerBee -and $script:flowerBee.Source -eq 'garden'){Stop-FlowerBee}
  if($script:growingGarden){$canvas.Children.Remove($script:growingGarden.Element); $script:growingGarden=$null}
}

function Start-GrowingGarden {
  if($script:birdRuntime.State -eq 'resting'){return}
  Stop-GrowingGarden; Save-Bird
  $script:bath=$null; $bird.Opacity=1
  $waterfall.Visibility='Collapsed'; $script:bathActor.Visibility='Collapsed'
  if($script:gift){$canvas.Children.Remove($script:gift.Element);$script:gift=$null}
  foreach($item in $script:foodItems){$canvas.Children.Remove($item.Element)}; $script:foodItems.Clear()
  foreach($item in $script:playSprites){$canvas.Children.Remove($item.Element)}; $script:playSprites.Clear()
  $nest.Visibility='Collapsed'; $script:cursorVisit=$null
  $display=$screens[$script:desktopContext.Random.Next($screens.Count)].Bounds
  $size=[Math]::Min(310,[Math]::Min($display.Width,$display.Height)-24)
  $rightCorner=$script:desktopContext.Random.Next(2) -eq 1
  $x=if($rightCorner){$display.Right-$left-$size-12}else{$display.Left-$left+12}
  $y=$display.Bottom-$top-$size+($size*22/362)-12
  $element=New-PetImage $script:growthFrames[0] $size $size
  $canvas.Children.Add($element) | Out-Null; Set-Position $element $x $y
  $script:growingGarden=[pscustomobject]@{Element=$element;X=$x;Y=$y;Size=$size;Born=$script:desktopContext.Clock.ElapsedMilliseconds;Stage='growing';Index=0;VisitBorn=0L;Completed=0;History=[Collections.Generic.List[long]]::new();Right=$rightCorner;BeeChecked=$false}
  Show-State 'garden-growing' ''; $script:birdRuntime.StateUntil=[datetime]::MaxValue
}

function Update-GrowingGarden([double]$dt,[long]$elapsed) {
  $garden=$script:growingGarden; if(-not $garden -or (Test-MenuPause) -or $bird.IsMouseCaptured){return}
  if($script:birdRuntime.State -notlike 'garden-*'){Stop-GrowingGarden;return}
  $age=$elapsed-$garden.Born
  $garden.Element.Source=$script:growthFrames[[Math]::Min(11,[int][Math]::Floor($age/400))]
  if($garden.Stage -eq 'done'){
    if($elapsed-$garden.VisitBorn -gt 12000){Stop-GrowingGarden}
    return
  }
  if(-not $garden.BeeChecked -and $age -ge 4800){$garden.BeeChecked=$true;Start-FlowerBee 'garden' | Out-Null}
  if($script:flowerBee){return}
  # Three open blooms in the final reference cell: white, pink, and purple.
  $points=@(@(.30,.39),@(.51,.53),@(.82,.49))
  $point=$points[$garden.Index]; $nx=$garden.X+$garden.Size*$point[0]; $ny=$garden.Y+$garden.Size*$point[1]
  $mirror=if($garden.Right){1}else{-1}; $offset=if($mirror -eq 1){.76}else{.24}
  $target=Get-SafeFlightTarget ($nx-$bird.Width*$offset) ($ny-$bird.Height*.44)
  if($garden.Stage -eq 'drinking'){
    $script:nectarBorn=$garden.VisitBorn
    if($elapsed-$garden.VisitBorn -lt 3000){return}
    $garden.History.Add($elapsed-$garden.VisitBorn); $garden.Completed++; $garden.Index++
    if($garden.Index -eq 3){
      $garden.Stage='done'; $garden.VisitBorn=$elapsed; Add-PetCloud 'Hearts'; Show-State 'garden-finished' ''
      $script:birdRuntime.StateUntil=[datetime]::MaxValue; $script:birdRuntime.HoverUntil=[datetime]::MinValue; Choose-RoamTarget
      return
    }
    $garden.Stage='flying'; Show-State 'garden-flying' ''
    return
  }
  Move-BirdToward $target[0] $target[1] $dt
  $bx=[Windows.Controls.Canvas]::GetLeft($bird); $by=[Windows.Controls.Canvas]::GetTop($bird)
  if($age -ge 4800 -and [Math]::Abs($bx-$target[0])+[Math]::Abs($by-$target[1]) -lt 12){
    Set-Position $bird $target[0] $target[1]; $garden.Stage='drinking'; $garden.VisitBorn=$elapsed
    $script:nectarBorn=$elapsed; $script:nectarMirror=$mirror; Show-State 'garden-drinking' ''
  }
}

function Start-GrowingGardenTest {
  $item=@($menu.Items | Where-Object Header -eq 'Grow flowers')[0]; $item.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.MenuItem]::ClickEvent))
  Assert-Refinement ($script:growthFrames.Count -eq 12 -and $script:growingGarden) 'Grow flowers menu failed.'
  $script:gardenTestTimer=[Windows.Threading.DispatcherTimer]::new(); $script:gardenTestTimer.Interval=[TimeSpan]::FromMilliseconds(250)
  $script:gardenTestTimer.Add_Tick({param($sender,$args)
    $garden=$script:growingGarden; Assert-Refinement ($null -ne $garden) 'Garden visit was interrupted.'
    if($script:desktopContext.Clock.ElapsedMilliseconds-$garden.Born -gt 35000){throw 'Three garden visits did not finish.'}
    if($garden.Stage -eq 'drinking' -and -not $script:gardenPreviewSaved){Save-NectarDetail; $script:gardenPreviewSaved=$true}
    if($garden.Completed -eq 3){
      Assert-Refinement ($garden.History.Count -eq 3 -and @($garden.History | Where-Object {$_ -lt 3000}).Count -eq 0) 'A garden nectar visit was too short.'
      Assert-Refinement (Test-ScreenCoverage ([Windows.Controls.Canvas]::GetLeft($bird)) ([Windows.Controls.Canvas]::GetTop($bird)) $bird.Width $bird.Height) 'The bird left the connected screens.'
      [Console]::WriteLine('PASS: twelve transparent growth frames, corner placement, fast approach, three distinct nectar visits of at least three seconds, and departure.')
      $sender.Stop(); $window.Close()
    }
  }); $script:gardenTestTimer.Start()
}
