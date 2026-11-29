Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms, System.Drawing
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class OverlayNative {
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern uint GetDpiForSystem();
  [DllImport("user32.dll")] public static extern bool GetCursorPos(out POINT p);
  [DllImport("user32.dll", SetLastError=true)] public static extern int GetWindowLong(IntPtr hWnd, int nIndex);
  [DllImport("user32.dll", SetLastError=true)] public static extern int SetWindowLong(IntPtr hWnd, int nIndex, int value);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT rect);
  [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr hWnd);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
  [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X; public int Y; }
}
'@

$script:companionSettings = [pscustomobject]@{ PetName='Pip'; Palette='Ruby-throated'; SizeIndex=0; FlightMode='Active'; BirdStyle='Crystal'; PetSize=120.8 }

$ErrorActionPreference = 'Stop'
[OverlayNative]::SetProcessDPIAware() | Out-Null
$script:dpiScale=[OverlayNative]::GetDpiForSystem()/96.0

$script:random = [Random]::new()
$script:state = 'idle'
$script:dragging = $false
$script:pressAt = [datetime]::MinValue
$script:dragOffset = [System.Windows.Point]::new(0, 0)
$script:spiderActive = $false
$script:spiderUntil = [datetime]::MinValue
$script:nextPlay = (Get-Date).AddMinutes(2)
$script:nextCuriosity = (Get-Date).AddMinutes(3)
$script:nextWaterfall = (Get-Date).AddMinutes(5)
$script:nextSpider = (Get-Date).AddMinutes(8 + $script:random.NextDouble() * 4)
$script:nextNap = (Get-Date).AddSeconds(75 + $script:random.Next(75))
$script:targetX = 0; $script:targetY = 0; $script:hoverUntil = [datetime]::MinValue
$script:foodItems = [Collections.Generic.List[object]]::new()
$script:stateUntil = [datetime]::MaxValue
$script:speechUntil = [datetime]::MinValue
$script:lastFrameTime = 0
$script:facing = 1
$script:eatenCount = 0

function Get-ConnectedScreens {
  return @(foreach ($display in [System.Windows.Forms.Screen]::AllScreens) {
    $b=$display.Bounds
    [pscustomobject]@{ DeviceName=$display.DeviceName; Bounds=[System.Windows.Rect]::new($b.Left/$script:dpiScale,$b.Top/$script:dpiScale,$b.Width/$script:dpiScale,$b.Height/$script:dpiScale) }
  })
}
$screens = @(Get-ConnectedScreens)
$left = ($screens | ForEach-Object { $_.Bounds.Left } | Measure-Object -Minimum).Minimum
$top = ($screens | ForEach-Object { $_.Bounds.Top } | Measure-Object -Minimum).Minimum
$right = ($screens | ForEach-Object { $_.Bounds.Right } | Measure-Object -Maximum).Maximum
$bottom = ($screens | ForEach-Object { $_.Bounds.Bottom } | Measure-Object -Maximum).Maximum

function Get-BirdFrames([string]$paletteName) {
  $stripPath = Join-Path $script:root 'assets\hummingbird-flight-strip.png'
  $source = [System.Windows.Media.Imaging.BitmapImage]::new([Uri]$stripPath)
  $frameWidth = [int]($source.PixelWidth / 4)
  $result = @()
  for ($frameIndex = 0; $frameIndex -lt 4; $frameIndex++) {
    $crop = [System.Windows.Media.Imaging.CroppedBitmap]::new($source,[System.Windows.Int32Rect]::new($frameIndex*$frameWidth,0,$frameWidth,$source.PixelHeight))
    $pixelsource = [System.Windows.Media.Imaging.FormatConvertedBitmap]::new($crop,[System.Windows.Media.PixelFormats]::Bgra32,$null,0)
    $stride = $pixelsource.PixelWidth * 4; $pixels = New-Object byte[] ($stride*$pixelsource.PixelHeight)
    $pixelsource.CopyPixels($pixels,$stride,0)
    for ($p=0; $p -lt $pixels.Length; $p+=4) {
      $b=[int]$pixels[$p]; $g=[int]$pixels[$p+1]; $r=[int]$pixels[$p+2]
      if ($pixels[$p+3] -eq 0) { continue }
      if ($g -gt $r*1.15 -and $g -gt $b*1.1) {
        if ($paletteName -eq "Anna's") { $pixels[$p]=[byte]$g; $pixels[$p+1]=[byte]($g*0.65); $pixels[$p+2]=[byte]($g*0.28) }
        elseif ($paletteName -eq 'Rufous') { $pixels[$p]=[byte]($g*0.25); $pixels[$p+1]=[byte]($g*0.56); $pixels[$p+2]=[byte]([Math]::Min(255,$g*1.1)) }
        elseif ($paletteName -eq 'Violet-crowned' -and ($p/$stride) -lt $source.PixelHeight*0.48) { $pixels[$p]=[byte]$g; $pixels[$p+1]=[byte]($g*0.45); $pixels[$p+2]=[byte]($g*0.64) }
      } elseif ($r -gt $g*1.35 -and $r -gt $b*1.2) {
        switch ($paletteName) {
          "Anna's" { $pixels[$p]=[byte]($r*0.65); $pixels[$p+1]=[byte]($r*0.2) }
          'Black-chinned' { $pixels[$p]=[byte]($r*0.38); $pixels[$p+1]=[byte]($r*0.12); $pixels[$p+2]=[byte]($r*0.25) }
          'Violet-crowned' { $pixels[$p]=[byte]$r; $pixels[$p+1]=[byte]$r }
          'Rufous' { $pixels[$p]=[byte]($r*0.22); $pixels[$p+1]=[byte]($r*0.5) }
        }
      }
    }
    $frame=[System.Windows.Media.Imaging.BitmapSource]::Create($pixelsource.PixelWidth,$pixelsource.PixelHeight,96,96,[System.Windows.Media.PixelFormats]::Bgra32,$null,$pixels,$stride); $frame.Freeze(); $result += $frame
  }
  return ,$result
}

