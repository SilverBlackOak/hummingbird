# Pose normalization, live appearance, quiet Rest mode, and window-aware flight.
Add-Type @'
using System;
public static class PetPixels {
  public static void KeepSpriteComponent(byte[] p,int w,int h){
    bool[] seen=new bool[w*h];int[] q=new int[w*h],best=new int[0];
    for(int seed=0;seed<w*h;seed++){
      if(seen[seed]||p[seed*4+3]<240)continue;int head=0,tail=1;q[0]=seed;seen[seed]=true;
      while(head<tail){int at=q[head++],x=at%w,y=at/w;
        for(int dy=-1;dy<=1;dy++)for(int dx=-1;dx<=1;dx++){int nx=x+dx,ny=y+dy;if(nx<0||ny<0||nx>=w||ny>=h)continue;int n=ny*w+nx;if(seen[n]||p[n*4+3]<240)continue;seen[n]=true;q[tail++]=n;}}
      if(tail>best.Length){best=new int[tail];Array.Copy(q,best,tail);}
    }
    bool[] keep=new bool[w*h];foreach(int n in best)keep[n]=true;
    for(int n=0;n<keep.Length;n++)if(!keep[n])p[n*4+3]=0;
  }
  public static byte[] Blend(byte[] a,byte[] b,double t){byte[] result=new byte[a.Length];for(int i=0;i<a.Length;i++)result[i]=(byte)Math.Round(a[i]*(1-t)+b[i]*t);return result;}
  public static double[] SpriteFeet(byte[] p,int w,int h){
    double sx=0,sy=0,n=0;int maxY=0;
    for(int y=(int)(h*.45);y<(int)(h*.9);y++)for(int x=(int)(w*.25);x<(int)(w*.75);x++){int i=(y*w+x)*4;
      if(p[i+3]>220 && p[i+2]>110 && p[i+1]>65 && p[i+1]<195 && p[i+2]>p[i+1]*1.08 && p[i+1]>p[i]*1.8){sx+=x;sy+=y;n++;maxY=Math.Max(maxY,y);}}
    if(n<3)throw new InvalidOperationException("A perch frame has no foot anchor.");
    return new double[]{sx/n,maxY};
  }
  public static double[] PerchLandmarks(byte[] p,int w,int h,double forcedHead=0){
    double[] body=Body(p,w,h);double rx=body[0],ry=body[1]-body[2]*.75,r=Math.Max(8,body[2]);
    int x0=w,x1=0,y0=h;
    for(int y=0;y<h;y++)for(int x=0;x<w;x++){int i=(y*w+x)*4;if(p[i+3]<200)continue;
      if(Math.Abs(x-rx)<r*1.8 && y>ry-r*2.8 && y<ry-r*.15 && p[i+1]>p[i+2]*1.15 && p[i+1]>p[i]*1.15){x0=Math.Min(x0,x);x1=Math.Max(x1,x);y0=Math.Min(y0,y);}}
    int scanY=Math.Max(0,Math.Min(h-1,(int)(ry-r*.95))),run=0,longest=0;
    for(int x=Math.Max(0,(int)(rx-r*1.7));x<Math.Min(w,rx+r*1.7);x++){int i=(scanY*w+x)*4;bool green=p[i+3]>200 && p[i+1]>p[i+2]*1.12 && p[i+1]>p[i]*1.12;if(green){run++;longest=Math.Max(longest,run);}else{run=0;}}
    double head=forcedHead>0?forcedHead:Math.Max(12,longest);int best=0,branch=(int)(h*.75);
    for(int y=(int)(h*.6);y<h;y++){int n=0;for(int x=0;x<w;x++){int i=(y*w+x)*4;if(p[i+3]>200 && p[i+2]>p[i+1]*1.2 && p[i+1]>p[i]*1.2 && p[i+1]>35 && p[i+1]<110 && p[i+2]<190)n++;}if(n>best){best=n;branch=y;}}
    // Find the top of the wooden perch, not its varying bottom outline.
    int foot=branch;
    for(int y=Math.Max((int)(h*.6),branch-20);y<=branch;y++){int n=0;for(int x=0;x<w;x++){int i=(y*w+x)*4;if(p[i+3]>200 && p[i+2]>p[i+1]*1.2 && p[i+1]>p[i]*1.2 && p[i+1]>35 && p[i+1]<110 && p[i+2]<190)n++;}if(n>=best*.5){foot=y-3;break;}}
    double sx=0,count=0;
    for(int y=Math.Max(0,foot-(int)(head*.6));y<foot-5;y++)for(int x=0;x<w;x++){int i=(y*w+x)*4;if(p[i+3]>200 && p[i+2]>140 && p[i+1]>110 && p[i+2]>p[i+1]*1.03 && p[i+1]>p[i]*1.03 && Math.Abs(x-rx)<head*.8){sx+=x;count++;}}
    return new double[]{count>0?sx/count:rx,foot,head};
  }
  public static void RemovePerch(byte[] p,int w,int h,double cx,double foot,double head){
    for(int y=0;y<h;y++)for(int x=0;x<w;x++){int i=(y*w+x)*4;
      bool wood=y>=foot-25 && p[i+2]>p[i+1]*1.2 && p[i+1]>p[i]*1.2 && p[i+1]>35 && p[i+1]<160;
      bool leaf=y>foot-head*.35 && Math.Abs(x-cx)>head*.65;
      if(wood || leaf || y>=foot-2)p[i+3]=0;
    }
    // Keep the bird component; disconnected leaf fragments and branch outlines are not frames.
    bool[] seen=new bool[w*h];int[] q=new int[w*h],largest=new int[0];
    for(int seed=0;seed<w*h;seed++){if(seen[seed]||p[seed*4+3]<200)continue;int start=0,end=1;q[0]=seed;seen[seed]=true;
      while(start<end){int at=q[start++],x=at%w,y=at/w;for(int dy=-1;dy<=1;dy++)for(int dx=-1;dx<=1;dx++){int nx=x+dx,ny=y+dy;if(nx<0||ny<0||nx>=w||ny>=h)continue;int k=ny*w+nx;if(seen[k]||p[k*4+3]<200)continue;seen[k]=true;q[end++]=k;}}
      if(end>largest.Length){largest=new int[end];Array.Copy(q,largest,end);}}
    bool[] keep=new bool[w*h];foreach(int k in largest)keep[k]=true;for(int k=0;k<keep.Length;k++)if(!keep[k])p[k*4+3]=0;
  }
  public static void ClearChecker(byte[] p) {
    for(int i=0;i<p.Length;i+=4){int lo=Math.Min(p[i],Math.Min(p[i+1],p[i+2])),hi=Math.Max(p[i],Math.Max(p[i+1],p[i+2]));if(lo>170 && hi-lo<8)p[i+3]=0;}
  }
  public static double[] Beak(byte[] p,int w,int h){
    int tip=150;double sy=0,n=0;
    for(int y=65;y<130;y++)for(int x=150;x<w;x++){int i=(y*w+x)*4;if(p[i+3]<200 || Math.Max(p[i],Math.Max(p[i+1],p[i+2]))>100)continue;if(x>tip){tip=x;sy=y;n=1;}else if(x==tip){sy+=y;n++;}}
    return new double[]{tip,n>0?sy/n:100};
  }
  public static int[] VisibleBounds(byte[] p,int w,int h) {
    int x0=w,y0=h,x1=-1,y1=-1;
    for(int y=0;y<h;y++)for(int x=0;x<w;x++)if(p[(y*w+x)*4+3]>=240){x0=Math.Min(x0,x);y0=Math.Min(y0,y);x1=Math.Max(x1,x);y1=Math.Max(y1,y);}
    return new int[]{x0,y0,x1,y1};
  }
  public static double[] Body(byte[] p,int w,int h) {
    double sx=0,sy=0,n=0;
    for(int y=0;y<h;y++)for(int x=0;x<w;x++) {
      int i=(y*w+x)*4;
      if(p[i+3]>=240 && p[i+2]>90 && p[i+2]>p[i+1]*1.8 && p[i+2]>p[i]*1.6){sx+=x;sy+=y;n++;}
    }
    if(n<12){
      double gx=0,gy=0,gn=0;
      for(int y=0;y<h;y++)for(int x=0;x<w;x++){int i=(y*w+x)*4;if(p[i+3]>=240 && p[i+1]>p[i+2]*1.3 && p[i+1]>p[i]*1.6){gx+=x;gy+=y;gn++;}}
      return gn>12?new double[]{gx/gn,gy/gn,0}:new double[]{w*.5,h*.5,0};
    }
    return new double[]{sx/n,sy/n+Math.Sqrt(n)*.75,Math.Sqrt(n)};
  }
  public static int[] Bounds(byte[] p, int w, int h) {
    int x0=w,y0=h,x1=-1,y1=-1,best=0;
    bool[] seen=new bool[w*h];int[] queue=new int[w*h];
    for(int i=3;i<p.Length;i+=4)p[i]=(byte)(p[i]<240?0:255);
    for(int seed=0;seed<w*h;seed++) {
      if(seen[seed]||p[seed*4+3]==0)continue;
      int start=0,end=1,cx0=w,cy0=h,cx1=-1,cy1=-1;queue[0]=seed;seen[seed]=true;
      while(start<end){
        int n=queue[start++],x=n%w,y=n/w;
        cx0=Math.Min(cx0,x);cy0=Math.Min(cy0,y);cx1=Math.Max(cx1,x);cy1=Math.Max(cy1,y);
        for(int dy=-1;dy<=1;dy++)for(int dx=-1;dx<=1;dx++){
          int nx=x+dx,ny=y+dy;if(nx<0||ny<0||nx>=w||ny>=h)continue;
          int k=ny*w+nx;if(seen[k]||p[k*4+3]==0)continue;seen[k]=true;queue[end++]=k;
        }
      }
      if(end>best){best=end;x0=cx0;y0=cy0;x1=cx1;y1=cy1;}
    }
    for(int y=0;y<h;y++)for(int x=0;x<w;x++)if(x<x0||x>x1||y<y0||y>y1)p[(y*w+x)*4+3]=0;
    return new int[]{x0,y0,x1,y1};
  }
  public static void Palette(byte[] p, string name) {
    for(int i=0;i<p.Length;i+=4) {
      double b=p[i],g=p[i+1],r=p[i+2]; if(p[i+3]==0)continue;
      if(g>r*1.15 && g>b*1.1) {
        if(name=="Anna's"){p[i]=(byte)g;p[i+1]=(byte)(g*.65);p[i+2]=(byte)(g*.28);}
        if(name=="Rufous"){p[i]=(byte)(g*.25);p[i+1]=(byte)(g*.56);p[i+2]=(byte)Math.Min(255,g*1.1);}
        if(name=="Violet-crowned"){p[i]=(byte)g;p[i+1]=(byte)(g*.45);p[i+2]=(byte)(g*.64);}
      } else if(r>g*1.35 && r>b*1.2) {
        if(name=="Anna's"){p[i]=(byte)(r*.65);p[i+1]=(byte)(r*.2);}
        if(name=="Black-chinned"){p[i]=(byte)(r*.38);p[i+1]=(byte)(r*.12);p[i+2]=(byte)(r*.25);}
        if(name=="Violet-crowned"){p[i]=(byte)r;p[i+1]=(byte)r;}
        if(name=="Rufous"){p[i]=(byte)(r*.22);p[i+1]=(byte)(r*.5);}
      }
    }
  }
  public static void Tint(byte[] p, byte b, byte g, byte r) {
    for(int i=0;i<p.Length;i+=4) {
      if(p[i+3]==0)continue;
      double v=Math.Max(p[i],Math.Max(p[i+1],p[i+2]))/255.0;
      if(v<.22)continue;
      p[i]=(byte)(b*v);p[i+1]=(byte)(g*v);p[i+2]=(byte)(r*v);
    }
  }
}
'@
$script:directionFrames=@{}
$script:direction='Right'; $script:mirrorDirection=1
$script:activeRect=$null; $script:nextWindowPoll=[datetime]::MinValue
$script:lastExternalHandle=[OverlayNative]::GetForegroundWindow()

