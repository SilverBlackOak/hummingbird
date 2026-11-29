$script:menuPauseUntil=[datetime]::MinValue
$script:nectarBorn=$null
$script:nectarPoses=@{}

function Initialize-NectarVisits {
  foreach ($name in @('Ruby-throated',"Anna's",'Rufous','Violet-crowned','Black-chinned')) {
    $script:nectarPoses[$name]=Read-PoseAtlas 'nectar-sequence.png' 4 4 $name
  }
  $bird.Add_PreviewMouseRightButtonDown({ $script:menuPauseUntil=(Get-Date).AddSeconds(3) })
  Update-PetBirdIcon
}

Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class PetIconNative {
  [DllImport("user32.dll")] public static extern bool DestroyIcon(IntPtr icon);
}
'@

function Update-PetBirdIcon {
  if (-not $script:tray) { return }
  $frame=Get-StyledBirdFrame $script:directionFrames[$script:companionSettings.Palette].Right[0]
  $bitmap=[System.Windows.Media.Imaging.FormatConvertedBitmap]::new($frame,[System.Windows.Media.PixelFormats]::Bgra32,$null,0)
  $width=$frame.PixelWidth; $height=$frame.PixelHeight
  $bytes=New-Object byte[] ($width*$height*4); $bitmap.CopyPixels($bytes,$width*4,0)
  $bounds=[PetPixels]::VisibleBounds($bytes,$width,$height)
  $crop=[System.Windows.Media.Imaging.CroppedBitmap]::new($frame,[System.Windows.Int32Rect]::new($bounds[0],$bounds[1],$bounds[2]-$bounds[0]+1,$bounds[3]-$bounds[1]+1))
  $encoder=[System.Windows.Media.Imaging.PngBitmapEncoder]::new(); $encoder.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($crop))
  $stream=[IO.MemoryStream]::new(); $encoder.Save($stream); $stream.Position=0
  $source=[Drawing.Bitmap]::new($stream); $image=[Drawing.Bitmap]::new(32,32); $graphics=[Drawing.Graphics]::FromImage($image)
  $graphics.InterpolationMode=[Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  if($script:companionSettings.BirdStyle -eq 'Retro Pixel'){$graphics.InterpolationMode=[Drawing.Drawing2D.InterpolationMode]::NearestNeighbor}
  $scale=29.0/[Math]::Max($source.Width,$source.Height); $w=$source.Width*$scale; $h=$source.Height*$scale
  $graphics.DrawImage($source,[Drawing.RectangleF]::new((32-$w)/2,(32-$h)/2,$w,$h))
  $handle=$image.GetHicon(); $borrowed=[Drawing.Icon]::FromHandle($handle); $icon=[Drawing.Icon]$borrowed.Clone()
  $old=$script:tray.Icon; $script:tray.Icon=$icon; if($old){$old.Dispose()}
  $borrowed.Dispose(); [PetIconNative]::DestroyIcon($handle) | Out-Null
  $graphics.Dispose(); $image.Dispose(); $source.Dispose(); $stream.Dispose()
}

function Save-NectarDetail {
  $x=[System.Windows.Controls.Canvas]::GetLeft($bird)-60; $y=[System.Windows.Controls.Canvas]::GetTop($bird)-50
  $brush=[System.Windows.Media.VisualBrush]::new($canvas); $brush.ViewboxUnits='Absolute'; $brush.Viewbox=[System.Windows.Rect]::new($x,$y,400,420)
  $visual=[System.Windows.Media.DrawingVisual]::new(); $dc=$visual.RenderOpen()
  $dc.DrawRectangle([System.Windows.Media.Brushes]::WhiteSmoke,$null,[System.Windows.Rect]::new(0,0,800,840)); $dc.DrawRectangle($brush,$null,[System.Windows.Rect]::new(0,0,800,840)); $dc.Close()
  $image=[System.Windows.Media.Imaging.RenderTargetBitmap]::new(800,840,96,96,[System.Windows.Media.PixelFormats]::Pbgra32); $image.Render($visual)
  $encoder=[System.Windows.Media.Imaging.PngBitmapEncoder]::new(); $encoder.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($image)); $stream=[IO.File]::Create((Join-Path $script:root 'Hummingbird_v1-nectar-preview.png')); $encoder.Save($stream); $stream.Dispose()
}

function Test-MenuPause { return (Get-Date) -lt $script:menuPauseUntil -or $menu.IsOpen }

function Begin-NectarVisit {
  Set-Position $bird $script:birdRuntime.TargetX $script:birdRuntime.TargetY
  $script:nectarBorn=$script:desktopContext.Clock.ElapsedMilliseconds
  $script:nectarMirror=$script:nectarApproachMirror
  $script:cursorVisit=$null
  Show-State 'drinking' ''; $script:birdRuntime.StateUntil=[datetime]::MaxValue
}

function Get-NectarTarget {
  $x=$script:gift.X+$script:gift.Element.Width*.5
  $y=$script:gift.Y+$script:gift.Element.Height*.25
  $script:nectarApproachMirror=if ($x -gt $bird.Width*.8) { 1 } else { -1 }
  $offset=if ($script:nectarApproachMirror -eq 1) { .76 } else { .24 }
  return ,(Get-SafeFlightTarget ($x-$bird.Width*$offset) ($y-$bird.Height*.44))
}

function Update-NectarVisit([long]$elapsed) {
  if($script:flowerBee){return}
  if ($script:birdRuntime.State -eq 'garden-drinking') { return }
  if ($script:birdRuntime.State -ne 'drinking') { $script:nectarBorn=$null; return }
  if (-not $script:gift) { $script:nectarBorn=$null; Show-State 'idle' ''; return }
  if ($elapsed-$script:nectarBorn -lt 5000) { return }
  $canvas.Children.Remove($script:gift.Element); $script:gift=$null
  $script:nectarBorn=$null; $script:flowerVisits++
  Add-PetCloud 'Flowers'; Show-State 'happy' ''; $script:birdRuntime.StateUntil=(Get-Date).AddSeconds(3)
  $script:birdRuntime.HoverUntil=[datetime]::MinValue; Choose-RoamTarget
}

function Test-NectarVisits {
  Assert-Refinement ($script:nectarPoses[$script:companionSettings.Palette].Count -eq 16) 'Nectar animation frames are missing.'
  Assert-Refinement ([Math]::Abs($script:atlasMetrics['nectar-sequence.png'].BodySize-20.5) -lt .01) 'The drinking body scale differs from flight.'
  $script:menuPauseUntil=(Get-Date).AddSeconds(3)
  Assert-Refinement (Test-MenuPause) 'The right-click pause is missing.'
  $script:menuPauseUntil=[datetime]::MinValue
}
