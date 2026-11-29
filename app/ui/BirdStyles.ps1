$script:pixelBirdFrames=@{}
function Get-StyledBirdFrame($source,[string]$style=$script:companionSettings.BirdStyle) {
  if ($style -ne 'Retro Pixel') { return $source }
  if ($script:pixelBirdFrames.ContainsKey($source)) { return $script:pixelBirdFrames[$source] }
  $visual=[Windows.Media.DrawingVisual]::new(); $dc=$visual.RenderOpen(); $dc.DrawImage($source,[Windows.Rect]::new(0,0,48,48)); $dc.Close()
  $small=[Windows.Media.Imaging.RenderTargetBitmap]::new(48,48,96,96,[Windows.Media.PixelFormats]::Pbgra32); $small.Render($visual)
  $bitmap=[Windows.Media.Imaging.FormatConvertedBitmap]::new($small,[Windows.Media.PixelFormats]::Bgra32,$null,0)
  $bytes=New-Object byte[] (48*48*4); $bitmap.CopyPixels($bytes,192,0)
  for($i=0;$i -lt $bytes.Length;$i+=4){
    $bytes[$i+3]=if($bytes[$i+3] -lt 128){0}else{255}
    for($j=0;$j -lt 3;$j++){$bytes[$i+$j]=[byte]([Math]::Round($bytes[$i+$j]/17)*17)}
  }
  $frame=[Windows.Media.Imaging.BitmapSource]::Create(48,48,96,96,[Windows.Media.PixelFormats]::Bgra32,$null,$bytes,192); $frame.Freeze()
  $script:pixelBirdFrames[$source]=$frame; return $frame
}

function Set-BirdStyle([string]$style) {
  if($style -notin @('Crystal','Retro Pixel')){throw 'Choose Crystal or Retro Pixel.'}
  $script:companionSettings.BirdStyle=$style
  $scaling=if($style -eq 'Retro Pixel'){[Windows.Media.BitmapScalingMode]::NearestNeighbor}else{[Windows.Media.BitmapScalingMode]::HighQuality}
  [Windows.Media.RenderOptions]::SetBitmapScalingMode($bird,$scaling)
  [Windows.Media.RenderOptions]::SetBitmapScalingMode($script:bathActor,$scaling)
  Update-BirdPose 0
  Update-PetBirdIcon
}

function Update-BirdChoicePreviews($chooser,[string]$style) {
  foreach($item in $chooser.Items){
    $image=$item.Content.Children[0]
    $image.Source=if($image.Tag -eq 'menu-preview'){Get-MenuBirdImage ([string]$item.Tag) $style}else{Get-StyledBirdFrame $script:paletteFrames[[string]$item.Tag][0] $style}
    $mode=if($style -eq 'Retro Pixel'){[Windows.Media.BitmapScalingMode]::NearestNeighbor}else{[Windows.Media.BitmapScalingMode]::HighQuality}
    [Windows.Media.RenderOptions]::SetBitmapScalingMode($image,$mode)
  }
}