function Normalize-PetSprite($source) {
  $bitmap=[System.Windows.Media.Imaging.FormatConvertedBitmap]::new($source,[System.Windows.Media.PixelFormats]::Bgra32,$null,0)
  $w=$bitmap.PixelWidth; $h=$bitmap.PixelHeight; $stride=$w*4
  $pixels=New-Object byte[] ($stride*$h); $bitmap.CopyPixels($pixels,$stride,0)
  $bounds=[PetPixels]::Bounds($pixels,$w,$h); $x0=$bounds[0]; $y0=$bounds[1]; $x1=$bounds[2]; $y1=$bounds[3]
  if ($x0 -gt $x1 -or $y0 -gt $y1) { throw 'A sprite cell is empty.' }
  $clean=[System.Windows.Media.Imaging.BitmapSource]::Create($w,$h,96,96,[System.Windows.Media.PixelFormats]::Bgra32,$null,$pixels,$stride)
  $crop=[System.Windows.Media.Imaging.CroppedBitmap]::new($clean,[System.Windows.Int32Rect]::new($x0,$y0,$x1-$x0+1,$y1-$y0+1))
  $scale=108.0/[Math]::Max($crop.PixelWidth,$crop.PixelHeight)
  $visual=[System.Windows.Media.DrawingVisual]::new(); [System.Windows.Media.RenderOptions]::SetBitmapScalingMode($visual,[System.Windows.Media.BitmapScalingMode]::NearestNeighbor)
  $dc=$visual.RenderOpen(); $dw=$crop.PixelWidth*$scale; $dh=$crop.PixelHeight*$scale
  $dc.DrawImage($crop,[System.Windows.Rect]::new((128-$dw)/2,(128-$dh)/2,$dw,$dh)); $dc.Close()
  $result=[System.Windows.Media.Imaging.RenderTargetBitmap]::new(128,128,96,96,[System.Windows.Media.PixelFormats]::Pbgra32); $result.Render($visual); $result.Freeze(); return $result
}

