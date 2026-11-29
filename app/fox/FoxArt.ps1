# Reference-derived fox frames. A single scale per sheet avoids breathing-size jitter.
Add-Type @'
using System;
using System.Collections.Generic;
public static class FoxPixels {
 // Inverse skinning keeps exactly one copy of each source pixel. No blended ghosts.
 public static byte[] Gait(byte[] src,int w,int h,double phase,bool running){
  byte[] dst=new byte[src.Length];
  // Four disjoint texture masks bend below fixed hips. Never sample another leg.
  int[] edges={94,113,133,153,176};double[] offsets={0,Math.PI,Math.PI,0};
  for(int y=0;y<h;y++)for(int x=0;x<w;x++){
   int dest=(y*w+x)*4;if(y<138||x<edges[0]||x>=edges[4])Array.Copy(src,dest,dst,dest,4);
   if(y<138||x<edges[0]||x>=edges[4])continue;
   for(int leg=0;leg<4;leg++){
    double a=phase+offsets[leg],lift=Math.Max(0,Math.Cos(a))*(running?6:4);
    double sy=138+(y-138)/(1-lift/26),t=(sy-138)/26;
    double sx=x-Math.Sin(a)*(running?9:6)*t;
    int ix=(int)Math.Round(sx),iy=(int)Math.Round(sy);
    if(ix<edges[leg]||ix>=edges[leg+1]||iy<138||iy>=164)continue;
    int k=(iy*w+ix)*4;if(src[k+3]>0)Array.Copy(src,k,dst,dest,4);
   }
  }return dst;
 }
 public static int[][] Components(byte[] p,int w,int h){
  bool[] seen=new bool[w*h];int[] q=new int[w*h];var result=new List<int[]>();
  for(int seed=0;seed<w*h;seed++){
   if(seen[seed]||p[seed*4+3]<100)continue;int a=0,b=1;q[0]=seed;seen[seed]=true;int x0=w,y0=h,x1=0,y1=0;
   while(a<b){int n=q[a++],x=n%w,y=n/w;x0=Math.Min(x0,x);x1=Math.Max(x1,x);y0=Math.Min(y0,y);y1=Math.Max(y1,y);
    for(int dy=-1;dy<=1;dy++)for(int dx=-1;dx<=1;dx++){int xx=x+dx,yy=y+dy;if(xx<0||yy<0||xx>=w||yy>=h)continue;int k=yy*w+xx;if(seen[k]||p[k*4+3]<100)continue;seen[k]=true;q[b++]=k;}}
   if(b>700)result.Add(new int[]{x0,y0,x1,y1,b});
  }return result.ToArray();
 }
 public static double EyeY(byte[] p,int w,int h,int[] b){
  double sy=0,n=0;for(int y=b[1];y<b[1]+(b[3]-b[1])*.7;y++)for(int x=b[0]+(int)((b[2]-b[0])*.6);x<=b[2];x++){
   int i=(y*w+x)*4;if(p[i+3]>200&&p[i+2]>150&&p[i+1]>70&&p[i+1]<195&&p[i]<95&&p[i+2]>p[i+1]*1.15){sy+=y;n++;}}
  return n>2?sy/n:b[1]+(b[3]-b[1])*.38;
 }
 public static byte[] Crop(byte[] p,int w,int[] b,string color){
  int cw=b[2]-b[0]+1,ch=b[3]-b[1]+1;byte[] dst=new byte[cw*ch*4];
  for(int y=0;y<ch;y++)for(int x=0;x<cw;x++){
   int i=((y+b[1])*w+x+b[0])*4,j=(y*cw+x)*4;Array.Copy(p,i,dst,j,4);
   int blue=p[i],g=p[i+1],r=p[i+2];
   // Preserve ivory muzzle/tail, dark outlines, amber eyes and pink ears.
   if(p[i+3]>0&&blue>=r&&blue>=g&&Math.Max(blue,Math.Max(g,r))>35){
    double v=(r+g+blue)/3.0;double rr=r,gg=g,bb=blue;
    if(color=="Ivory"){rr=v*1.32+22;gg=v*1.21+18;bb=v*1.02+12;}
    if(color=="Orange"){rr=v*1.65;gg=v*.83;bb=v*.37;}
    if(color=="Crimson"){rr=v*1.42;gg=v*.31;bb=v*.48;}
    if(color=="Teal"){rr=v*.25;gg=v*1.1;bb=v*1.25;}
    dst[j]=(byte)Math.Min(255,bb);dst[j+1]=(byte)Math.Min(255,gg);dst[j+2]=(byte)Math.Min(255,rr);
   }
  }
  return dst;
 }
}
'@
$script:foxRaw=@{};$script:foxFrames=@{};$script:foxStyled=@{}
function Read-FoxAtlas([string]$file,[double[]]$rowEdges){
 $source=[Windows.Media.Imaging.BitmapImage]::new([Uri](Join-Path $script:root ('assets/'+$file)))
 $bitmap=[Windows.Media.Imaging.FormatConvertedBitmap]::new($source,[Windows.Media.PixelFormats]::Bgra32,$null,0)
 $w=$bitmap.PixelWidth;$h=$bitmap.PixelHeight;$bytes=New-Object byte[] ($w*$h*4);$bitmap.CopyPixels($bytes,$w*4,0)
 $components=@([FoxPixels]::Components($bytes,$w,$h))
 $rows=@(for($row=0;$row -lt $rowEdges.Count-1;$row++){
  $items=@($components | Where-Object {($_[1]+$_[3])/2 -ge $rowEdges[$row] -and ($_[1]+$_[3])/2 -lt $rowEdges[$row+1]} | Sort-Object {$_[0]})
  ,$items
 })
 $first=$rows[0][0];$eye=[FoxPixels]::EyeY($bytes,$w,$h,$first);$scale=78.0/($first[3]-$eye)
 return [pscustomobject]@{Pixels=$bytes;Width=$w;Rows=$rows;Scale=$scale;File=$file}
}

