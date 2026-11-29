using System;
using System.Collections.Generic;

// The approved v28 sprite is the texture source. No procedural strokes,
// replacement anatomy, alpha blending, body scaling, or new colours.
public static class FoxWalkV32 {
 public const int W=128,H=90;
 public const double Stride=16.0, Duty=.64, Floor=82.0;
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
  double[] centre={50,82,60,77};
  double x,y;bool support=t<Duty;
  if(support){x=centre[leg]+Stride*(Duty*.5-t);y=Floor;}
  else {
   double u=(t-Duty)/(1-Duty);
   // Match stance velocity at both ends. Toe-off continues backwards,
   // then recovery accelerates forwards before the paw reaches and loads.
   double tangent=-(1-Duty)/Duty;
   double travel=Smooth(u)+tangent*u*(1-u)*(1-2*u);
   // The forepaw folds early, then reaches. The hindpaw clears beneath
   // the hip before reaching. Both curves retain the endpoint velocity.
   double bias=(leg==1||leg==3)? .65:-.35;
   travel+=bias*u*u*(1-u)*(1-u);
   x=centre[leg]+Stride*Duty*(travel-.5);
   // Hind paws clear low. Forepaws flex slightly higher, then place softly.
   double peak=(leg==1||leg==3)?4.0:2.8;
   double skew=(leg==1||leg==3)? .45:-.20;
   y=Floor-peak*Math.Pow(Math.Sin(Math.PI*u),2)*(1+skew*Math.Sin(Math.PI*2*u));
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
  return 1.0+.12*Math.Cos(4*Math.PI*phase-.6);
 }
 public static double Pitch(double phase){return .018*Math.Sin(2*Math.PI*phase-.65);}
 public static double JointPose(bool fore,double t){
  // Contact, loading, late support, release, clearance, passing, reach.
  double[] times={0,.20,.45,.64,.72,.82,.93,1};
  double[] values=fore?new double[]{.03,.12,.10,0,-.20,-.48,-.08,.03}:new double[]{0,-.16,-.22,0,.18,.32,.08,0};
  int i=0;while(i<times.Length-2&&t>times[i+1])i++;
  double u=(t-times[i])/(times[i+1]-times[i]);u=Smooth(u);
  return values[i]+(values[i+1]-values[i])*u;
 }
 public static double[] Anchor(double x,double y,double phase){
  double a=Pitch(phase),c=Math.Cos(a),s=Math.Sin(a);
  return new double[]{70+c*(x-70)-s*(y-59),59+s*(x-70)+c*(y-59)+Load(phase)};
 }
 static void Overlay(byte[] q,byte[] p){for(int k=0;k<q.Length;k+=4)if(p[k+3]==255)Array.Copy(p,k,q,k,4);}
 public static double[] Joints(int leg,double phase){
  double[] fx={48,95,68,77},fy={81,81,80,81},rx={53,80,57,76},ry={60,60,60,60},kx={46,88,62,74},ky={70,70,72,70};
  double[] ax={46,92,66,75},ay={77,77,77,77};
  double a=Math.Sqrt(Math.Pow(kx[leg]-rx[leg],2)+Math.Pow(ky[leg]-ry[leg],2));
  double b=Math.Sqrt(Math.Pow(ax[leg]-kx[leg],2)+Math.Pow(ay[leg]-ky[leg],2));
  double last=Math.Sqrt(Math.Pow(fx[leg]-ax[leg],2)+Math.Pow(fy[leg]-ay[leg],2));
  double[] root=Anchor(rx[leg],ry[leg],phase),foot=Paw(leg,phase);
  double t=Frac(phase-leg*.25),angle=Math.Atan2(fy[leg]-ay[leg],fx[leg]-ax[leg]);
  bool fore=leg==1||leg==3;
  angle+=JointPose(fore,t);
  double ankleX=foot[0]-last*Math.Cos(angle),ankleY=foot[1]-1-last*Math.Sin(angle);
  double vx=ankleX-root[0],vy=ankleY-root[1],d=Math.Sqrt(vx*vx+vy*vy);
  if(d>a+b+.0001||d<Math.Abs(a-b)-.0001)throw new InvalidOperationException("Leg "+leg+" phase "+phase+" reach "+d+" maximum "+(a+b));
  double along=(a*a-b*b+d*d)/(2*d),height=Math.Sqrt(Math.Max(0,a*a-along*along));
  // Fore elbows trail the shoulder. Hind bends retain their original
  // silhouette, with hock timing independent from the front wrists.
  double side=fore?1:Math.Sign((fx[leg]-rx[leg])*(ky[leg]-ry[leg])-(fy[leg]-ry[leg])*(kx[leg]-rx[leg]));
  return new double[]{root[0]+along*vx/d-side*height*vy/d,root[1]+along*vy/d+side*height*vx/d,foot[0],foot[1]-1,a,b,ankleX,ankleY,last,root[0],root[1]};
 }
 static void Segment(byte[] src,byte[] dst,double sx,double sy,double ex,double ey,double tx,double ty,double ux,double uy,int lowY,int highY){
  double angle=Math.Atan2(uy-ty,ux-tx)-Math.Atan2(ey-sy,ex-sx),cs=Math.Cos(angle),sn=Math.Sin(angle);
  for(int y=66;y<=83;y++)for(int x=29;x<109;x++){
   double dx=x-tx,dy=y-ty;int xx=(int)Math.Round(sx+cs*dx+sn*dy),yy=(int)Math.Round(sy-sn*dx+cs*dy);
   if(xx<0||xx>=W||yy<lowY||yy>highY)continue;int k=(yy*W+xx)*4;
   if(src[k+3]==255)Array.Copy(src,k,dst,(y*W+x)*4,4);
  }
 }
 static void Limb(byte[] src,byte[] dst,int leg,double phase){
  double[] fx={48,95,68,77},fy={81,81,80,81},rx={53,80,57,76},ry={60,60,60,60},kx={46,88,62,74},ky={70,70,72,70};
  double[] ax={46,92,66,75},ay={77,77,77,77};
  double[] joints=Joints(leg,phase);
  // Original texture rotated as two fixed-length pieces, never stretched.
  Segment(src,dst,rx[leg],ry[leg],kx[leg],ky[leg],joints[9],joints[10],joints[0],joints[1],68,(int)ky[leg]);
  Segment(src,dst,kx[leg],ky[leg],ax[leg],ay[leg],joints[0],joints[1],joints[6],joints[7],(int)ky[leg]+1,(int)ay[leg]);
  Segment(src,dst,ax[leg],ay[leg],fx[leg],fy[leg],joints[6],joints[7],joints[2],joints[3],(int)ay[leg]+1,(int)fy[leg]-2);
  // Foot stays level and is copied rigidly, retaining the literal paw shape.
  for(int y=68;y<=83;y++)for(int x=29;x<109;x++){
   int xx=(int)Math.Round(x+fx[leg]-joints[2]),yy=(int)Math.Round(y+fy[leg]-joints[3]);
   if(xx<0||xx>=W||yy<fy[leg]-1||yy>fy[leg])continue;int k=(yy*W+xx)*4;
   if(src[k+3]==255)Array.Copy(src,k,dst,(y*W+x)*4,4);
  }
 }
 static void TailLayer(byte[] src,byte[] dst,double phase){
  // One tail, one fixed root; delayed motion stays below one logical pixel.
  double angle=Pitch(phase)+.018*Math.Sin(phase*Math.PI*2-1.25),cs=Math.Cos(angle),sn=Math.Sin(angle);
  double[] root=Anchor(55,52,phase);double ax=root[0],ay=root[1];
  for(int y=25;y<76;y++)for(int x=8;x<58;x++){
   double dx=x-ax,dy=y-ay;int xx=(int)Math.Round(55+cs*dx+sn*dy),yy=(int)Math.Round(52-sn*dx+cs*dy);
   if(xx<0||xx>=W||yy<0||yy>=H)continue;int k=(yy*W+xx)*4;
   if(src[k+3]==255)Array.Copy(src,k,dst,(y*W+x)*4,4);
  }
 }
 public static byte[] Walk(Model model,double phase){
  byte[] dst=new byte[W*H*4];
  Limb(model.Parts[2],dst,2,phase);Limb(model.Parts[3],dst,3,phase);
  TailLayer(model.Parts[4],dst,phase);
  double angle=Pitch(phase),cs=Math.Cos(angle),sn=Math.Sin(angle);
  for(int y=0;y<70;y++)for(int x=55;x<W;x++){
   double dx=x-70,dy=y-59-Load(phase);
   int xx=(int)Math.Round(70+cs*dx+sn*dy),yy=(int)Math.Round(59-sn*dx+cs*dy);
   if(xx<0||xx>=W||yy<0||yy>=H)continue;int k=(yy*W+xx)*4;
   if(model.Parts[5][k+3]==255)Array.Copy(model.Parts[5],k,dst,(y*W+x)*4,4);
  }
  Limb(model.Parts[0],dst,0,phase);Limb(model.Parts[1],dst,1,phase);
  return Large(dst);
 }
 public static bool Opaque(byte[] p){for(int k=3;k<p.Length;k+=4)if(p[k]!=0&&p[k]!=255)return false;return true;}
 public static bool SameAlpha(byte[] a,byte[] b){for(int k=3;k<a.Length;k+=4)if(a[k]!=b[k])return false;return true;}
 public static bool InPalette(byte[] p,byte[] master){
  var colors=new HashSet<int>();for(int k=0;k<master.Length;k+=4)if(master[k+3]>0)colors.Add(Color(master,k));
  for(int k=0;k<p.Length;k+=4)if(p[k+3]>0&&!colors.Contains(Color(p,k)))return false;return true;
 }
 static int Color(byte[] p,int k){return (p[k+2]<<16)|(p[k+1]<<8)|p[k];}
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