function Read-PoseAtlas([string]$file,[int]$columns,[int]$rows,[string]$palette) {
  $sheet=[System.Windows.Media.Imaging.BitmapImage]::new([Uri](Join-Path $script:root ('assets\'+$file)))
  $w=[int][Math]::Floor($sheet.PixelWidth/$columns); $h=[int][Math]::Floor($sheet.PixelHeight/$rows)
  $cells=@(for ($r=0;$r -lt $rows;$r++) { for ($c=0;$c -lt $columns;$c++) {
    $cw=$w; $ch=$h; $cx=$c*$w; $cy=$r*$h
    if ($file -eq 'flight-cycle-v4.png') {
      # The supplied derived atlas has uneven row padding; retain complete tails and beaks.
      $rowEdges=@(0,252,430,600,780,992)
      $cx=[Math]::Max(0,$c*$w-24); $cy=$rowEdges[$r]
      $cw=[Math]::Min($sheet.PixelWidth,$c*$w+$w+24)-$cx; $ch=$rowEdges[$r+1]-$cy
    }
    if ($file -eq 'nectar-sequence.png') {
      # Extended tongues cross the nominal cell edge. Keep the full drinking pose.
      $cx=[Math]::Max(0,$c*$w-12)
      $cw=[Math]::Min($sheet.PixelWidth,($c+1)*$w+40)-$cx
    }
    $crop=[System.Windows.Media.Imaging.CroppedBitmap]::new($sheet,[System.Windows.Int32Rect]::new($cx,$cy,$cw,$ch))
    $bitmap=[System.Windows.Media.Imaging.FormatConvertedBitmap]::new($crop,[System.Windows.Media.PixelFormats]::Bgra32,$null,0)
    $pixels=New-Object byte[] ($cw*$ch*4); $bitmap.CopyPixels($pixels,$cw*4,0)
    if ($file -eq 'branch-preen-v6.png') {
      # The reference has a baked-in checkerboard; its neutral light squares are not plumage.
      [PetPixels]::ClearChecker($pixels)
    }
    $bounds=[PetPixels]::Bounds($pixels,$cw,$ch)
    if ($file -eq 'nectar-sequence.png') {
      # The tongue is red too. Exclude it from the throat-based body anchor.
      $anchorPixels=[byte[]]$pixels.Clone()
      for ($ay=0;$ay -lt $ch;$ay++) { for ($ax=[int]($cw*.80);$ax -lt $cw;$ax++) { $anchorPixels[($ay*$cw+$ax)*4+3]=0 } }
      $body=[PetPixels]::Body($anchorPixels,$cw,$ch)
    } else { $body=[PetPixels]::Body($pixels,$cw,$ch) }
    [pscustomobject]@{ Pixels=$pixels; Bounds=$bounds; Body=$body; Width=$cw; Height=$ch; Row=$r }
  } })
  $metrics=@($cells | Where-Object { $_.Body[2] -gt 0 } | ForEach-Object { $_.Body[2] } | Sort-Object)
  $median=$metrics[[int][Math]::Floor($metrics.Count/2)]
  if ($file -eq 'flight-cycle-v4.png') {
    foreach ($cell in $cells) {
      if ($cell.Body[2] -gt 0) { $cell.Body[1]+=($median-$cell.Body[2])*.75 }
    }
  }
  # One scale per atlas. The throat is a body-size landmark, independent of wing span.
  $scale=20.5/$median
  $limit=0.0
  foreach ($cell in $cells) {
    $b=$cell.Bounds; $a=$cell.Body
    $limit=[Math]::Max($limit,[Math]::Max([Math]::Max([Math]::Abs($b[0]-$a[0]),[Math]::Abs($b[2]-$a[0])),[Math]::Max([Math]::Abs($b[1]-$a[1]),[Math]::Abs($b[3]-$a[1]))))
  }
  $scale=[Math]::Min($scale,120.0/$limit)
  if ($file -eq 'flight-fullstroke-v4.png') {
    $scale=20.5/$median
    foreach($cell in $cells){
      $anchorX=if($cell.Row -in @(0,3,4)){140.0}else{128.0}; $a=$cell.Body; $b=$cell.Bounds
      $constraints=@(@(($a[0]-$b[0]),($anchorX-4)),@(($b[2]-$a[0]),(252-$anchorX)),@(($a[1]-$b[1]),124),@(($b[3]-$a[1]),124))
      foreach($pair in $constraints){if($pair[0] -gt 0){$scale=[Math]::Min($scale,$pair[1]/$pair[0])}}
    }
  }
  if (-not $script:atlasMetrics) { $script:atlasMetrics=@{} }
  $script:atlasMetrics[$file]=[pscustomobject]@{ Scale=$scale; BodySize=$median*$scale; Radius=$limit*$scale }
  return ,@(foreach ($cell in $cells) {
    [PetPixels]::Palette($cell.Pixels,$palette)
    $clean=[System.Windows.Media.Imaging.BitmapSource]::Create($cell.Width,$cell.Height,96,96,[System.Windows.Media.PixelFormats]::Bgra32,$null,$cell.Pixels,$cell.Width*4)
    $visual=[System.Windows.Media.DrawingVisual]::new(); [System.Windows.Media.RenderOptions]::SetBitmapScalingMode($visual,[System.Windows.Media.BitmapScalingMode]::HighQuality)
    $anchorX=if($file -eq 'flight-fullstroke-v4.png' -and $cell.Row -in @(0,3,4)){140.0}else{128.0}
    $dc=$visual.RenderOpen(); $dc.DrawImage($clean,[System.Windows.Rect]::new($anchorX-$cell.Body[0]*$scale,128-$cell.Body[1]*$scale,$cell.Width*$scale,$cell.Height*$scale)); $dc.Close()
    $result=[System.Windows.Media.Imaging.RenderTargetBitmap]::new(256,256,96,96,[System.Windows.Media.PixelFormats]::Pbgra32); $result.Render($visual); $result.Freeze(); $result
  })
}

function Get-BirdFrames([string]$paletteName) {
  if (-not $script:directionFrames.ContainsKey($paletteName)) {
    $all=Read-PoseAtlas 'flight-fullstroke-v4.png' 4 5 $paletteName
    $script:directionFrames[$paletteName]=@{ Right=@($all[0],$all[0],$all[1],$all[1],$all[2],$all[2],$all[3],$all[3]); Up=@($all[4],$all[4],$all[5],$all[5],$all[6],$all[6],$all[7],$all[7]); Down=@($all[8],$all[8],$all[9],$all[9],$all[10],$all[10],$all[11],$all[11]); UpDiagonal=@($all[12],$all[12],$all[13],$all[13],$all[14],$all[14],$all[15],$all[15]); DownDiagonal=@($all[16],$all[16],$all[17],$all[17],$all[18],$all[18],$all[19],$all[19]) }
  }
  return ,$script:directionFrames[$paletteName].Right
}

function Initialize-Refinements {
  $script:statePoses=@{}
  $script:washPoses=@{}
  foreach ($paletteName in @('Ruby-throated',"Anna's",'Rufous','Violet-crowned','Black-chinned')) { $script:washPoses[$paletteName]=Read-PoseAtlas 'bath-cycle-v4.png' 4 2 $paletteName }
  foreach ($paletteName in @('Ruby-throated',"Anna's",'Rufous','Violet-crowned','Black-chinned')) { $script:statePoses[$paletteName]=Read-PoseAtlas 'quiet-bath-poses.png' 4 2 $paletteName }
  $script:sleepSprite=$script:statePoses[$script:companionSettings.Palette][4]
  $script:restSprite=$script:statePoses[$script:companionSettings.Palette][5]
  $script:bathFrames=@($script:washPoses[$script:companionSettings.Palette])
  [System.Windows.Media.RenderOptions]::SetBitmapScalingMode($bird,[System.Windows.Media.BitmapScalingMode]::HighQuality)
  [System.Windows.Media.RenderOptions]::SetBitmapScalingMode($script:bathActor,[System.Windows.Media.BitmapScalingMode]::HighQuality)
  $script:bathActor.Width=$bird.Width; $script:bathActor.Height=$bird.Height
  $script:waterFrames=@(foreach ($frame in $script:waterFrames) { [System.Windows.Media.Imaging.CroppedBitmap]::new($frame,[System.Windows.Int32Rect]::new(107,0,54,$frame.PixelHeight)) })
  $script:branch=[System.Windows.Controls.Canvas]::new(); $script:branch.Width=128; $script:branch.Height=36; $script:branch.IsHitTestVisible=$false
  foreach ($segment in @(@(3,17,114,12,'#442D24'),@(8,17,102,5,'#A8784B'),@(91,5,8,16,'#69422D'),@(70,11,23,6,'#856039'),@(12,24,14,4,'#714628'),@(92,0,8,7,'#48753B'))) {
    $pixel=[System.Windows.Shapes.Rectangle]::new(); $pixel.Width=$segment[2]; $pixel.Height=$segment[3]; $pixel.Fill=[System.Windows.Media.BrushConverter]::new().ConvertFromString($segment[4]); Set-Position $pixel $segment[0] $segment[1]; $script:branch.Children.Add($pixel) | Out-Null
  }
  $script:branch.Visibility='Collapsed'; $canvas.Children.Add($script:branch) | Out-Null; [System.Windows.Controls.Panel]::SetZIndex($script:branch,8)
  $script:butterflyPalettes=@()
  foreach ($color in @('#EE8240','#66AFFF','#B889E9','#E89BBB')) { $script:butterflyPalettes+=,@((Tint-NatureSprite $script:butterflyFrames[0] $color),(Tint-NatureSprite $script:butterflyFrames[1] $color)) }
  $script:leafFrames=@(foreach ($color in @('#D44438','#EA7E26','#E7C443','#762D39','#F6A55E','#B58D63')) { Tint-NatureSprite (Get-PlaySprite 2 0) $color })
  $script:lastClick=[datetime]::MinValue; $script:doubleClick=$false; $script:restMenuState=$null
  Set-PetAppearance $script:companionSettings.SizeIndex $script:companionSettings.Palette
}

function Tint-NatureSprite($source,[string]$hex) {
  $color=[System.Windows.Media.ColorConverter]::ConvertFromString($hex)
  $bitmap=[System.Windows.Media.Imaging.FormatConvertedBitmap]::new($source,[System.Windows.Media.PixelFormats]::Bgra32,$null,0)
  $stride=$bitmap.PixelWidth*4; $pixels=New-Object byte[] ($stride*$bitmap.PixelHeight); $bitmap.CopyPixels($pixels,$stride,0)
  [PetPixels]::Tint($pixels,$color.B,$color.G,$color.R)
  $result=[System.Windows.Media.Imaging.BitmapSource]::Create($bitmap.PixelWidth,$bitmap.PixelHeight,96,96,[System.Windows.Media.PixelFormats]::Bgra32,$null,$pixels,$stride); $result.Freeze(); return $result
}

function Get-SleepPalette($source,[string]$palette) {
  $bitmap=[System.Windows.Media.Imaging.FormatConvertedBitmap]::new($source,[System.Windows.Media.PixelFormats]::Bgra32,$null,0)
  $stride=$bitmap.PixelWidth*4; $pixels=New-Object byte[] ($stride*$bitmap.PixelHeight); $bitmap.CopyPixels($pixels,$stride,0)
  [PetPixels]::Palette($pixels,$palette)
  $result=[System.Windows.Media.Imaging.BitmapSource]::Create($bitmap.PixelWidth,$bitmap.PixelHeight,96,96,[System.Windows.Media.PixelFormats]::Bgra32,$null,$pixels,$stride); $result.Freeze(); return $result
}

function Set-PetAppearance([int]$sizeIndex,[string]$paletteName) {
  $script:companionSettings.SizeIndex=$sizeIndex; $script:companionSettings.Palette=$paletteName; $script:companionSettings.PetSize=@(120.8,181.6,241.6)[$sizeIndex]
  $bird.Width=$script:companionSettings.PetSize; $bird.Height=$script:companionSettings.PetSize
  $fit=($screens | ForEach-Object { [Math]::Min($_.Bounds.Width,$_.Bounds.Height) } | Measure-Object -Maximum).Maximum
  if ($bird.Width -gt $fit) { $bird.Width=$fit; $bird.Height=$fit }
  $script:sleepSprite=$script:statePoses[$paletteName][4]; $script:restSprite=$script:statePoses[$paletteName][5]; $script:bathFrames=@($script:washPoses[$paletteName])
  if($script:branchPoses.ContainsKey($paletteName)){$script:restSprite=$script:branchPoses[$paletteName].neutral;$script:sleepSprite=$script:branchPoses[$paletteName].sleep[7]}
  $script:bathActor.Width=$bird.Width; $script:bathActor.Height=$bird.Height
  $waterfall.Width=$bird.Width*0.95*0.7
  $spider.Width=$bird.Width*2/1.5; $spider.Height=$bird.Height*1.6/1.5; $web.Width=$bird.Width*1.15; $web.Height=$bird.Height*1.15
  Set-Position $bird ([Math]::Max(0,[Math]::Min($window.Width-$bird.Width,[System.Windows.Controls.Canvas]::GetLeft($bird)))) ([Math]::Max(0,[Math]::Min($window.Height-$bird.Height,[System.Windows.Controls.Canvas]::GetTop($bird))))
  foreach ($cloud in $script:clouds) { $canvas.Children.Remove($cloud.Element) }; $script:clouds.Clear()
  if ($script:birdRuntime.State -eq 'sleeping') { Place-SleepingBird }
  if ($script:birdRuntime.State -eq 'resting') { Place-RestBranch }
  Update-BirdPose 0
  Update-PetBirdIcon
}

function Add-RefinementMenus {
  $script:livePreviewImages=[Collections.Generic.List[System.Drawing.Image]]::new()
  $rest=[System.Windows.Controls.MenuItem]::new(); $rest.Header='Rest'; $rest.Add_Click({ Start-Rest }); $menu.Items.Insert($menu.Items.Count-1,$rest)
  $script:wakeItem=[System.Windows.Controls.MenuItem]::new(); $script:wakeItem.Header='Wake up'; $script:wakeItem.Visibility='Collapsed'; $script:wakeItem.Add_Click({ Wake-Pet }); $menu.Items.Insert($menu.Items.Count-1,$script:wakeItem)
  $trayRest=[System.Windows.Forms.ToolStripMenuItem]::new('Rest'); $trayRest.Add_Click({ Start-Rest }); $trayMenu.Items.Insert($trayMenu.Items.Count-1,$trayRest)
  $script:trayWake=[System.Windows.Forms.ToolStripMenuItem]::new('Wake up'); $script:trayWake.Available=$false; $script:trayWake.Add_Click({ Wake-Pet }); $trayMenu.Items.Insert($trayMenu.Items.Count-1,$script:trayWake)
  foreach ($category in @('Size','Color')) {
    $context=[System.Windows.Controls.MenuItem]::new(); $context.Header=$category
    $trayCategory=[System.Windows.Forms.ToolStripMenuItem]::new($category)
    $choices=if ($category -eq 'Size') { @('Small','Medium','Large') } else { @('Ruby-throated',"Anna's",'Rufous','Violet-crowned','Black-chinned') }
    for ($i=0;$i -lt $choices.Count;$i++) {
      $entry=[System.Windows.Controls.MenuItem]::new(); $entry.Header=$choices[$i]; $entry.Tag=[pscustomobject]@{ Category=$category; Index=$i; Value=$choices[$i] }
      $entry.Add_Click({ param($sender,$eventArgs) if ($sender.Tag.Category -eq 'Size') { Set-PetAppearance $sender.Tag.Index $script:companionSettings.Palette } else { Set-PetAppearance $script:companionSettings.SizeIndex $sender.Tag.Value } })
      $context.Items.Add($entry) | Out-Null
      $trayEntry=[System.Windows.Forms.ToolStripMenuItem]::new($choices[$i]); $trayEntry.Tag=$entry.Tag
      $trayEntry.Add_Click({ param($sender,$eventArgs) if ($sender.Tag.Category -eq 'Size') { Set-PetAppearance $sender.Tag.Index $script:companionSettings.Palette } else { Set-PetAppearance $script:companionSettings.SizeIndex $sender.Tag.Value } })
      $trayCategory.DropDownItems.Add($trayEntry) | Out-Null
      if ($category -eq 'Color') {
        $preview=New-PetImage $script:paletteFrames[$choices[$i]][0] 40 40; $entry.Icon=$preview
        $encoder=[System.Windows.Media.Imaging.PngBitmapEncoder]::new(); $encoder.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($preview.Source)); $stream=[IO.MemoryStream]::new(); $encoder.Save($stream); $stream.Position=0
        $decoded=[System.Drawing.Bitmap]::new($stream); $thumbnail=[System.Drawing.Bitmap]::new($decoded,[System.Drawing.Size]::new(32,32)); $decoded.Dispose(); $stream.Dispose(); $trayEntry.Image=$thumbnail; $script:livePreviewImages.Add($thumbnail)
        $trayCategory.DropDown.ImageScalingSize=[System.Drawing.Size]::new(32,32)
      }
    }
    $menu.Items.Insert($menu.Items.Count-1,$context); $trayMenu.Items.Insert($trayMenu.Items.Count-1,$trayCategory)
  }
  Update-RestMenus
  $window.Add_Closed({ foreach ($thumbnail in $script:livePreviewImages) { $thumbnail.Dispose() } })
}

function Update-RestMenus {
  if (-not $script:wakeItem) { return }
  $resting=$script:birdRuntime.State -eq 'resting'
  $script:wakeItem.Visibility=if ($resting) { 'Visible' } else { 'Collapsed' }; $script:trayWake.Available=$resting
  foreach ($entry in $menu.Items) { $entry.IsEnabled=(-not $resting -or $entry.Header -in @('Wake up','Size','Color','Change appearance','Bye bye')) }
  foreach ($entry in $trayMenu.Items) { if ($entry -ne $trayHeader) { $entry.Enabled=(-not $resting -or $entry.Text -in @('Wake up','Size','Color','Change appearance','Bye bye')) } }
}

function Place-RestBranch {
  $script:branch.RenderTransform=[System.Windows.Media.ScaleTransform]::new($bird.Width*.65/128,$bird.Width*.65/128)
  Set-Position $script:branch ([System.Windows.Controls.Canvas]::GetLeft($bird)+$bird.Width*.175) ([System.Windows.Controls.Canvas]::GetTop($bird)+$bird.Height*(178.0/256-17.0*.65/128))
  $script:branch.Visibility='Visible'
}

function Start-Rest {
  End-ItemDrag $false
  Stop-FlowerBee; Stop-GrowingGarden
  Reset-Counterattack
  $script:spiderActive=$false; $spider.Visibility='Collapsed'; $web.Visibility='Collapsed'; $nest.Visibility='Collapsed'
  $waterfall.Visibility='Collapsed'; $script:bathActor.Visibility='Collapsed'; $script:bath=$null; $bird.Opacity=1
  if ($script:gift) { $canvas.Children.Remove($script:gift.Element); $script:gift=$null }
  foreach ($actor in $script:playSprites) { $canvas.Children.Remove($actor.Element) }; $script:playSprites.Clear()
  foreach ($food in $script:foodItems) { $canvas.Children.Remove($food.Element) }; $script:foodItems.Clear()
  foreach ($cloud in $script:clouds) { $canvas.Children.Remove($cloud.Element) }; $script:clouds.Clear()
  $script:cursorVisit=$null; $script:birdRuntime.State='resting'; $script:birdRuntime.StateUntil=[datetime]::MaxValue
  $script:restMode=$true; Start-BranchRoutine 'neutral' 'rest'; Update-BirdPose 0; Update-RestMenus
}

function Wake-Pet {
  if (-not $script:restMode -and $script:birdRuntime.State -ne 'resting') { return }
  if($script:branchRoutine -and $script:branchRoutine.Kind -eq 'sleep' -and -not $script:branchRoutine.Waking){
    $script:branchRoutine.Waking=$true; $script:branchRoutine.Born=$script:desktopContext.Clock.ElapsedMilliseconds; return
  }
  $script:restMode=$false; Stop-BranchRoutine
  $script:branch.Visibility='Collapsed'; Show-State 'idle' ''; $script:birdRuntime.StateUntil=[datetime]::MaxValue
  $now=Get-Date; $script:nextSparkle=$now.AddSeconds(20); $script:nextCursorVisit=$now.AddSeconds(20)
  $script:nextWaterfall=$now.AddMinutes(5); $script:nextSpider=$now.AddMinutes(10); $script:nextNap=$now.AddSeconds(90); $script:nextPlay=$now.AddMinutes(2); $script:nextNatureVisit=$now.AddSeconds(90)
  Choose-RoamTarget; $script:birdRuntime.HoverUntil=[datetime]::MinValue; Update-RestMenus
}

function Handle-PetClick {
  if ($script:spiderActive) { if ($script:spiderPhase -eq 'pursuit') { Start-Counterattack }; return }
  if ($script:birdRuntime.State -eq 'resting') { Wake-Pet; return }
  if ($script:doubleClick) { Start-Rest; return }
  Add-PetCloud 'Hearts'; Add-PetCloud 'Stars'
}

function Begin-PetDrag {
  if($script:restMode){$script:birdRuntime.Dragging=$true;$script:birdRuntime.State='resting';$script:birdRuntime.StateUntil=[datetime]::MaxValue;Place-RestBranch;Update-RestMenus;return}
  Stop-BranchRoutine
  $script:branch.Visibility='Collapsed'
  $nest.Visibility='Collapsed'; $script:birdRuntime.Dragging=$true; $script:birdRuntime.StateUntil=[datetime]::MaxValue; Show-State 'flapping' ''
}

function Update-BirdPose([int]$frameIndex) {
  $desired=$script:direction+':'+$script:mirrorDirection
  if ($script:pendingPose -ne $desired) { $script:pendingPose=$desired; $script:pendingPoseAt=[Environment]::TickCount }
  if (-not $script:displayDirection -or [Environment]::TickCount-$script:pendingPoseAt -ge 60) {
    $script:displayDirection=$script:direction; $script:displayMirror=$script:mirrorDirection
  }
  # Keep an angle near a sector boundary from flickering between two models.
  ([System.Windows.Media.ScaleTransform]$bird.RenderTransform).ScaleX=$script:displayMirror
  if ($script:branchRoutine) { $bird.Source=Get-BranchRoutinePose; ([System.Windows.Media.ScaleTransform]$bird.RenderTransform).ScaleX=1 }
  elseif ($script:birdRuntime.State -eq 'sleeping') { $bird.Source=$script:sleepSprite }
  elseif ($script:birdRuntime.State -eq 'resting') { $bird.Source=$script:restSprite }
  elseif ($script:birdRuntime.State -eq 'nesting') { $bird.Source=$script:restSprite }
  elseif ($script:birdRuntime.State -in @('drinking','garden-drinking')) {
    $bird.Source=Get-NectarFlappingPose $frameIndex
    ([System.Windows.Media.ScaleTransform]$bird.RenderTransform).ScaleX=$script:nectarMirror
  }
  else { $bird.Source=$script:directionFrames[$script:companionSettings.Palette][$script:displayDirection][$frameIndex%8] }
  if ($script:spiderPhase -in @('counter','feathered')) { $bird.Source=Get-RedBirdFrame $bird.Source }
  $bird.Source=Get-StyledBirdFrame $bird.Source
}

function Update-WindowAvoidance {
  if ($script:companionSettings.FlightMode -eq 'Active') { $script:activeRect=$null; return }
  if ($SmokeTest -or (Get-Date) -lt $script:nextWindowPoll) { return }
  $script:nextWindowPoll=(Get-Date).AddMilliseconds(250)
  $handle=[OverlayNative]::GetForegroundWindow()
  if ($handle -ne [IntPtr]::Zero -and $handle -ne $script:handle) { $script:lastExternalHandle=$handle }
  $rect=New-Object OverlayNative+RECT
  if ([OverlayNative]::IsIconic($script:lastExternalHandle) -or -not [OverlayNative]::GetWindowRect($script:lastExternalHandle,[ref]$rect) -or $rect.Right-$rect.Left -lt 100) { $script:activeRect=$null; return }
  $script:activeRect=[System.Windows.Rect]::new($rect.Left/$script:dpiScale-$left,$rect.Top/$script:dpiScale-$top,($rect.Right-$rect.Left)/$script:dpiScale,($rect.Bottom-$rect.Top)/$script:dpiScale)
}

function Get-SafeFlightTarget([double]$x,[double]$y) {
  $screenPoint=Get-ScreenPoint $x $y $bird.Width $bird.Height; $x=$screenPoint[0]; $y=$screenPoint[1]
  $rect=$script:activeRect
  if (-not $rect -or $script:companionSettings.FlightMode -eq 'Active' -or $script:birdRuntime.State -eq 'washing') { return ,@($x,$y) }
  $blocked=[System.Windows.Rect]::new($rect.X-$bird.Width-6,$rect.Y-$bird.Height-6,$rect.Width+$bird.Width+12,$rect.Height+$bird.Height+12)
  if (-not $blocked.Contains([System.Windows.Point]::new($x,$y))) { return ,@($x,$y) }
  $candidates=@(@(($blocked.Left-1),$y),@(($blocked.Right+1),$y),@($x,($blocked.Top-1)),@($x,($blocked.Bottom+1)))
  $valid=@($candidates | Where-Object { Test-ScreenCoverage $_[0] $_[1] $bird.Width $bird.Height })
  if ($valid.Count -gt 0) { return ,($valid | Sort-Object { [Math]::Abs($_[0]-$x)+[Math]::Abs($_[1]-$y) } | Select-Object -First 1) }
  # A maximized single-monitor window has no free perimeter. Use the screen edge.
  return ,(Get-ScreenPoint 0 $y $bird.Width $bird.Height)
}

function Choose-RoamTarget {
  $display=$screens[$script:desktopContext.Random.Next($screens.Count)].Bounds
  $x=$display.Left-$left+$script:desktopContext.Random.NextDouble()*[Math]::Max(0,$display.Width-$bird.Width)
  $y=$display.Top-$top+$script:desktopContext.Random.NextDouble()*[Math]::Max(0,$display.Height-$bird.Height)
  $target=Get-SafeFlightTarget $x $y; $script:birdRuntime.TargetX=$target[0]; $script:birdRuntime.TargetY=$target[1]
}

function Test-FlightSegment($rect,[double]$ax,[double]$ay,[double]$bx,[double]$by) {
  $low=0.0; $high=1.0
  foreach ($axis in @(@($ax,($bx-$ax),$rect.Left,$rect.Right),@($ay,($by-$ay),$rect.Top,$rect.Bottom))) {
    if ([Math]::Abs($axis[1]) -lt 0.0001) { if ($axis[0] -le $axis[2] -or $axis[0] -ge $axis[3]) { return $false }; continue }
    $a=($axis[2]-$axis[0])/$axis[1]; $b=($axis[3]-$axis[0])/$axis[1]
    $low=[Math]::Max($low,[Math]::Min($a,$b)); $high=[Math]::Min($high,[Math]::Max($a,$b))
    if ($low -ge $high) { return $false }
  }
  return $true
}

function Get-FlightWaypoint([double]$bx,[double]$by,[double]$x,[double]$y) {
  $safe=Get-SafeFlightTarget $x $y; $x=$safe[0]; $y=$safe[1]
  if (-not $script:activeRect -or $script:companionSettings.FlightMode -eq 'Active' -or $script:birdRuntime.State -eq 'washing') { return ,@($x,$y) }
  $rect=$script:activeRect
  $blocked=[System.Windows.Rect]::new($rect.X-$bird.Width-6,$rect.Y-$bird.Height-6,$rect.Width+$bird.Width+12,$rect.Height+$bird.Height+12)
  if ($blocked.Contains([System.Windows.Point]::new($bx,$by))) {
    $perimeter=Get-SafeFlightTarget $bx $by
    if ([Math]::Abs($perimeter[0]-$bx)+[Math]::Abs($perimeter[1]-$by) -lt .01) { return ,@($x,$y) }
    return ,$perimeter
  }
  if (-not (Test-FlightSegment $blocked $bx $by $x $y)) { return ,@($x,$y) }
  $corners=@(@(($blocked.Left-2),($blocked.Top-2)),@(($blocked.Right+2),($blocked.Top-2)),@(($blocked.Right+2),($blocked.Bottom+2)),@(($blocked.Left-2),($blocked.Bottom+2)))
  $visible=@($corners | Where-Object { (Test-ScreenCoverage $_[0] $_[1] $bird.Width $bird.Height) -and -not (Test-FlightSegment $blocked $bx $by $_[0] $_[1]) })
  if ($visible.Count -gt 0) {
    return ,($visible | Sort-Object { [Math]::Sqrt([Math]::Pow($_[0]-$bx,2)+[Math]::Pow($_[1]-$by,2))+[Math]::Sqrt([Math]::Pow($_[0]-$x,2)+[Math]::Pow($_[1]-$y,2)) } | Select-Object -First 1)
  }
  return ,@($bx,$by)
}

function Assert-Refinement([bool]$condition,[string]$message) { if (-not $condition) { throw $message } }

function Start-InteractionTest {
  $script:testStep=0; $script:testOriginalSize=$script:companionSettings.SizeIndex
  $script:interactionTestTimer=[System.Windows.Threading.DispatcherTimer]::new(); $script:interactionTestTimer.Interval=[TimeSpan]::FromSeconds(1.2)
  $script:interactionTestTimer.Add_Tick({ param($sender,$eventArgs)
    switch ($script:testStep) {
      0 {
        Assert-Refinement ($script:birdRuntime.EatenCount -eq 3) 'Food pickup regression.'
        $appearanceMenu=@($menu.Items | Where-Object Header -eq 'Change appearance')[0]; $appearanceMenu.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.MenuItem]::ClickEvent))
        $originalName=$script:companionSettings.PetName
        $choices=$script:appearanceWindow.Tag; $choices.Size.SelectedIndex=1; $choices.Palettes.SelectedIndex=1; $choices.Mode.SelectedIndex=0; $choices.Style.SelectedIndex=1; $choices.Name.Text='Milo'
        $choices.Apply.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.Button]::ClickEvent))
        Assert-Refinement ($script:companionSettings.SizeIndex -eq 1 -and $script:companionSettings.Palette -eq "Anna's" -and $script:companionSettings.FlightMode -eq 'Active') 'Appearance window Apply failed.'
        Assert-Refinement ($script:companionSettings.BirdStyle -eq 'Retro Pixel' -and $script:companionSettings.PetName -eq 'Milo' -and $script:tray.Text -like 'Milo*' -and $bird.Source.PixelWidth -eq 48) 'Live style or name editing failed.'
        foreach($pose in @($script:sleepSprite,$script:restSprite,$script:bathFrames[0],$script:nectarPoses[$script:companionSettings.Palette][4])){Assert-Refinement ((Get-StyledBirdFrame $pose).PixelWidth -eq 48) 'A bird state did not use the pixel renderer.'}
        Assert-Refinement ([Windows.Media.RenderOptions]::GetBitmapScalingMode($bird) -eq [Windows.Media.BitmapScalingMode]::NearestNeighbor) 'Retro pixels are blurred.'
        Save-NectarDetail
        Set-BirdStyle 'Crystal'; $script:companionSettings.PetName=$originalName
        Assert-Refinement ($bird.Source.PixelWidth -eq 256) 'Crystal rendering was not restored.'
        [Console]::WriteLine('PASS: name, size, palette, flight mode and style are editable; all bird states use the selected renderer.')
        Set-FlightMode 'Not-disturb'; Test-CompanionControls; Test-GardenActivities
        foreach ($size in 0..2) { foreach ($paletteName in @('Ruby-throated',"Anna's",'Rufous','Violet-crowned','Black-chinned')) {
          Set-PetAppearance $size $paletteName
          Assert-Refinement ($bird.Width -eq @(120.8,181.6,241.6)[$size]) 'Size was not reduced by twenty percent.'
          Assert-Refinement ($script:sleepSprite.PixelWidth -eq 256 -and $script:bathActor.Width -eq $bird.Width -and $script:bathFrames.Count -eq 8 -and (Get-BirdFrames $paletteName).Count -eq 8) 'Pose dimensions differ.'
          foreach ($atlasName in @('flight-fullstroke-v4.png','bath-cycle-v4.png','quiet-bath-poses.png')) {
            Assert-Refinement ([Math]::Abs($script:atlasMetrics[$atlasName].BodySize-20.5) -lt .01) 'Atlas body calibration differs.'
          }
          foreach ($pose in @($script:directionFrames[$paletteName].Right[0],$script:sleepSprite)+$script:bathFrames) {
            $bitmap=[System.Windows.Media.Imaging.FormatConvertedBitmap]::new($pose,[System.Windows.Media.PixelFormats]::Bgra32,$null,0); $bytes=New-Object byte[] (256*256*4); $bitmap.CopyPixels($bytes,1024,0)
            $bounds=[PetPixels]::VisibleBounds($bytes,256,256); $extent=[Math]::Max($bounds[2]-$bounds[0]+1,$bounds[3]-$bounds[1]+1)
            Assert-Refinement ($extent -gt 30 -and $extent -le 250) ('Empty or clipped pose: {0}, extent {1}.' -f $paletteName,$extent)
          }
        } }
        Set-PetAppearance $script:testOriginalSize 'Ruby-throated'
        Test-WaterfallFish
        Test-BranchRoutines
        Test-FlowerBee
        Test-ItemDragging
        Test-AnimalMenu
        $script:spiderActive=$true; Assert-Refinement ((Get-PetSpeed) -eq 300) 'Normal escape must be catchable.'; $script:spiderActive=$false
        $script:nextSparkle=(Get-Date).AddSeconds(20); foreach ($cloud in $script:clouds) { $canvas.Children.Remove($cloud.Element) }; $script:clouds.Clear()
        Add-PetCloud 'Hearts'; Add-PetCloud 'Stars'
        Assert-Refinement ($script:clouds[0].Element.Children.Count -eq 1) 'Effect density was not reduced.'
      }
      1 { Save-PrototypeScene 'preview-quiet-effects'; Give-Lavender; Assert-Refinement ($script:gift.Element.Width -eq 225 -and $script:gift.Element.Height -eq 315) 'Lavender dimensions are incorrect.'; $script:gift.X=[System.Windows.Controls.Canvas]::GetLeft($bird)+$bird.Width*.76-$script:gift.Element.Width*.5; $script:gift.Y=[System.Windows.Controls.Canvas]::GetTop($bird)+$bird.Height*.44-$script:gift.Element.Height*.25; Set-Position $script:gift.Element $script:gift.X $script:gift.Y }
      2 {
        Test-NectarVisits
        Assert-Refinement ($script:birdRuntime.State -eq 'drinking' -and $script:gift -and $script:flowerVisits -eq 0) 'The bird did not start drinking.'
        Update-NectarVisit ($script:nectarBorn+4999)
        Assert-Refinement ($script:birdRuntime.State -eq 'drinking' -and $script:gift) 'Nectar drinking ended before five seconds.'
        Save-PrototypeScene 'preview-nectar-visit'
        Save-NectarDetail
        Update-NectarVisit ($script:nectarBorn+5000)
        Assert-Refinement ($script:flowerVisits -eq 1 -and -not $script:gift) 'Nectar drinking did not finish at five seconds.'
        Start-NaturePlay 'Butterflies'; Assert-Refinement ($script:playSprites.Count -eq 9 -and $script:butterflyPalettes.Count -eq 4) 'Butterfly count or colors are incorrect.'
        for ($i=0;$i -lt $script:playSprites.Count;$i++) { $script:playSprites[$i].X=$window.Width/2-220+$i*55; $script:playSprites[$i].Y=$window.Height/2-180 }
      }
      3 { Save-PrototypeScene 'preview-color-butterflies'; Start-NaturePlay 'Leaves'; Assert-Refinement ($script:leafFrames.Count -eq 6 -and $script:playSprites.Count -eq 18) 'Leaf colors or count are incorrect.'; for ($i=0;$i -lt $script:playSprites.Count;$i++) { $script:playSprites[$i].X=$window.Width/2-200+($i%6)*65; $script:playSprites[$i].Y=$window.Height/2-200+[Math]::Floor($i/6)*65 } }
      4 { Save-PrototypeScene 'preview-color-leaves'; Start-Nest }
      5 { Assert-Refinement ($bird.Source -eq $script:restSprite) 'Nest wings are not still.'; Show-State 'sleeping' ''; $script:birdRuntime.StateUntil=(Get-Date).AddSeconds(15) }
      6 {
        Save-PrototypeScene 'preview-consistent-sleep'; Assert-Refinement ($nest.Visibility -eq 'Visible' -and $script:branchRoutine.Kind -eq 'sleep') 'Animated sleep or nest is missing.'
        Begin-PetDrag; Assert-Refinement ($nest.Visibility -eq 'Collapsed') 'Dragging did not remove the nest.'; $script:birdRuntime.Dragging=$false
        $script:doubleClick=$true; Handle-PetClick; $script:doubleClick=$false
        Assert-Refinement ($script:birdRuntime.State -eq 'resting' -and $script:wakeItem.Visibility -eq 'Visible' -and $script:trayWake.Available) 'Double-click Rest or Wake up menu failed.'
        $script:restX=[System.Windows.Controls.Canvas]::GetLeft($bird); $script:restY=[System.Windows.Controls.Canvas]::GetTop($bird)
        $script:nextWaterfall=$script:nextSpider=$script:nextPlay=$script:nextNap=$script:nextSparkle=$script:nextNatureVisit=$script:nextCursorVisit=(Get-Date).AddSeconds(-1)
        Feed 'Fruit'; Give-Lavender; Start-Spider; Start-Waterfall; Start-NaturePlay 'Leaves'; Start-Nest
      }
      7 {
        Assert-Refinement ($script:birdRuntime.State -eq 'resting' -and $script:foodItems.Count -eq 0 -and $script:playSprites.Count -eq 0 -and $script:clouds.Count -eq 0 -and -not $script:spiderActive -and -not $script:bath) 'Events interrupted Rest.'
        Assert-Refinement ([System.Windows.Controls.Canvas]::GetLeft($bird) -eq $script:restX -and [System.Windows.Controls.Canvas]::GetTop($bird) -eq $script:restY) 'Resting bird moved.'
        Save-PrototypeScene 'preview-rest'; Handle-PetClick
        if($script:branchRoutine -and $script:branchRoutine.Waking){Update-BranchRoutines ($script:branchRoutine.Born+960)}
        Assert-Refinement ($script:birdRuntime.State -ne 'resting' -and $script:wakeItem.Visibility -eq 'Collapsed' -and -not $script:trayWake.Available) 'Single-click wake failed.'
        $savedTestFlag=$SmokeTest
        try { $SmokeTest=$false; $script:nextWindowPoll=[datetime]::MinValue; Update-WindowAvoidance } finally { $SmokeTest=$savedTestFlag }
        $script:activeRect=[System.Windows.Rect]::new(400,250,600,500)
        $safe=Get-SafeFlightTarget 600 400
        Assert-Refinement ($safe.Count -eq 2 -and -not $script:activeRect.IntersectsWith([System.Windows.Rect]::new($safe[0],$safe[1],$bird.Width,$bird.Height))) 'Window target avoidance failed.'
        $waypoint=Get-FlightWaypoint 80 400 1300 400
        $blocked=[System.Windows.Rect]::new(400-$bird.Width-6,250-$bird.Height-6,600+$bird.Width+12,500+$bird.Height+12)
        Assert-Refinement (-not (Test-FlightSegment $blocked 80 400 $waypoint[0] $waypoint[1])) 'Window route crosses the work area.'
        $script:activeRect=$null; Start-Waterfall; Set-Position $bird $script:bath.X $script:bath.Y
      }
      8 {
        Assert-Refinement ($script:bath.Stage -eq 'splash' -and $script:bath.Entries -eq 1) 'Bath did not enter once.'
        Assert-Refinement (@($screens | Where-Object { $_.Bounds.Height -eq $waterfall.Height -and $_.Bounds.Top-$top -eq [System.Windows.Controls.Canvas]::GetTop($waterfall) }).Count -gt 0) 'Waterfall is not full monitor height.'
        Assert-Refinement ($waterfall.Visibility -eq 'Visible' -and $script:bathActor.Width -eq $bird.Width -and $script:bathActor.Height -eq $bird.Height) 'Bath size or full-height water is incorrect.'
        Save-PrototypeScene 'preview-full-height-waterfall'; $script:bath.Born=$script:desktopContext.Clock.ElapsedMilliseconds-9000
        Assert-Refinement ($script:splashLayer.Visibility -eq 'Visible' -and $script:splashLayer.Children.Count -eq 12) 'Wash splashes are missing.'
      }
      9 {
        Assert-Refinement ($script:bath.Stage -eq 'exit' -and $script:bath.Entries -eq 1 -and $bird.Opacity -eq 1) 'Ten-second bath did not exit once.'
        Set-Position $bird $script:bath.ExitX $script:bath.Y
      }
      10 {
        Assert-Refinement (-not $script:bath -and $waterfall.Visibility -eq 'Collapsed') 'Water did not stop after the exit.'
        Assert-Refinement ($script:birdRuntime.State -eq 'drying' -and $script:branchRoutine.Kind -eq 'dry') 'Successful bath did not perch and shake dry.'
        Save-PrototypeScene 'preview-shake-dry'; Update-BranchRoutines ($script:branchRoutine.Born+5000)
        $script:nextSparkle=(Get-Date).AddSeconds(-1); foreach ($cloud in $script:clouds) { $canvas.Children.Remove($cloud.Element) }; $script:clouds.Clear()
      }
      11 {
        Assert-Refinement ($script:clouds.Count -eq 1 -and $script:clouds[0].Kind -eq 'Hearts') 'Automatic effects are not hearts-only.'
        Assert-Refinement (($script:nextSparkle-(Get-Date)).TotalSeconds -gt 17) 'Heart schedule is not twenty seconds.'
        Start-Waterfall; $script:bath.Mirror=-1; Set-Position $bird $script:bath.X $script:bath.Y
      }
      12 { Assert-Refinement ($script:bathActor.RenderTransform.ScaleX -eq -1) 'Mirrored bath failed.'; Save-PrototypeScene 'preview-full-height-waterfall-mirrored' }
      13 {
        Feed 'Flies'
        foreach ($fly in $script:foodItems) {
          $fly.X=[System.Windows.Controls.Canvas]::GetLeft($bird)+$bird.Width*.4; $fly.Y=[System.Windows.Controls.Canvas]::GetTop($bird)+$bird.Height*.4
          $fly.VX=0; $fly.VY=0; $fly.Escapes=3; $fly.CatchAfter=0
        }
      }
      14 {
        Assert-Refinement ($script:birdRuntime.EatenCount -eq 9 -and $script:foodItems.Count -eq 0) 'Six animated fly pickups failed.'
        $b=$screens[0].Bounds
        Set-Position $bird ($b.Left-$left+($b.Width-$bird.Width)/2) ($b.Top-$top+($b.Height-$bird.Height)/2)
        Start-Spider
        Set-Position $spider ([System.Windows.Controls.Canvas]::GetLeft($bird)-250) ([System.Windows.Controls.Canvas]::GetTop($bird))
        $script:nextEscapeTarget=[datetime]::MinValue; Update-SpiderEscape
        $script:escapeStartX=[System.Windows.Controls.Canvas]::GetLeft($bird)
      }
      15 {
        Assert-Refinement ($script:birdRuntime.State -eq 'scared' -and $script:spiderActive -and [System.Windows.Controls.Canvas]::GetLeft($bird) -gt $script:escapeStartX) 'Live spider chase did not trigger scared flight.'
        Save-PrototypeScene 'preview-scared-escape'
        $script:doubleClick=$false
        $click=[System.Windows.Input.MouseButtonEventArgs]::new([System.Windows.Input.Mouse]::PrimaryDevice,0,[System.Windows.Input.MouseButton]::Left); $click.RoutedEvent=[System.Windows.UIElement]::MouseLeftButtonUpEvent; $bird.RaiseEvent($click)
        Assert-Refinement ($script:spiderPhase -eq 'counter' -and $script:birdRuntime.State -eq 'counterattack' -and $script:lightning.Visibility -eq 'Visible' -and $script:redBirdFrames.Count -gt 0) 'Bird click did not reverse the chase.'
        Assert-Refinement ((Get-PetSpeed) -eq 792 -and (Get-MenuValue $modeBox) -eq 'Active') 'Counterattack speed or Active startup default failed.'
        Save-PrototypeScene 'preview-counterattack'
        Save-CounterDetail 'counterattack-detail'
      }
      16 {
        Assert-Refinement ($script:spiderPhase -eq 'feathered' -and $script:featherCover.Children.Count -eq 16) 'Spider was not caught and covered in feathers.'
        Save-PrototypeScene 'preview-feathered-spider'
        Save-CounterDetail 'feather-cover-detail'
      }
      17 {
        Assert-Refinement (-not $script:spiderActive -and $script:spiderPhase -eq 'none' -and $bird.Opacity -eq 1 -and $script:lightning.Visibility -eq 'Collapsed' -and $spider.Visibility -eq 'Collapsed') 'Counterattack cleanup failed.'
        Start-Spider; Set-Position $spider ([System.Windows.Controls.Canvas]::GetLeft($bird)) ([System.Windows.Controls.Canvas]::GetTop($bird))
      }
      18 {
        Assert-Refinement ($script:birdRuntime.State -eq 'trapped' -and $web.Visibility -eq 'Visible') 'Normal spider capture failed.'
        Save-Bird
        $rightClick=[System.Windows.Input.MouseButtonEventArgs]::new([System.Windows.Input.Mouse]::PrimaryDevice,0,[System.Windows.Input.MouseButton]::Right)
        $rightClick.RoutedEvent=[System.Windows.UIElement]::PreviewMouseRightButtonDownEvent; $bird.RaiseEvent($rightClick)
        $script:pauseTestX=[System.Windows.Controls.Canvas]::GetLeft($bird); $script:pauseTestY=[System.Windows.Controls.Canvas]::GetTop($bird)
      }
      19 {
        Assert-Refinement ((Test-MenuPause) -and [System.Windows.Controls.Canvas]::GetLeft($bird) -eq $script:pauseTestX -and [System.Windows.Controls.Canvas]::GetTop($bird) -eq $script:pauseTestY) 'Right-click did not hold the bird in place.'
      }
      20 {
        Assert-Refinement ((Test-MenuPause) -and [System.Windows.Controls.Canvas]::GetLeft($bird) -eq $script:pauseTestX -and [System.Windows.Controls.Canvas]::GetTop($bird) -eq $script:pauseTestY) 'Right-click hold ended too early.'
      }
      21 {
        Assert-Refinement (-not (Test-MenuPause)) 'The three-second hold did not expire.'
        [Console]::WriteLine('PASS: animated nectar holds for five seconds; right-click holds the position for three seconds.')
        [Console]::WriteLine(('PASS (size {0}): 15 appearance combinations and existing behaviors; Active startup; pursuit 300 versus spider 360; click reversal; red pulsing bird and lightning; counterattack 792; 16 random feathers; spider fade and cleanup; normal web capture.' -f $script:companionSettings.PetSize))
        $sender.Stop(); Start-ItemDragLiveTest
      }
    }
    $script:testStep++
  }); $script:interactionTestTimer.Start()
}