function Convert-FoxCell($atlas,$bounds,[string]$color){
 $w=$bounds[2]-$bounds[0]+1;$h=$bounds[3]-$bounds[1]+1;$pixels=[FoxPixels]::Crop($atlas.Pixels,$atlas.Width,$bounds,$color)
 # Bounding boxes can contain disconnected pieces of neighboring atlas cells.
 [PetPixels]::KeepSpriteComponent($pixels,$w,$h)
 $source=[Windows.Media.Imaging.BitmapSource]::Create($w,$h,96,96,[Windows.Media.PixelFormats]::Bgra32,$null,$pixels,$w*4)
 $visual=[Windows.Media.DrawingVisual]::new();$dc=$visual.RenderOpen();$scale=$atlas.Scale
 $dc.DrawImage($source,[Windows.Rect]::new(128-$w*$scale/2,164-$h*$scale,$w*$scale,$h*$scale));$dc.Close()
 $frame=[Windows.Media.Imaging.RenderTargetBitmap]::new(256,180,96,96,[Windows.Media.PixelFormats]::Pbgra32);$frame.Render($visual);$frame.Freeze();return $frame
}

function New-FoxGait($neutral,[bool]$running){
 $b=[Windows.Media.Imaging.FormatConvertedBitmap]::new($neutral,[Windows.Media.PixelFormats]::Bgra32,$null,0)
 $bytes=New-Object byte[] (256*180*4);$b.CopyPixels($bytes,256*4,0)
 return ,@(foreach($index in 0..15){$p=[FoxPixels]::Gait($bytes,256,180,$index/16.0*2*[Math]::PI,$running)
  $frame=[Windows.Media.Imaging.BitmapSource]::Create(256,180,96,96,[Windows.Media.PixelFormats]::Bgra32,$null,$p,256*4);$frame.Freeze();$frame
 })
}

function Get-MenuFoxImage([string]$color='Silver',[string]$style='Crystal'){
 $frames=Get-FoxFrames $color;return Get-MenuCutout (Get-FoxStyleFrame $frames.idle[0] $style)
}
