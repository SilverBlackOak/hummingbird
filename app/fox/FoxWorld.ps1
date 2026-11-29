# Fox window discovery and support surface state.
Add-Type @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public static class FoxWindows {
 public struct R { public int Left,Top,Right,Bottom; }
 public sealed class Surface { public long Handle; public R Rect; }
 delegate bool Callback(IntPtr h,IntPtr p);
 [DllImport("user32.dll")] static extern bool EnumWindows(Callback cb,IntPtr p);
 [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
 [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
 [DllImport("user32.dll")] static extern int GetWindowTextLength(IntPtr h);
 [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr h,int n);
 [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h,out R r);
 [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr h,int attr,out int v,int size);
 public static Surface[] Read(long exclude,long editor){
  var list=new List<Surface>();EnumWindows(delegate(IntPtr h,IntPtr p){
   if(h.ToInt64()==exclude||h.ToInt64()==editor||!IsWindowVisible(h)||IsIconic(h)||GetWindowTextLength(h)==0||(GetWindowLong(h,-20)&0x80)!=0)return true;
   int cloaked;try{if(DwmGetWindowAttribute(h,14,out cloaked,4)==0&&cloaked!=0)return true;}catch(DllNotFoundException){}
   R r;if(GetWindowRect(h,out r)&&r.Right-r.Left>=180&&r.Bottom-r.Top>=120)list.Add(new Surface{Handle=h.ToInt64(),Rect=r});return list.Count<30;
  },IntPtr.Zero);return list.ToArray();
 }
}
'@
$script:foxWorldRuntime=[pscustomobject]@{Supports=@();SurfaceTest=$null}
function Get-FoxFoot {return $script:foxImage.Height*164/180}
function Reset-FoxWorldRuntime {
 $script:foxWorldRuntime.Supports=@();$script:foxWorldRuntime.SurfaceTest=$null
}
function New-FoxSupport([double]$x0,[double]$x1,[double]$ground,[string]$kind,[long]$handle=0){return [pscustomobject]@{X0=$x0;X1=$x1;Ground=$ground;Kind=$kind;Handle=$handle}}
function Update-FoxSupports([bool]$force=$false){
 $now=$script:desktopContext.Clock.Elapsed.TotalMilliseconds
 if(-not $force -and $now -lt $script:fox.SupportPoll){return};$script:fox.SupportPoll=$now+1000
 $editor=if($script:appearanceWindow){[Windows.Interop.WindowInteropHelper]::new($script:appearanceWindow).Handle.ToInt64()}else{0L}
 $surfaces=if($null -ne $script:foxWorldRuntime.SurfaceTest){$script:foxWorldRuntime.SurfaceTest}else{[FoxWindows]::Read($script:foxHandle.ToInt64(),$editor)}
 $script:foxWorldRuntime.Supports=@(foreach($display in $screens){$b=$display.Bounds;$x0=$b.Left-$left;$x1=$b.Right-$left;$bottom=$b.Bottom-$top
  New-FoxSupport $x0 $x1 $bottom 'floor'
  foreach($surface in $surfaces){$r=$surface.Rect;$sx=[Math]::Max($x0,$r.Left/$script:dpiScale-$left);$ex=[Math]::Min($x1,$r.Right/$script:dpiScale-$left);$y=$r.Bottom/$script:dpiScale-$top
   if($ex-$sx -ge $script:foxImage.Width -and $y -ge $b.Top-$top+(Get-FoxFoot) -and $y -le $bottom-20){New-FoxSupport $sx $ex $y 'window' $surface.Handle}
  }
 })
}
function Get-FoxLocalSupports {
 Update-FoxSupports;$b=Get-FoxBounds
 return @($script:foxWorldRuntime.Supports | Where-Object {$_.X0 -ge $b.Left-1 -and $_.X1 -le $b.Right+1})
}

function Get-FoxDisplays {
 return @(foreach($display in [Windows.Forms.Screen]::AllScreens){$b=$display.WorkingArea;[pscustomobject]@{DeviceName=$display.DeviceName;Bounds=[Windows.Rect]::new($b.Left/$script:dpiScale,$b.Top/$script:dpiScale,$b.Width/$script:dpiScale,$b.Height/$script:dpiScale)}})
}

function Get-FoxBounds {
 $center=[Windows.Point]::new($script:fox.X+$script:foxImage.Width/2+$left,$script:fox.Y+$script:foxImage.Height/2+$top)
 $closest=$screens | Sort-Object { $b=$_.Bounds;[Math]::Pow([Math]::Max($b.Left-$center.X,[Math]::Max(0.0,$center.X-$b.Right)),2)+[Math]::Pow([Math]::Max($b.Top-$center.Y,[Math]::Max(0.0,$center.Y-$b.Bottom)),2)} | Select-Object -First 1
 $b=$closest.Bounds;return [Windows.Rect]::new($b.Left-$left,$b.Top-$top,$b.Width,$b.Height)
}

function Update-FoxWorld {
 $current=@(Get-FoxDisplays);$signature=($current | ForEach-Object{$_.DeviceName+':'+$_.Bounds.ToString()}) -join '|'
 if($signature -eq $script:fox.ScreenSignature){return}
 $oldLeft=$left;$oldTop=$top;$script:screens=$current
 $script:left=($current.Bounds.Left | Measure-Object -Minimum).Minimum;$script:top=($current.Bounds.Top | Measure-Object -Minimum).Minimum
 $right=($current.Bounds.Right | Measure-Object -Maximum).Maximum;$bottom=($current.Bounds.Bottom | Measure-Object -Maximum).Maximum
 $script:foxWindow.Left=$left;$script:foxWindow.Top=$top;$script:foxWindow.Width=$right-$left;$script:foxWindow.Height=$bottom-$top
 $script:foxActiveRect=$null
 $fit=($current | ForEach-Object{[Math]::Min($_.Bounds.Width,$_.Bounds.Height*256/180)} | Measure-Object -Maximum).Maximum
 $width=if($script:companionSettings.BirdStyle -eq 'Retro Pixel'){@(128.0,192.0,256.0)[$script:companionSettings.SizeIndex]}else{@(150.0,210.0,270.0)[$script:companionSettings.SizeIndex]}
 if($script:companionSettings.BirdStyle -eq 'Retro Pixel' -and $fit -ge 64){$fit=[Math]::Floor($fit/64)*64}
 $script:foxImage.Width=[Math]::Min($width,$fit);$script:foxImage.Height=$script:foxImage.Width*180/256
 Set-FoxPosition ($script:fox.X+$oldLeft-$left) ($script:fox.Y+$oldTop-$top);$script:fox.Ground=$script:fox.Y+$script:foxImage.Height*164/180
 $script:fox.Jump=$null;$script:fox.Support=$null;$script:fox.Route=$null;$script:fox.SupportPoll=0
 if($script:fox.Action -notin @('sleep','wake')){Set-FoxAction 'idle' 2};$script:fox.ScreenSignature=$signature
}
