using System;
using System.Collections.Generic;

// The approved v28 sprite is the texture source. No procedural strokes,
// replacement anatomy, alpha blending, body scaling, or new colours.
public static class FoxWalkV34 {
 public const int W=128,H=90;
 public const double Stride=14.0, Duty=.70, Floor=82.0;
 public const double ForePlacement=8.0;
 static double Placement(int leg){return leg==1||leg==3?ForePlacement*(entering?Smooth(Clamp(entry*4-leg)):1):0;}
 [ThreadStatic] static double settling;
 [ThreadStatic] static bool entering;
 [ThreadStatic] static double entry;
 [ThreadStatic] static bool positioned;
 [ThreadStatic] static double rootPosition;
 [ThreadStatic] static int direction;
 [ThreadStatic] static bool upperCached;
 [ThreadStatic] static double upperHip,upperFore;
 public static byte[] WalkAt(Model model,double phase,double land,double start,double root,int facing){
  positioned=true;rootPosition=root;direction=facing;
  try{return start>=0?WalkEntry(model,phase,start):WalkSettling(model,phase,land);}finally{positioned=false;}
 }
 static double PawShift(double delta){
  if(!positioned)return Math.Round(delta);
  double root=rootPosition+(direction<0?W:0);
  return direction>0?Math.Round(root+delta)-Math.Round(root):Math.Round(root)-Math.Round(root-delta);
 }
 public static byte[] WalkEntry(Model model,double phase,double amount){
  if(amount<=0)return Large(model.Master);
  entering=true;entry=Math.Min(1,amount);try{return Walk(model,phase);}finally{entering=false;}
 }
 public static double[] DiagnosticPose(int leg,double phase,double amount,double land){
  entering=amount>=0;entry=Math.Max(0,Math.Min(1,amount));settling=land;
  try{double[] p=Paw(leg,phase),j=Joints(leg,phase);return new double[]{p[0],p[1],p[2],j[9],j[10]};}
  finally{entering=false;settling=0;}
 }
 public static byte[] WalkSettling(Model model,double phase,double amount){
  settling=Math.Max(0,Math.Min(1,amount));try{return Walk(model,phase);}finally{settling=0;}
 }
 public static double ContactPhase(int leg){return new double[]{0,.1875,.5,.6875}[leg];}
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
  double t=Frac(phase-ContactPhase(leg));
  double[] centre={53,78,55,78.8};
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
   bool fore=leg==1||leg==3;
   double peak=fore?4.0:2.8,rise=fore?.22:.28,release=fore?.58:.55;
   // Lift first, recover above the floor, then place. The height is not
   // increased; keeping clearance through the passing pose removes shuffling.
   double lift=u<rise?Smooth(u/rise):(u<release?1-.10*Smooth((u-rise)/(release-rise)):.90*(1-Smooth((u-release)/(1-release))));
   y=Floor-peak*lift;
  }
  y=Floor-(Floor-y)*(1-settling);
  if(entering){
   double u=Clamp(entry*4-leg),s=Smooth(u);
   double[] originalX={48,95,68,77},originalY={82,82,81,82};
   x=Lerp(originalX[leg],x,s);
   y=Lerp(originalY[leg],Floor,s)-((leg==1||leg==3)?3:2)*Math.Pow(Math.Sin(Math.PI*u),2);
   support=u<=0||u>=1;
  }
  return new double[]{x+Placement(leg),y,(support||settling>=1)?1:0};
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
   int part=Part(x,y);
   Array.Copy(master,k,layers[part<0?5:part],k,4);
  }
  // The far forepaw is occluded in the neutral. Use its literal approved
  // passing-pose texture, not a newly drawn fourth leg.
  for(int y=68;y<=81;y++)for(int x=70;x<=80;x++){
   int k=(y*W+x)*4;
   if(passing[k+3]==255)Array.Copy(passing,k,layers[3],k,4);
  }
  // Carry each limb's literal source texture all the way beneath the
  // shoulder/hip. The body is drawn above this overlap, so the coat,
  // head, belly and chest remain the approved source pixels.
  double[] roots={53,80,57,76},knees={46,88,62,74},kneeY={70,70,72,70};
  for(int leg=0;leg<4;leg++)for(int y=60;y<68;y++){
   double centre=Lerp(roots[leg],knees[leg],(y-60)/(kneeY[leg]-60));
   double baseCentre=Lerp(roots[leg],knees[leg],8/(kneeY[leg]-60));
   for(int x=0;x<W;x++){
    int sampleX=(int)Math.Round(x-centre+baseCentre);
    if(sampleX<0||sampleX>=W||layers[leg][(68*W+sampleX)*4+3]!=255)continue;
    int k=(y*W+x)*4;
    if(master[k+3]==255)Array.Copy(master,k,layers[leg],k,4);
    else Array.Copy(layers[leg],(68*W+sampleX)*4,layers[leg],k,4);
   }
  }
  // The old diagonal foreleg was a wide strip of texture. Its new
  // upright placement needs a compact wrist, not a hanging fur slab.
  // Crop the source skin around the unchanged bones. Keep each complete
  // three-row paw unchanged, including its rounded toes and outline.
  foreach(int leg in new int[]{1,3})for(int y=60;y<=78;y++){
   double centre=y<70?Lerp(roots[leg],knees[leg],(y-60)/10.0):
    (y<77?Lerp(knees[leg],leg==1?92:75,(y-70)/7.0):Lerp(leg==1?92:75,leg==1?95:77,(y-77)/4.0));
   double radius=y<68?4:(y<77?3.5:4);
   for(int x=0;x<W;x++)if(Math.Abs(x-centre)>radius)Array.Clear(layers[leg],(y*W+x)*4,4);
  }
  GradeLegSkins(layers,master);return layers;
 }
 static double Light(byte[] p,int k){return .2126*p[k+2]+.7152*p[k+1]+.0722*p[k];}
 static byte[] Sample(byte[] p,int x,int y){byte[] c=new byte[4];Array.Copy(p,(y*W+x)*4,c,0,4);return c;}
 static void GradeLegSkins(byte[][] parts,byte[] master){
  // One material ramp per coat, sampled from the approved painted fox.
  // The bridge is an existing foreleg shade, never an interpolated color.
  byte[][] ramp={Sample(master,53,60),Sample(master,53,64),null,Sample(master,88,70),Sample(master,93,77),Sample(master,95,80)};
  double best=Double.MaxValue;
  for(int y=67;y<=80;y++)for(int x=86;x<=98;x++){
   int k=(y*W+x)*4;if(master[k+3]!=255)continue;double distance=0;
   for(int c=0;c<3;c++){double target=(ramp[1][c]+ramp[3][c])*.5;distance+=Math.Pow(master[k+c]-target,2);}
   if(distance<best){best=distance;ramp[2]=Sample(master,x,y);}
  }
  for(int leg=0;leg<4;leg++)for(int y=60;y<=81;y++){
   byte[] p=parts[leg];double sum=0,count=0;
   for(int x=0;x<W;x++){int k=(y*W+x)*4;if(p[k+3]==255&&Light(p,k)>30){sum+=Light(p,k);count++;}}
   double average=count>0?sum/count:0;
   for(int x=1;x<W-1;x++){
    int k=(y*W+x)*4;if(p[k+3]!=255)continue;
    bool edge=p[k-4+3]==0||p[k+4+3]==0||p[k-W*4+3]==0||p[k+W*4+3]==0;
    // Preserve ink and dark edge pixels. Regrade only the material fill.
    if(Light(p,k)<30||(edge&&Light(p,k)<=Light(ramp[5],0)+4))continue;
    double shade=Clamp((y-58)/17.0-.075*Clamp((Light(p,k)-average)/45.0));
    int index=Math.Max(0,Math.Min(5,(int)Math.Round(shade*5)));
    Array.Copy(ramp[index],0,p,k,4);
   }
  }
 }
 public sealed class Model {
  internal byte[] Master;
  internal byte[][] Parts;
  public Model(byte[] master,byte[] passing){Master=Small(master);Parts=Layers(Master,Small(passing));}
 }
 public static double Load(double phase){
  return BodyOffset(70,phase);
 }
 public static double BodyOffset(double x,double phase){
  double amount=entering?Smooth(entry):1;
  double hip=1.40+.60*Math.Cos(4*Math.PI*phase-.30)+settling*.25;
  double shoulder=1.40+.45*Math.Cos(4*Math.PI*(phase-ContactPhase(1))-.30)+settling*.25;
  if(x<=55)return hip*amount;
  if(x<81)return (hip+(shoulder-hip)*Smooth((x-55)/26))*amount;
  // Keep the literal head mass steady while the neck follows the shoulder.
  if(x<92)return (shoulder+(1.0-shoulder)*Smooth((x-81)/11))*amount;
  return amount;
 }
 public static double Pitch(double phase){return Math.Atan2(BodyOffset(81,phase)-BodyOffset(55,phase),26);}
 public static double BellyOffset(double x,double y,double phase){
  double weight=Clamp(1-Math.Abs(x-67)/12.0)*Smooth(Clamp((y-51)/16));
  return .65*Math.Sin(4*Math.PI*phase-.85)*weight*(entering?Smooth(entry):1);
 }
 public static double[] BaseBodyPoint(double x,double y,double phase){
  double amount=entering?Smooth(entry):1;
  double hip=Clamp(1-Math.Abs(x-53)/17.0),shoulder=Clamp(1-Math.Abs(x-80)/12.0);
  double turn=.045*Math.Sin(2*Math.PI*phase-.7)*hip;
  double sway=(.60*Math.Sin(2*Math.PI*phase-.7)*hip+.30*Math.Sin(2*Math.PI*(phase-ContactPhase(1))-.7)*shoulder)*amount;
  return new double[]{x+sway-(y-60)*turn*amount,
   y+BodyOffset(x,phase)+(x-53)*turn*amount+BellyOffset(x,y,phase)};
 }
 static double UpperAngle(int leg,double phase){double[] j=Joints(leg,phase);return Math.Atan2(j[1]-j[10],j[0]-j[9]);}
 public static double[] UpperSkinAngles(double phase){
  return new double[]{Math.Max(-.15,Math.Min(.15,.45*(UpperAngle(0,phase)-UpperAngle(0,.19375)))),
   Math.Max(-.15,Math.Min(.15,.65*(UpperAngle(1,phase)-UpperAngle(1,.19375))))};
 }
 public static double[] BodyPoint(double x,double y,double phase){
  double[] p=BaseBodyPoint(x,y,phase),angles=upperCached?null:UpperSkinAngles(phase);
  double hipAngle=upperCached?upperHip:angles[0],foreAngle=upperCached?upperFore:angles[1];
  double amount=entering?Smooth(entry):1;
  double hip=Smooth(Clamp(1-Math.Abs(x-53)/16))*Smooth(Clamp((y-46)/16))*Clamp((72-y)/5);
  double fore=Smooth(Clamp(1-Math.Abs(x-84)/10))*Smooth(Clamp((y-53)/12))*Clamp((72-y)/5);
  Rock(p,x-53,y-54,hipAngle*amount,hip);Rock(p,x-84,y-56,foreAngle*amount,fore);
  return p;
 }
 static void Rock(double[] p,double dx,double dy,double angle,double weight){
  double cs=Math.Cos(angle),sn=Math.Sin(angle);p[0]+=(dx*cs-dy*sn-dx)*weight;p[1]+=(dx*sn+dy*cs-dy)*weight;
 }
 public static double[] EarPoint(double x,double y,double phase){
  bool near=x<95;double cx=near?87:100,cy=35;
  double angle=(near?.035:-.027)*Math.Sin(2*Math.PI*phase+(near?0:-.9))*(entering?Smooth(entry):1);
  angle*=Smooth(Clamp((35-y)/9));double dx=x-cx,dy=y-cy,cs=Math.Cos(angle),sn=Math.Sin(angle);
  return new double[]{cx+dx*cs-dy*sn,cy+dx*sn+dy*cs+(entering?Math.Round(Smooth(entry)):1)};
 }
 public static double JointPose(bool fore,double t){
  // Contact, loading, late support, release, clearance, passing, reach.
  double[] times={0,.20,.45,.64,.72,.82,.93,1};
  double[] values=fore?new double[]{.02,.06,.04,0,-.12,-.30,-.04,.02}:new double[]{0,-.10,-.14,0,.10,.20,.05,0};
  int i=0;while(i<times.Length-2&&t>times[i+1])i++;
  double u=(t-times[i])/(times[i+1]-times[i]);u=Smooth(u);
  return values[i]+(values[i+1]-values[i])*u;
 }
 public static double[] Anchor(double x,double y,double phase){
  return BaseBodyPoint(x,y,phase);
 }
 static void Overlay(byte[] q,byte[] p){for(int k=0;k<q.Length;k+=4)if(p[k+3]==255)Array.Copy(p,k,q,k,4);}
 static void CloseRasterPinholes(byte[] p){
  // A fully enclosed one-pixel gap is a raster artefact, not background.
  // Reuse the most common adjacent source colour. Never blend alpha.
  for(int y=1;y<H-1;y++)for(int x=1;x<W-1;x++){
   int k=(y*W+x)*4;if(p[k+3]!=0)continue;
   bool enclosed=true;
   for(int dy=-1;dy<=1&&enclosed;dy++)for(int dx=-1;dx<=1;dx++){
    if(dx==0&&dy==0)continue;if(p[((y+dy)*W+x+dx)*4+3]!=255){enclosed=false;break;}
   }
   if(!enclosed)continue;
   var counts=new Dictionary<int,int>();int best=-1,bestCount=0;
   for(int dy=-1;dy<=1;dy++)for(int dx=-1;dx<=1;dx++){
    if(dx==0&&dy==0)continue;int n=((y+dy)*W+x+dx)*4;
    int color=Color(p,n);int count=counts.ContainsKey(color)?counts[color]+1:1;counts[color]=count;
    if(count>bestCount){best=n;bestCount=count;}
   }
   if(enclosed&&best>=0)Array.Copy(p,best,p,k,4);
  }
 }
 public static double[] Joints(int leg,double phase){
  // Running reference: hip/shoulder to knee/elbow is 12-15 source pixels.
  // Keep the painted paw and foot path. Correct only the chain above it.
  double[] fx={48,95,68,77},fy={81,81,80,81},rx={53,80,57,76},ry={56,56,56,56},kx={46,88,62,74},ky={68,68,68,68};
  double[] ax={46,92,66,75},ay={77,77,77,77};
  double a=Math.Sqrt(Math.Pow(kx[leg]-rx[leg],2)+Math.Pow(ky[leg]-ry[leg],2));
  double b=Math.Sqrt(Math.Pow(ax[leg]-kx[leg],2)+Math.Pow(ay[leg]-ky[leg],2));
  double last=Math.Sqrt(Math.Pow(fx[leg]-ax[leg],2)+Math.Pow(fy[leg]-ay[leg],2));
  double[] root=Anchor(rx[leg],ry[leg],phase),foot=Paw(leg,phase);root[0]+=Placement(leg);
  double t=Frac(phase-ContactPhase(leg)),angle=Math.Atan2(fy[leg]-ay[leg],fx[leg]-ax[leg]);
  bool fore=leg==1||leg==3;
  angle+=JointPose(fore,t)*(entering?Smooth(entry):1);
  double ankleX=foot[0]-last*Math.Cos(angle),ankleY=foot[1]-1-last*Math.Sin(angle);
  double vx=ankleX-root[0],vy=ankleY-root[1],d=Math.Sqrt(vx*vx+vy*vy);
  if(d>a+b+.0001||d<Math.Abs(a-b)-.0001)throw new InvalidOperationException("Leg "+leg+" phase "+phase+" reach "+d+" maximum "+(a+b));
  double along=(a*a-b*b+d*d)/(2*d),height=Math.Sqrt(Math.Max(0,a*a-along*along));
  // Fore elbows trail the shoulder. Hind bends retain their original
  // silhouette, with hock timing independent from the front wrists.
  double side=fore?1:Math.Sign((fx[leg]-rx[leg])*(ky[leg]-ry[leg])-(fy[leg]-ry[leg])*(kx[leg]-rx[leg]));
  return new double[]{root[0]+along*vx/d-side*height*vy/d,root[1]+along*vy/d+side*height*vx/d,foot[0],foot[1]-1,a,b,ankleX,ankleY,last,root[0],root[1]};
 }
 static void Limb(byte[] src,byte[] dst,int leg,double phase){
  double[] joints=Joints(leg,phase);
  byte[] surface=new byte[dst.Length];
  // One continuous surface. Every neighbouring source cell shares the
  // same transformed boundary, including across the wrist/hock seams.
  for(int y=60;y<=81;y++)for(int x=29;x<109;x++){
   int k=(y*W+x)*4;if(src[k+3]!=255)continue;
   double[] a=Skin(x-.5,y-.5,leg,joints),b=Skin(x+.5,y-.5,leg,joints),c=Skin(x+.5,y+.5,leg,joints),d=Skin(x-.5,y+.5,leg,joints);
   Triangle(surface,src,k,a,b,c);Triangle(surface,src,k,a,c,d);
  }
  RepairRasterSeams(surface);CloseRasterPinholes(surface);Overlay(dst,surface);
 }
 static void RepairRasterSeams(byte[] p){
  // Shared mesh edges are continuous geometrically. At pixel resolution
  // a diagonal edge can still miss one centre. Join only these tiny gaps.
  bool[] seen=new bool[W*H];var groups=new List<List<int>>();
  for(int i=0;i<seen.Length;i++)if(!seen[i]&&p[i*4+3]==255){
   var group=new List<int>();var queue=new Queue<int>();queue.Enqueue(i);seen[i]=true;
   while(queue.Count>0){int n=queue.Dequeue();group.Add(n);int x=n%W,y=n/W;
    for(int dy=-1;dy<=1;dy++)for(int dx=-1;dx<=1;dx++){int xx=x+dx,yy=y+dy;if(xx<0||xx>=W||yy<0||yy>=H)continue;int j=yy*W+xx;if(!seen[j]&&p[j*4+3]==255){seen[j]=true;queue.Enqueue(j);}}
   }groups.Add(group);
  }
  if(groups.Count<2)return;
  groups.Sort((a,b)=>b.Count.CompareTo(a.Count));var connected=groups[0];
  for(int i=1;i<groups.Count;i++){
   int best=Int32.MaxValue,start=0,end=0;
   foreach(int a in connected)foreach(int b in groups[i]){int dx=a%W-b%W,dy=a/W-b/W,d=dx*dx+dy*dy;if(d<best){best=d;start=a;end=b;}}
   if(best>9)throw new InvalidOperationException("A limb mesh contains a non-raster separation.");
   int steps=Math.Max(Math.Abs(start%W-end%W),Math.Abs(start/W-end/W));
   for(int step=1;step<steps;step++){
    int x=(int)Math.Round(Lerp(start%W,end%W,(double)step/steps)),y=(int)Math.Round(Lerp(start/W,end/W,(double)step/steps));
    Array.Copy(p,start*4,p,(y*W+x)*4,4);connected.Add(y*W+x);
   }connected.AddRange(groups[i]);
  }
 }
 static double Lerp(double a,double b,double t){return a+(b-a)*t;}
 static double Clamp(double t){return Math.Max(0,Math.Min(1,t));}
 static double[] Skin(double x,double y,int leg,double[] j){
  double[] fx={48,95,68,77},fy={81,81,80,81},rx={53,80,57,76},kx={46,88,62,74},ky={70,70,72,70},ax={46,92,66,75};
  double[] sx={rx[leg],kx[leg],ax[leg],fx[leg]},sy={60,ky[leg],77,fy[leg]};
  double[] tx={j[9],j[0],j[6],j[2]},ty={j[10],j[1],j[7],j[3]};
  int segment=y<sy[1]?0:(y<sy[2]?1:2);
  double t=Clamp((y-sy[segment])/(sy[segment+1]-sy[segment]));
  double sourceX=Lerp(sx[segment],sx[segment+1],t),targetX=Lerp(tx[segment],tx[segment+1],t),targetY=Lerp(ty[segment],ty[segment+1],t);
  double[] angles=new double[3];for(int i=0;i<3;i++)angles[i]=Math.Atan2(ty[i+1]-ty[i],tx[i+1]-tx[i])-Math.Atan2(sy[i+1]-sy[i],sx[i+1]-sx[i]);
  double angle=angles[segment];
  if(y>sy[1]-2&&y<sy[1]+2)angle=Lerp(angles[0],angles[1],Smooth((y-sy[1]+2)/4));
  if(y>sy[2]-1.5&&y<sy[2]+1.5)angle=Lerp(angles[1],angles[2],Smooth((y-sy[2]+1.5)/3));
  double footBlend=Smooth(Clamp((y-(fy[leg]-4.5))/2));
  // Preserve the entire three-row painted paw, not only its last row.
  // Integer translation keeps its shape, colors and dimensions identical.
  if(footBlend>=1)return new double[]{x+PawShift(j[2]-fx[leg]),y+Math.Round(j[3]-fy[leg])};
  targetX=Lerp(targetX,sourceX+j[2]-fx[leg],footBlend);
  targetY=Lerp(targetY,y+j[3]-fy[leg],footBlend);angle*=1-footBlend;
  double offset=x-sourceX;
  return new double[]{targetX+offset*Math.Cos(angle),targetY+offset*Math.Sin(angle)};
 }
 static double Cross(double[] a,double[] b,double x,double y){return (b[0]-a[0])*(y-a[1])-(b[1]-a[1])*(x-a[0]);}
 static void Triangle(byte[] dst,byte[] source,int color,double[] a,double[] b,double[] c){
  int x0=Math.Max(0,(int)Math.Ceiling(Math.Min(a[0],Math.Min(b[0],c[0]))-1e-8)),x1=Math.Min(W-1,(int)Math.Floor(Math.Max(a[0],Math.Max(b[0],c[0]))+1e-8));
  int y0=Math.Max(0,(int)Math.Ceiling(Math.Min(a[1],Math.Min(b[1],c[1]))-1e-8)),y1=Math.Min(H-1,(int)Math.Floor(Math.Max(a[1],Math.Max(b[1],c[1]))+1e-8));
  for(int y=y0;y<=y1;y++)for(int x=x0;x<=x1;x++){
   double p=Cross(a,b,x,y),q=Cross(b,c,x,y),r=Cross(c,a,x,y);
   if((p>=-1e-8&&q>=-1e-8&&r>=-1e-8)||(p<=1e-8&&q<=1e-8&&r<=1e-8))Array.Copy(source,color,dst,(y*W+x)*4,4);
  }
 }
 public static byte[] IsolatedLimb(Model model,int leg,double phase){byte[] dst=new byte[W*H*4];Limb(model.Parts[leg],dst,leg,phase);return Large(dst);}
 static void TailLayer(byte[] src,byte[] dst,double phase){
  // The same single tail follows the pelvis with a delayed soft rotation.
  double angle=Pitch(phase-.06)*.45+.045*Math.Sin(phase*Math.PI*2-1.25)*(entering?Smooth(entry):1),cs=Math.Cos(angle),sn=Math.Sin(angle);
  double[] root=Anchor(55,52,phase);double ax=root[0],ay=root[1];
  for(int y=25;y<76;y++)for(int x=8;x<58;x++){
   double dx=x-ax,dy=y-ay;int xx=(int)Math.Round(55+cs*dx+sn*dy),yy=(int)Math.Round(52-sn*dx+cs*dy);
   if(xx<0||xx>=W||yy<0||yy>=H)continue;int k=(yy*W+xx)*4;
   if(src[k+3]==255)Array.Copy(src,k,dst,(y*W+x)*4,4);
  }
 }
 public static byte[] Walk(Model model,double phase){
  double[] angles=UpperSkinAngles(phase);upperHip=angles[0];upperFore=angles[1];upperCached=true;
  byte[] dst=new byte[W*H*4];
  Limb(model.Parts[2],dst,2,phase);Limb(model.Parts[3],dst,3,phase);
  Limb(model.Parts[0],dst,0,phase);Limb(model.Parts[1],dst,1,phase);
  TailLayer(model.Parts[4],dst,phase);
  // Move the painted hip, shoulder and belly surface with their anchors.
  // Shared cell edges preserve a solid coat. No new shading or alpha blend.
  for(int x=0;x<W;x++){
   for(int y=0;y<H;y++){
    int k=(y*W+x)*4;if(model.Parts[5][k+3]!=255)continue;
    if(x>=79&&y<=55)continue;
    double[] a=BodyPoint(x-.5,y-.5,phase),b=BodyPoint(x+.5,y-.5,phase),c=BodyPoint(x+.5,y+.5,phase),d=BodyPoint(x-.5,y+.5,phase);
    Triangle(dst,model.Parts[5],k,a,b,c);Triangle(dst,model.Parts[5],k,a,c,d);
   }
  }
  // The original head stays steady. The neck overlap follows the shoulder.
  int headShift=entering?(int)Math.Round(Smooth(entry)):1;
  for(int x=79;x<W;x++)for(int y=0;y<=55;y++){
   int k=(y*W+x)*4;if(model.Parts[5][k+3]!=255)continue;
   if(y<35){
    double[] a=EarPoint(x-.5,y-.5,phase),b=EarPoint(x+.5,y-.5,phase),c=EarPoint(x+.5,y+.5,phase),d=EarPoint(x-.5,y+.5,phase);
    Triangle(dst,model.Parts[5],k,a,b,c);Triangle(dst,model.Parts[5],k,a,c,d);
   }else Array.Copy(model.Parts[5],k,dst,((y+headShift)*W+x)*4,4);
   if(y==55){int shift=(int)Math.Round(BodyOffset(x,phase));for(int dy=headShift;dy<=shift;dy++)Array.Copy(model.Parts[5],k,dst,((y+dy)*W+x)*4,4);}
  }
  upperCached=false;CloseRasterPinholes(dst);return Large(dst);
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
  byte[] dst=Small(PawSurface(model,leg,phase));double xsum=0,n=0,ymax=0;
  for(int y=0;y<H;y++)for(int x=0;x<W;x++)if(dst[(y*W+x)*4+3]>0){xsum+=x;n++;ymax=Math.Max(ymax,y+1);}
  if(n==0)throw new InvalidOperationException("An approved paw disappeared.");return new double[]{xsum/n,ymax,n};
 }
 public static byte[] PawSurface(Model model,int leg,double phase){
  int[] bottom={81,81,80,81};byte[] paw=new byte[W*H*4],dst=new byte[paw.Length];
  for(int y=bottom[leg]-2;y<=bottom[leg];y++)for(int x=0;x<W;x++){
   int k=(y*W+x)*4;if(model.Parts[leg][k+3]>0)Array.Copy(model.Parts[leg],k,paw,k,4);
  }
  Limb(paw,dst,leg,phase);return Large(dst);
 }
 public static double[] ActualPawAt(Model model,int leg,double phase,double root,int facing){
  positioned=true;rootPosition=root;direction=facing;
  try{return ActualPaw(model,leg,phase);}finally{positioned=false;}
 }
 public static string PawShape(byte[] large){
  byte[] p=Small(large);int left=W,right=-1,top=H,bottom=-1;
  for(int y=0;y<H;y++)for(int x=0;x<W;x++)if(p[(y*W+x)*4+3]==255){left=Math.Min(left,x);right=Math.Max(right,x);top=Math.Min(top,y);bottom=Math.Max(bottom,y);}
  if(right<left)throw new InvalidOperationException("Missing paw surface.");
  int width=right-left+1,height=bottom-top+1;byte[] q=new byte[width*height*4];
  for(int y=0;y<height;y++)Array.Copy(p,((top+y)*W+left)*4,q,y*width*4,width*4);
  return width+"x"+height+":"+PixelKey(q);
 }
 public static double VisiblePaw(byte[] fox,byte[] paw){
  int total=0,matched=0;for(int k=0;k<paw.Length;k+=4)if(paw[k+3]==255){total++;if(fox[k+3]==255&&Color(fox,k)==Color(paw,k))matched++;}
  return total==0?0:(double)matched/total;
 }
}








