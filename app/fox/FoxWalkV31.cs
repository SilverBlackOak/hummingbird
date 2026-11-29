using System;
using System.Collections.Generic;

// The approved v28 sprite is the texture source. No procedural strokes,
// replacement anatomy, alpha blending, body scaling, or new colours.
public static class FoxWalkV31 {
 public const int W=128,H=90;
 public const double Stride=14.0, Duty=.70, Floor=82.0;
 static double Frac(double x){return x-Math.Floor(x);}
 static double Smooth(double x){return x*x*(3-2*x);}
 public static byte[] Small(byte[] large){
  byte[] q=new byte[W*H*4];for(int y=0;y<H;y++)for(int x=0;x<W;x++)Array.Copy(large,((y*2)*256+x*2)*4,q,(y*W+x)*4,4);return q;
 }
 public static byte[] Large(byte[] small){
  byte[] q=new byte[256*180*4];for(int y=0;y<H;y++)for(int x=0;x<W;x++)for(int dy=0;dy<2;dy++)for(int dx=0;dx<2;dx++)Array.Copy(small,(y*W+x)*4,q,((y*2+dy)*256+x*2+dx)*4,4);return q;
 }
 public static byte[] Retro(byte[] large){
  byte[] q=new byte[64*45*4];for(int y=0;y<45;y++)for(int x=0;x<64;x++)Array.Copy(large,((y*4+2)*256+x*4+2)*4,q,(y*64+x)*4,4);return q;
 }
 // Leg order is left hind, left front, right hind, right front.
 // During support dx/dphase=-Stride, exactly cancelling forward travel.
 public static double[] Paw(int leg,double phase){
  double t=Frac(phase-leg*.25);
  double[] centre={50,90,60,76};
  double x,y;bool support=t<Duty;
  if(support){x=centre[leg]+Stride*(Duty*.5-t);y=Floor;}
  else {
   double u=(t-Duty)/(1-Duty);
   // Match stance velocity at both ends. Toe-off continues backwards,
   // then recovery accelerates forwards before the paw reaches and loads.
   double tangent=-(1-Duty)/Duty;
   double travel=Smooth(u)+tangent*u*(1-u)*(1-2*u);
   x=centre[leg]+Stride*Duty*(travel-.5);
   // Hind paws clear low. Forepaws flex slightly higher, then place softly.
   double peak=(leg==1||leg==3)?3.5:2.5;
   y=Floor-peak*Math.Pow(Math.Sin(Math.PI*u),2)*(1+.22*Math.Sin(Math.PI*2*u));
  }
  return new double[]{x,y,support?1:0};
 }
 static bool Tail(int x,int y){return x<56&&y<89-.5*x;}
 static int Part(int x,int y){
  if(Tail(x,y))return 4;
  if(y<68)return -1;
  if(x<54)return 0;
  if(x<74)return 2;
  return 1;
 }
 static byte[][] Layers(byte[] master,byte[] passing){
  byte[][] layers=new byte[6][];for(int i=0;i<layers.Length;i++)layers[i]=new byte[master.Length];
  for(int y=0;y<H;y++)for(int x=0;x<W;x++){
   int k=(y*W+x)*4;if(master[k+3]==0)continue;
   int part=Part(x,y);Array.Copy(master,k,layers[part<0?5:part],k,4);
  }
  // The far forepaw is occluded in the neutral. Use its literal approved
  // passing-pose texture, not a newly drawn fourth leg.
  for(int y=68;y<=81;y++)for(int x=70;x<=80;x++){
   int k=(y*W+x)*4;
   if(passing[k+3]==255)Array.Copy(passing,k,layers[3],k,4);
  }
  return layers;
 }
 public sealed class Model {
  internal byte[] Master;
  internal byte[][] Parts;
  public Model(byte[] master,byte[] passing){Master=Small(master);Parts=Layers(Master,Small(passing));}
 }
 public static double Load(double phase){
  // A small settle onto each diagonal support pair, not a whole-sprite bob.
  return .45+.35*Math.Cos(4*Math.PI*phase-.35);
 }
 static void Overlay(byte[] q,byte[] p){for(int k=0;k<q.Length;k+=4)if(p[k+3]==255)Array.Copy(p,k,q,k,4);}
 public static double[] Joints(int leg,double phase){
  double[] fx={48,95,68,77},fy={81,81,80,81},rx={53,80,57,76},ry={60,60,60,60},kx={46,88,62,74},ky={70,70,72,70};
  double a=Math.Sqrt(Math.Pow(kx[leg]-rx[leg],2)+Math.Pow(ky[leg]-ry[leg],2));
  double b=Math.Sqrt(Math.Pow(fx[leg]-kx[leg],2)+Math.Pow(fy[leg]-ky[leg],2));
  ry[leg]+=Load(phase);
  double[] foot=Paw(leg,phase);double vx=foot[0]-rx[leg],vy=foot[1]-1-ry[leg],d=Math.Sqrt(vx*vx+vy*vy);
  if(d>a+b+.0001||d<Math.Abs(a-b)-.0001)throw new InvalidOperationException("The compact step exceeds its unchanged limb lengths.");
  double along=(a*a-b*b+d*d)/(2*d),height=Math.Sqrt(Math.Max(0,a*a-along*along));
  double side=Math.Sign((fx[leg]-rx[leg])*(ky[leg]-ry[leg])-(fy[leg]-ry[leg])*(kx[leg]-rx[leg]));
  return new double[]{rx[leg]+along*vx/d-side*height*vy/d,ry[leg]+along*vy/d+side*height*vx/d,foot[0],foot[1]-1,a,b};
 }
 static void Segment(byte[] src,byte[] dst,double sx,double sy,double ex,double ey,double tx,double ty,double ux,double uy,int lowY,int highY){
  double angle=Math.Atan2(uy-ty,ux-tx)-Math.Atan2(ey-sy,ex-sx),cs=Math.Cos(angle),sn=Math.Sin(angle);
  for(int y=68;y<=83;y++)for(int x=29;x<109;x++){
   double dx=x-tx,dy=y-ty;int xx=(int)Math.Round(sx+cs*dx+sn*dy),yy=(int)Math.Round(sy-sn*dx+cs*dy);
   if(xx<0||xx>=W||yy<lowY||yy>highY)continue;int k=(yy*W+xx)*4;
   if(src[k+3]==255)Array.Copy(src,k,dst,(y*W+x)*4,4);
  }
 }
 static void Limb(byte[] src,byte[] dst,int leg,double phase){
  double[] fx={48,95,68,77},fy={81,81,80,81},rx={53,80,57,76},ry={60,60,60,60},kx={46,88,62,74},ky={70,70,72,70};
  double[] joints=Joints(leg,phase);
  // Original texture rotated as two fixed-length pieces, never stretched.
  Segment(src,dst,rx[leg],ry[leg],kx[leg],ky[leg],rx[leg],ry[leg]+Load(phase),joints[0],joints[1],68,(int)ky[leg]);
  Segment(src,dst,kx[leg],ky[leg],fx[leg],fy[leg],joints[0],joints[1],joints[2],joints[3],(int)ky[leg]+1,(int)fy[leg]-2);
  // Foot stays level and is copied rigidly, retaining the literal paw shape.
  for(int y=68;y<=83;y++)for(int x=29;x<109;x++){
   int xx=(int)Math.Round(x+fx[leg]-joints[2]),yy=(int)Math.Round(y+fy[leg]-joints[3]);
   if(xx<0||xx>=W||yy<fy[leg]-1||yy>fy[leg])continue;int k=(yy*W+xx)*4;
   if(src[k+3]==255)Array.Copy(src,k,dst,(y*W+x)*4,4);
  }
 }
 static void TailLayer(byte[] src,byte[] dst,double phase){
  // One tail, one fixed root; delayed motion stays below one logical pixel.
  double angle=.016*Math.Sin(phase*Math.PI*2-.8),cs=Math.Cos(angle),sn=Math.Sin(angle);
  const double ax=55;double ay=52+Load(phase);
  for(int y=25;y<76;y++)for(int x=8;x<58;x++){
   double dx=x-ax,dy=y-ay;int xx=(int)Math.Round(ax+cs*dx+sn*dy),yy=(int)Math.Round(52-sn*dx+cs*dy);
   if(xx<0||xx>=W||yy<0||yy>=H)continue;int k=(yy*W+xx)*4;
   if(src[k+3]==255)Array.Copy(src,k,dst,(y*W+x)*4,4);
  }
 }
 public static byte[] Walk(Model model,double phase){
  byte[] dst=new byte[W*H*4];
  Limb(model.Parts[2],dst,2,phase);Limb(model.Parts[3],dst,3,phase);
  TailLayer(model.Parts[4],dst,phase);
  int shift=(int)Math.Round(Load(phase));
  for(int y=0;y<H-shift;y++)for(int x=0;x<W;x++){
   int k=(y*W+x)*4;if(model.Parts[5][k+3]==255)Array.Copy(model.Parts[5],k,dst,((y+shift)*W+x)*4,4);
  }
  Limb(model.Parts[0],dst,0,phase);Limb(model.Parts[1],dst,1,phase);
  return Large(dst);
 }
 static bool NeutralCoat(int rgb){
  int r=rgb>>16,g=(rgb>>8)&255,b=rgb&255;
  return b>=r&&b>=g&&Math.Max(r,Math.Max(g,b))>35;
 }
 static int Color(byte[] p,int k){return (p[k+2]<<16)|(p[k+1]<<8)|p[k];}
 static readonly HashSet<int> WarmGrey=new HashSet<int>{0x70616b,0x9f8d89,0xc1aca0,0x89757b,0xcdb7a8,0xdfc9b0};
 public static byte[] RunMaterialMask(byte[] source){
  // Canonical Silver pixels define the material mask for every coat.
  // Only the torso's non-cream surface is eligible. Face, ear, chest,
  // belly, paws, outline and the complete tail tip remain untouched.
  byte[] p=Small(source),mask=new byte[W*H];
  bool[] barrier=new bool[W*H],outside=new bool[W*H];var queue=new Queue<int>();
  for(int i=0;i<barrier.Length;i++)barrier[i]=p[i*4+3]>0&&NeutralCoat(Color(p,i*4));
  for(int y=0;y<H;y++)for(int x=0;x<W;x++)if(x==0||y==0||x==W-1||y==H-1){int i=y*W+x;if(!barrier[i]&&!outside[i]){outside[i]=true;queue.Enqueue(i);}}
  while(queue.Count>0){int i=queue.Dequeue(),x=i%W,y=i/W;foreach(int n in new int[]{i-1,i+1,i-W,i+W}){
   if(n<0||n>=W*H||outside[n]||barrier[n]||Math.Abs(n%W-x)+Math.Abs(n/W-y)!=1)continue;outside[n]=true;queue.Enqueue(n);
  }}
  for(int y=0;y<H;y++)for(int x=0;x<W;x++){
   int i=y*W+x,k=i*4,rgb=Color(p,k);
   bool torso=x>=43&&x<=80&&y>=43&&y<=68;
   // Do not recolour a cream marking connected to the external silhouette.
   // Only a closed warm-grey island surrounded by coat is eligible.
   if(p[k+3]>0&&torso&&WarmGrey.Contains(rgb)&&!outside[i])mask[i]=1;
  }
  return mask;
 }
 public static byte[] CleanRun(byte[] silver,byte[] colored,byte[] masterSilver,byte[] masterColored){
  byte[] p=Small(silver),q=Small(colored),s=Small(masterSilver),c=Small(masterColored),mask=RunMaterialMask(silver);
  var ramp=new SortedDictionary<int,int>();
  for(int y=46;y<=64;y++)for(int x=51;x<=77;x++){
   int k=(y*W+x)*4,rgb=Color(s,k);if(s[k+3]>0&&NeutralCoat(rgb))ramp[rgb]=Color(c,k);
  }
  if(ramp.Count<3)throw new InvalidOperationException("Approved coat ramp is missing.");
  for(int i=0;i<mask.Length;i++)if(mask[i]!=0){
   int k=i*4,v=(p[k]+p[k+1]+p[k+2])/3,best=0,distance=int.MaxValue;
   foreach(var shade in ramp){int rgb=shade.Key,value=((rgb>>16)+((rgb>>8)&255)+(rgb&255))/3;
    int d=Math.Abs(value-v);if(d<distance){distance=d;best=shade.Value;}
   }
   q[k]=(byte)best;q[k+1]=(byte)(best>>8);q[k+2]=(byte)(best>>16);
  }
  return Large(q);
 }
 public static bool Opaque(byte[] p){for(int k=3;k<p.Length;k+=4)if(p[k]!=0&&p[k]!=255)return false;return true;}
 public static bool SameAlpha(byte[] a,byte[] b){for(int k=3;k<a.Length;k+=4)if(a[k]!=b[k])return false;return true;}
 public static bool ProtectedRunPixels(byte[] large,byte[] mapped,byte[] canonical){
  byte[] a=Small(large),b=Small(mapped),mask=RunMaterialMask(canonical);
  for(int i=0;i<mask.Length;i++)if(mask[i]==0)for(int c=0;c<4;c++)if(a[i*4+c]!=b[i*4+c])return false;
  return true;
 }
 public static bool InPalette(byte[] p,byte[] master){
  var colors=new HashSet<int>();for(int k=0;k<master.Length;k+=4)if(master[k+3]>0)colors.Add(Color(master,k));
  for(int k=0;k<p.Length;k+=4)if(p[k+3]>0&&!colors.Contains(Color(p,k)))return false;return true;
 }
 public static string PixelKey(byte[] p){
  ulong h=14695981039346656037UL;unchecked{foreach(byte b in p){h^=b;h*=1099511628211UL;}}return h.ToString("X16");
 }
 public static int Components(byte[] large){
  byte[] p=Small(large);bool[] seen=new bool[W*H];int count=0;
  for(int i=0;i<seen.Length;i++)if(!seen[i]&&p[i*4+3]>0){
   count++;var queue=new Queue<int>();queue.Enqueue(i);seen[i]=true;
   while(queue.Count>0){int n=queue.Dequeue(),x=n%W,y=n/W;
    for(int dy=-1;dy<=1;dy++)for(int dx=-1;dx<=1;dx++){int xx=x+dx,yy=y+dy;if(xx<0||xx>=W||yy<0||yy>=H)continue;int next=yy*W+xx;if(!seen[next]&&p[next*4+3]>0){seen[next]=true;queue.Enqueue(next);}}
   }
  }return count;
 }
 public static bool LockedBody(byte[] frame,byte[] master){
  byte[] a=Small(frame),b=Small(master);
  for(int y=0;y<67;y++)for(int x=56;x<W;x++)for(int c=0;c<4;c++)if(a[(y*W+x)*4+c]!=b[(y*W+x)*4+c])return false;
  return true;
 }
 public static double[] RenderedPaw(int leg,double phase){
  // Isolate the original textured limb to test the rasterised planted paw.
  // Use a synthetic fully opaque 7x2 paw only as a test probe, never as art.
  byte[] src=new byte[W*H*4],dst=new byte[src.Length];
  int[] sx={48,95,68,77},sy={81,81,80,81};
  for(int y=sy[leg]-1;y<=sy[leg];y++)for(int x=sx[leg]-3;x<=sx[leg]+3;x++)src[(y*W+x)*4+3]=255;
  Limb(src,dst,leg,phase);double sum=0,n=0,maxY=0;
  for(int y=0;y<H;y++)for(int x=0;x<W;x++)if(dst[(y*W+x)*4+3]>0){sum+=x;n++;maxY=Math.Max(maxY,y+1);}
  if(n==0)throw new InvalidOperationException("Missing rendered paw.");return new double[]{sum/n,maxY,n};
 }
 public static double[] ActualPaw(Model model,int leg,double phase){
  int[] bottom={81,81,80,81};byte[] paw=new byte[W*H*4],dst=new byte[paw.Length];
  for(int y=bottom[leg]-1;y<=bottom[leg];y++)for(int x=0;x<W;x++){
   int k=(y*W+x)*4;if(model.Parts[leg][k+3]>0)Array.Copy(model.Parts[leg],k,paw,k,4);
  }
  Limb(paw,dst,leg,phase);double xsum=0,n=0,ymax=0;
  for(int y=0;y<H;y++)for(int x=0;x<W;x++)if(dst[(y*W+x)*4+3]>0){xsum+=x;n++;ymax=Math.Max(ymax,y+1);}
  if(n==0)throw new InvalidOperationException("An approved paw disappeared.");return new double[]{xsum/n,ymax,n};
 }
}


