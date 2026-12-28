using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;
using System.Windows;
using System.Windows.Media;
using System.Windows.Interop;
using System.Windows.Threading;
using System.Windows.Controls;
using Forms=System.Windows.Forms;
using Drawing=System.Drawing;

namespace Snow {
 static class Native {
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern int GetClassName(IntPtr w,StringBuilder s,int n);
  [DllImport("user32.dll")] public static extern IntPtr FindWindow(string c,string n);
  [DllImport("user32.dll")] public static extern IntPtr FindWindowEx(IntPtr p,IntPtr a,string c,string n);
  [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc fn,IntPtr l);
  delegate bool EnumProc(IntPtr w,IntPtr l);
  [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr w,int n);
  [DllImport("user32.dll")] public static extern int SetWindowLong(IntPtr w,int n,int v);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr w,out uint id);
  [DllImport("user32.dll")] static extern IntPtr SendMessageTimeout(IntPtr w,uint m,IntPtr a,IntPtr b,uint f,uint timeout,out IntPtr result);
  [DllImport("user32.dll")] static extern bool ClientToScreen(IntPtr w,ref POINT p);
  [DllImport("kernel32.dll")] static extern IntPtr OpenProcess(uint a,bool i,uint id);
  [DllImport("kernel32.dll")] static extern IntPtr VirtualAllocEx(IntPtr p,IntPtr a,UIntPtr n,uint t,uint protect);
  [DllImport("kernel32.dll")] static extern bool VirtualFreeEx(IntPtr p,IntPtr a,UIntPtr n,uint t);
  [DllImport("kernel32.dll")] static extern bool WriteProcessMemory(IntPtr p,IntPtr a,byte[] b,int n,out UIntPtr written);
  [DllImport("kernel32.dll")] static extern bool ReadProcessMemory(IntPtr p,IntPtr a,byte[] b,int n,out UIntPtr read);
  [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr p);
  [StructLayout(LayoutKind.Sequential)] struct POINT {public int X,Y;}
  [StructLayout(LayoutKind.Sequential)] struct RECT {public int L,T,R,B;}
  [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr w,out RECT r);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr w);
  [DllImport("user32.dll")] static extern bool IsIconic(IntPtr w);
  [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr w,int a,out int v,int n);
  public static List<Rect> Covers(Matrix m,double left,double top){
   var result=new List<Rect>();uint own=(uint)System.Diagnostics.Process.GetCurrentProcess().Id;
   EnumWindows(delegate(IntPtr w,IntPtr l){
    if(!IsWindowVisible(w)||IsIconic(w))return true;
    uint pid;GetWindowThreadProcessId(w,out pid);if(pid==own)return true;
    var name=new StringBuilder(160);GetClassName(w,name,name.Capacity);
    string c=name.ToString();if(c=="Progman"||c=="WorkerW"||c=="Shell_TrayWnd"||c=="Shell_SecondaryTrayWnd")return true;
    int cloak;if(DwmGetWindowAttribute(w,14,out cloak,4)==0&&cloak!=0)return true;
    RECT r;if(!GetWindowRect(w,out r)||r.R-r.L<10||r.B-r.T<10)return true;
    Point a=m.Transform(new Point(r.L,r.T)),b=m.Transform(new Point(r.R,r.B));
    result.Add(new Rect(a.X-left,a.Y-top,b.X-a.X,b.Y-a.Y));return true;
   },IntPtr.Zero);return result;
  }
  public static bool DesktopActive() {
   var w=GetForegroundWindow(); if(w==IntPtr.Zero)return true;
   var s=new StringBuilder(160);GetClassName(w,s,s.Capacity);
   return s.ToString()=="Progman"||s.ToString()=="WorkerW"||s.ToString()=="SHELLDLL_DefView"||s.ToString()=="SysListView32";
  }
  static IntPtr DesktopList(){
   IntPtr v=FindWindowEx(FindWindow("Progman",null),IntPtr.Zero,"SHELLDLL_DefView",null);
   if(v==IntPtr.Zero)EnumWindows(delegate(IntPtr w,IntPtr l){v=FindWindowEx(w,IntPtr.Zero,"SHELLDLL_DefView",null);return v==IntPtr.Zero;},IntPtr.Zero);
   return v==IntPtr.Zero?IntPtr.Zero:FindWindowEx(v,IntPtr.Zero,"SysListView32",null);
  }
  public static List<Rect> Icons(Matrix fromDevice, double left,double top){
   var list=new List<Rect>();var w=DesktopList();if(w==IntPtr.Zero)return list;
   IntPtr count; if(SendMessageTimeout(w,0x1004,IntPtr.Zero,IntPtr.Zero,2,200,out count)==IntPtr.Zero)return list;
   uint pid;GetWindowThreadProcessId(w,out pid);var p=OpenProcess(0x0008|0x0010|0x0020,false,pid);
   if(p==IntPtr.Zero)return list;IntPtr mem=IntPtr.Zero;
   try{
    mem=VirtualAllocEx(p,IntPtr.Zero,(UIntPtr)16,0x3000,4);if(mem==IntPtr.Zero)return list;
    for(int i=0;i<Math.Min(250,count.ToInt32());i++){
     byte[] b=new byte[16];b[0]=1;UIntPtr n;IntPtr result;
     if(!WriteProcessMemory(p,mem,b,16,out n))continue;
     if(SendMessageTimeout(w,0x100E,(IntPtr)i,mem,2,150,out result)==IntPtr.Zero||result==IntPtr.Zero)continue;
     if(!ReadProcessMemory(p,mem,b,16,out n))continue;
     POINT a=new POINT{X=BitConverter.ToInt32(b,0),Y=BitConverter.ToInt32(b,4)},z=new POINT{X=BitConverter.ToInt32(b,8),Y=BitConverter.ToInt32(b,12)};
     if(!ClientToScreen(w,ref a)||!ClientToScreen(w,ref z))continue;
     Point q=fromDevice.Transform(new Point(a.X,a.Y)),r=fromDevice.Transform(new Point(z.X,z.Y));
     if(r.X-q.X>8&&r.X-q.X<180)list.Add(new Rect(q.X-left,q.Y-top,r.X-q.X,r.Y-q.Y));
    }
   }finally{if(mem!=IntPtr.Zero)VirtualFreeEx(p,mem,UIntPtr.Zero,0x8000);CloseHandle(p);}
   return list;
  }
 }
 class Flake { public double x,y,r,v,phase; }
 class Overlay:FrameworkElement {
  public bool SnowOn=true,LightsOn=true,IconSnow=true,AllWindows=false;public double Brightness=.85;
  public PetWorld Pets; public bool desktop=true;public List<Rect> Covers=new List<Rect>();public List<Rect> Icons=new List<Rect>(); Random rng=new Random();List<Flake> flakes=new List<Flake>();
  double[] bank=new double[160];double age=0,t=0;bool initialized;
  static readonly Color[] Colorset={Color.FromRgb(255,87,104),Color.FromRgb(255,218,124),Color.FromRgb(87,231,173),Color.FromRgb(116,180,255)};
  double Rand(){return rng.NextDouble();}
  void Reset(Flake f,bool anywhere){f.x=Rand()*ActualWidth;f.y=anywhere?Rand()*ActualHeight:-10;f.r=.7+Rand()*2.2;f.v=25+Rand()*66;f.phase=Rand()*6.28;}
  public void Tick(){
   if(ActualWidth<5||ActualHeight<5)return;
   if(!initialized){for(int i=0;i<100;i++){var f=new Flake();Reset(f,true);flakes.Add(f);}initialized=true;}
   double dt=1.0/30;t+=dt;
   if(SnowOn&&(desktop||AllWindows)){age=Math.Min(1,age+dt/45);
    foreach(var f in flakes){f.y+=f.v*dt;f.x+=Math.Sin(t*.9+f.phase)*.65;if(f.x<0)f.x+=ActualWidth;if(f.x>ActualWidth)f.x-=ActualWidth;
     int k=Math.Max(0,Math.Min(159,(int)(f.x/ActualWidth*159)));
     if(f.y>ActualHeight-HeightAt(k)){
      for(int j=-3;j<=3;j++){int n=k+j;if(n>=0&&n<160)bank[n]=Math.Min(12,bank[n]+.55*(1-Math.Abs(j)/4.0));}Reset(f,false);
     }
    }
   }
   InvalidateVisual();
  }
  public double BankHeight(double x){return HeightAt(Math.Max(0,Math.Min(159,(int)(x/Math.Max(1,ActualWidth)*159))));}
  public void PetDeposit(double x){int i=Math.Max(0,Math.Min(159,(int)(x/Math.Max(1,ActualWidth)*159)));bank[i]=Math.Min(12,bank[i]+3);}
  double HeightAt(int i){double x=i/159.0;return age*(7+8*Math.Sin(x*12.7+1)*Math.Sin(x*12.7+1)+9*Math.Sin(x*24+.8)*Math.Sin(x*24+.8))+bank[i];}
  static SolidColorBrush Brush(Color c){return new SolidColorBrush(c);}
  void Cap(DrawingContext dc,double x,double y,double w,double h){
   if(h<.5)return;var g=new StreamGeometry();using(var p=g.Open()){p.BeginFigure(new Point(x,y+1),true,true);p.BezierTo(new Point(x+w*.05,y-h*.8),new Point(x+w*.25,y-h*1.1),new Point(x+w*.45,y-h*.78),true,false);p.BezierTo(new Point(x+w*.65,y-h*1.3),new Point(x+w*.87,y-h*.68),new Point(x+w,y+1),true,false);p.LineTo(new Point(x,y+1),true,false);}
   dc.DrawGeometry(new LinearGradientBrush(Color.FromArgb(240,255,255,255),Color.FromArgb(205,176,208,235),90),null,g);
  }
  protected override void OnRender(DrawingContext dc){
   base.OnRender(dc);double w=ActualWidth,h=ActualHeight;if(w<5||h<5||(!desktop&&!AllWindows))return;
   if(SnowOn){
    foreach(var f in flakes){dc.DrawEllipse(Brush(Color.FromArgb((byte)(110+f.r*40),255,255,255)),null,new Point(f.x,f.y),f.r,f.r);}
    var g=new StreamGeometry();using(var p=g.Open()){p.BeginFigure(new Point(0,h),true,true);for(int i=0;i<160;i++)p.LineTo(new Point(i*w/159,h-HeightAt(i)),true,false);p.LineTo(new Point(w,h),true,false);}
    dc.DrawGeometry(new LinearGradientBrush(Color.FromArgb(228,248,252,255),Color.FromArgb(207,163,195,220),90),null,g);
    if(IconSnow&&desktop)foreach(var r in Icons)if(r.Right>0&&r.Left<w&&r.Top>0&&r.Top<h)Cap(dc,r.X+r.Width*.11,r.Y+5,r.Width*.78,Math.Min(12,r.Width*.23)*age);
   }
   if(Pets!=null)Pets.Draw(dc);
   if(LightsOn){var wire=new StreamGeometry();using(var p=wire.Open()){p.BeginFigure(new Point(0,10),false,false);for(int i=1;i<=Math.Ceiling(w/130);i++)p.QuadraticBezierTo(new Point(i*130-65,34),new Point(i*130,10),true,false);}dc.DrawGeometry(null,new Pen(Brush(Color.FromArgb(150,45,75,60)),1),wire);
    for(int i=0;i<w/30;i++){double x=i*30+12,u=(x%130)/130;double y=10+48*u*(1-u);Color c=Colorset[i%4];double b=Brightness;
     if(b>.01){var glow=new RadialGradientBrush(Color.FromArgb((byte)(150*b),c.R,c.G,c.B),Color.FromArgb(0,c.R,c.G,c.B));dc.DrawEllipse(glow,null,new Point(x,y+4),6+12*b,6+12*b);}
     dc.DrawRoundedRectangle(Brush(Color.FromArgb(160,45,64,59)),null,new Rect(x-2,y-2,4,4),1,1);
     dc.DrawEllipse(Brush(Color.FromRgb((byte)(c.R*(.27+.73*b)),(byte)(c.G*(.27+.73*b)),(byte)(c.B*(.27+.73*b)))),null,new Point(x,y+4),3.1,4.8);
    }
   }
  }
 }
 
 class PetWorld {
  class Creature {public int id,state,dir=1;public double x,y,tx,ty,fx,fy,progress,duration,t,wait=.6,happy,vy,cooldown=1.5,windup,throwPose,surprise;public bool drag,carry;public PetWindow window;public House house;}
  class House {public double x;public int blocks;}
  class Angel {public double x,life=8;}
  class Ball {public double x,y,sx,sy,tx,ty,t,d;public Creature target;}
  class Splat {public double x,y,r,life,max;public double[] dx=new double[8],dy=new double[8],rr=new double[8];}
  readonly Overlay overlay;readonly Window host;readonly Random rng=new Random();readonly List<Creature> pets=new List<Creature>();readonly List<House> houses=new List<House>();
  readonly List<Ball> balls=new List<Ball>();readonly List<Splat> splats=new List<Splat>();readonly List<Angel> angels=new List<Angel>();
  public bool Enabled=true,FightOn=true;double w,h;
  public PetWorld(Overlay overlay,Window host){this.overlay=overlay;this.host=host;}
  static double Clamp(double x,double a,double b){return Math.Max(a,Math.Min(b,x));}
  double R(double a,double b){return a+rng.NextDouble()*(b-a);}
  double Floor(double x){return h-(overlay.SnowOn?overlay.BankHeight(x):0)-2;}
  public void Close(){foreach(var p in pets)p.window.Close();}
  public void Tick(){
   bool show=Enabled;w=overlay.ActualWidth;h=overlay.ActualHeight;
   if(!show||w<100||h<100){foreach(var p in pets)if(p.window.IsVisible)p.window.Hide();balls.Clear();splats.Clear();return;}
   if(houses.Count==0){houses.Add(new House{x=w*.15});houses.Add(new House{x=w*.84});}
   while(pets.Count<3){int i=pets.Count;double x=w*(.16+i*.23);var p=new Creature{id=i,x=x,y=Floor(x),wait=.8+i*.8,cooldown=R(1.2,3.8)};p.window=new PetWindow(p,this);pets.Add(p);}
   foreach(var p in pets){p.x=Clamp(p.x,24,w-24);p.y=Clamp(p.y,49,Floor(p.x));p.t+=.033;p.happy=Math.Max(0,p.happy-.033);if(!p.drag)Move(p);Fight(p);Position(p);bool visible=overlay.AllWindows; if(!visible){visible=true;var bounds=new Rect(p.x-24,p.y-50,48,54);foreach(var r in overlay.Covers)if(r.IntersectsWith(bounds)){visible=false;break;}} if(visible&&!p.window.IsVisible)p.window.Show();else if(!visible&&p.window.IsVisible&&!p.drag)p.window.Hide();p.window.art.InvalidateVisual();}
   if(FightOn&&overlay.SnowOn)AdvanceBalls();else{balls.Clear();splats.Clear();}
   for(int i=angels.Count-1;i>=0;i--){angels[i].life-=.033;if(angels[i].life<=0||!overlay.SnowOn)angels.RemoveAt(i);}
  }
  void Fight(Creature p){
   const double dt=.033;p.throwPose=Math.Max(0,p.throwPose-dt);p.surprise=Math.Max(0,p.surprise-dt);
   if(!FightOn||!overlay.SnowOn||p.drag||p.state>=8){p.windup=0;return;}
   if(p.windup>0){p.windup-=dt;if(p.windup<=0)Throw(p);return;}
   p.cooldown-=dt;if(p.cooldown<=0&&!p.carry&&p.state!=3&&p.state!=6&&p.state!=7){p.windup=.42;p.cooldown=R(3.2,6.6);p.happy=.55;}
  }
  void Throw(Creature p){
   if(balls.Count>=8)return;Creature target=null;double best=double.MaxValue;
   foreach(var q in pets)if(q!=p&&!q.drag){double distance=Math.Sqrt((q.x-p.x)*(q.x-p.x)+(q.y-p.y)*(q.y-p.y));if(distance<best){best=distance;target=q;}}
   if(rng.Next(5)==0)target=null;var b=new Ball{target=target,tx=Clamp(target!=null?target.x:R(20,w-20),9,w-9),ty=Clamp(target!=null?target.y-20:R(45,Math.Max(46,h-65)),10,h-10)};
   p.dir=b.tx>=p.x?1:-1;b.x=b.sx=p.x+p.dir*12;b.y=b.sy=p.y-18;b.d=Clamp(Math.Sqrt((b.tx-b.x)*(b.tx-b.x)+(b.ty-b.y)*(b.ty-b.y))/340,.32,1.15);p.throwPose=.24;balls.Add(b);
  }
  void AdvanceBalls(){
   for(int i=balls.Count-1;i>=0;i--){var b=balls[i];b.t+=.033;double u=Math.Min(1,b.t/b.d);b.x=b.sx+(b.tx-b.sx)*u;b.y=b.sy+(b.ty-b.sy)*u-Math.Sin(u*Math.PI)*Math.Min(60,Math.Abs(b.tx-b.sx)*.2+13);
    if(u>=1){var a=new Splat{x=b.tx,y=b.ty,r=R(8,13),life=R(1.9,2.8)};a.max=a.life;for(int j=0;j<8;j++){a.dx[j]=R(-1.25,1.25);a.dy[j]=R(-.8,.8);a.rr[j]=R(.16,.42);}splats.Add(a);if(splats.Count>9)splats.RemoveAt(0);
     if(b.target!=null&&Math.Abs(b.target.x-b.tx)<32&&Math.Abs(b.target.y-20-b.ty)<32){b.target.surprise=.8;b.target.cooldown=Math.Min(b.target.cooldown,.55);}balls.RemoveAt(i);}
   }
   for(int i=splats.Count-1;i>=0;i--){splats[i].life-=.033;if(splats[i].life<=0)splats.RemoveAt(i);}
  }
  void DrawFight(DrawingContext dc){
    foreach(var b in balls){dc.DrawEllipse(new SolidColorBrush(Color.FromRgb(177,208,230)),null,new Point(b.x,b.y+1),5.6,5.6);dc.DrawEllipse(Brushes.White,null,new Point(b.x,b.y),4.8,4.8);}
    foreach(var a in splats){byte alpha=(byte)(215*Clamp(a.life/.85,0,1));var snow=new SolidColorBrush(Color.FromArgb(alpha,248,252,255));var shadow=new SolidColorBrush(Color.FromArgb((byte)(alpha*.65),180,208,229));double y=a.y+(a.max-a.life)*1.5;
     dc.DrawEllipse(shadow,null,new Point(a.x,y),a.r,a.r*.65);dc.DrawEllipse(snow,null,new Point(a.x,y),a.r*.86,a.r*.52);
     for(int j=0;j<8;j++)dc.DrawEllipse(snow,null,new Point(a.x+a.dx[j]*a.r,y+a.dy[j]*a.r),a.rr[j]*a.r,a.rr[j]*a.r);
    }
  }
  void Position(Creature p){p.window.Left=host.Left+p.x-24;p.window.Top=host.Top+p.y-50;}
  bool Supported(Creature p){if(p.y>=Floor(p.x)-5||p.y<=50)return true;foreach(var r in overlay.Icons)if(p.x>=r.Left-3&&p.x<=r.Right+3&&Math.Abs(p.y-(r.Top-2))<6)return true;return false;}
  void Choose(Creature p){
   bool ground=p.y>=Floor(p.x)-18;int q=rng.Next(10);
   if(ground&&overlay.SnowOn&&q>=7){p.carry=false;p.windup=0;p.y=Floor(p.x);if(q==7){p.state=8;p.tx=Clamp(p.x+(p.x<w/2?1:-1)*R(85,145),26,w-26);p.wait=1.5;}else if(q==8){p.state=9;p.wait=1.5;angels.Add(new Angel{x=p.x});if(angels.Count>4)angels.RemoveAt(0);}else{p.state=10;p.wait=R(2,3.8);}return;}
   if(ground&&overlay.SnowOn&&q<=2){House best=houses[0];foreach(var a in houses)if(Math.Abs(a.x-p.x)<Math.Abs(best.x-p.x))best=a;p.house=best;p.tx=Clamp(best.x+(p.id%2==0?25:-25),25,w-25);p.carry=true;p.state=4;return;}
   if(ground&&q==3){p.tx=p.x<w/2?25:w-25;p.state=2;return;}
   if(p.y<70){p.tx=p.x<w/2?w-25:25;p.state=5;return;}
   if(!ground&&q==0){p.state=7;p.vy=0;return;}
   p.fx=p.x;p.fy=p.y;var candidates=new List<Rect>();foreach(var r in overlay.Icons)if(r.Top>=45&&r.Top<h-35&&r.Left>=0&&r.Right<=w&&Math.Abs(r.Left+r.Width/2-p.x)+Math.Abs(r.Top-p.y)>20)candidates.Add(r);
   if(candidates.Count>0){var r=candidates[rng.Next(candidates.Count)];p.tx=Clamp(r.Left+r.Width/2,24,w-24);p.ty=Clamp(r.Top-2,49,Floor(p.tx));}else{if(!ground){p.state=7;p.vy=0;return;}p.tx=R(25,w-25);p.ty=Floor(p.tx);}
   p.progress=0;p.duration=Clamp(Math.Sqrt((p.tx-p.x)*(p.tx-p.x)+(p.ty-p.y)*(p.ty-p.y))/180,.6,3);p.state=6;
  }
  void Move(Creature p){
   const double dt=.033;
   if(p.state>=8){if(!overlay.SnowOn){p.state=0;p.wait=.4;return;}p.wait-=dt;p.y=Floor(p.x);if(p.state==8){double dd=p.tx-p.x;p.dir=dd>=0?1:-1;p.x+=p.dir*Math.Min(Math.Abs(dd),140*dt);if(Math.Abs(dd)<1)p.wait=0;}if(p.wait<=0){p.state=0;p.wait=R(.3,.8);p.happy=.8;}return;}
   if(p.state==0){if(!Supported(p)){p.state=7;p.vy=0;return;}p.wait-=dt;if(p.wait<=0)Choose(p);return;}
   if(p.state==3){p.y=Math.Max(49,p.y-55*dt);if(p.y<=49){p.state=5;p.tx=p.x<w/2?w-25:25;p.happy=1.5;}return;}
   if(p.state==6){p.progress=Math.Min(1,p.progress+dt/p.duration);double u=p.progress,v=u*u*(3-2*u);p.x=p.fx+(p.tx-p.fx)*v;p.y=Clamp(p.fy+(p.ty-p.fy)*v-Math.Sin(u*Math.PI)*18,49,Floor(p.x));p.dir=p.tx>=p.fx?1:-1;if(u>=1){p.state=Supported(p)?0:7;p.vy=0;p.wait=R(.5,1.3);}return;}
   if(p.state==7){double prev=p.y;p.vy+=280*dt;p.y+=p.vy*dt;foreach(var r in overlay.Icons){double y=r.Top-2;if(y>=49&&p.x>=r.Left&&p.x<=r.Right&&prev<y&&p.y>=y){p.y=y;p.vy=0;p.state=0;p.wait=.9;p.happy=.8;return;}}if(p.y>=Floor(p.x)){p.y=Floor(p.x);p.state=0;p.wait=.8;p.happy=1.5;}return;}
   double dx=p.tx-p.x;p.dir=dx>=0?1:-1;p.x+=Math.Sign(dx)*Math.Min(Math.Abs(dx),48*dt);p.y=p.state==5?49:Floor(p.x);
   if(Math.Abs(p.tx-p.x)<1){if(p.state==2){p.state=3;return;}if(p.state==4&&p.house!=null){if(p.house.blocks<8){p.house.blocks++;overlay.PetDeposit(p.x);}p.carry=false;p.happy=1.7;}p.state=0;p.wait=R(.5,1.3);}
  }
  public void Draw(DrawingContext dc){if(!Enabled||!overlay.SnowOn)return;foreach(var a in houses){if(a.blocks<1)continue;double r=20+a.blocks*4.5,ht=r*(.66+a.blocks*.035),y=Floor(a.x)+3,x=a.x;var geo=new StreamGeometry();using(var c=geo.Open()){c.BeginFigure(new Point(x-r,y),true,true);c.BezierTo(new Point(x-r,y-ht*.65),new Point(x-r*.55,y-ht),new Point(x,y-ht),true,false);c.BezierTo(new Point(x+r*.62,y-ht),new Point(x+r,y-ht*.53),new Point(x+r,y),true,false);}
   dc.DrawGeometry(new LinearGradientBrush(Color.FromRgb(251,253,255),Color.FromRgb(153,187,214),90),new Pen(new SolidColorBrush(Color.FromRgb(66,101,128)),1.6),geo);
   dc.PushClip(geo);var pen=new Pen(new SolidColorBrush(Color.FromRgb(109,145,173)),1.25);int n=a.blocks/2+1;for(int i=1;i<n;i++){double yy=y-ht*i/n;dc.DrawLine(pen,new Point(x-r,yy),new Point(x+r,yy));for(int j=-3;j<=3;j++){double xx=x+(j+(i%2)*.5)*r*.37;dc.DrawLine(pen,new Point(xx,yy),new Point(xx,yy+ht/n));}}dc.Pop();
   if(a.blocks>=3)dc.DrawRoundedRectangle(new SolidColorBrush(Color.FromRgb(68,103,130)),null,new Rect(x-r*.31,y-ht*.67,r*.62,ht*.67),r*.3,r*.3);
   if(a.blocks>=8)dc.DrawEllipse(new SolidColorBrush(Color.FromRgb(255,209,129)),null,new Point(x+r*.52,y-ht*.45),2.5,2.5);
  }foreach(var a in angels){byte alpha=(byte)(140*Clamp(a.life/2,0,1));var b=new SolidColorBrush(Color.FromArgb(alpha,155,187,213));var light=new SolidColorBrush(Color.FromArgb(alpha,213,233,247));double y=Floor(a.x)-6;dc.DrawEllipse(b,null,new Point(a.x-10,y-4),10,10);dc.DrawEllipse(b,null,new Point(a.x+10,y-4),10,10);dc.DrawEllipse(light,null,new Point(a.x,y),7,13);dc.DrawEllipse(light,null,new Point(a.x,y-15),5,5);}DrawFight(dc);}
  class PetWindow:Window {
   public PetArt art;Point offset;double startX,startY;
   public PetWindow(Creature p,PetWorld m){
    Width=48;Height=54;WindowStyle=WindowStyle.None;AllowsTransparency=true;Background=Brushes.Transparent;ShowActivated=false;ShowInTaskbar=false;Topmost=true;ResizeMode=ResizeMode.NoResize;
    art=new PetArt(p);Content=art;
    SourceInitialized+=(s,e)=>{var handle=new WindowInteropHelper(this).Handle;Native.SetWindowLong(handle,-20,Native.GetWindowLong(handle,-20)|0x08000000|0x80);};
    art.MouseLeftButtonDown+=(s,e)=>{p.drag=true;p.carry=false;p.windup=0;startX=p.x;startY=p.y;offset=e.GetPosition(art);art.CaptureMouse();e.Handled=true;};
    art.MouseMove+=(s,e)=>{if(!p.drag)return;var pos=e.GetPosition(art);p.x=Clamp(p.x+pos.X-offset.X,24,m.w-24);p.y=Clamp(p.y+pos.Y-offset.Y,49,m.Floor(p.x));m.Position(p);art.InvalidateVisual();};
    art.MouseLeftButtonUp+=(s,e)=>{p.drag=false;art.ReleaseMouseCapture();p.happy=1.8;p.vy=0;p.wait=.7;if(Math.Abs(p.x-startX)+Math.Abs(p.y-startY)<5&&m.FightOn&&m.overlay.SnowOn){p.windup=.15;p.cooldown=m.R(3,6);}p.state=p.y<m.Floor(p.x)-20?7:0;m.overlay.PetDeposit(p.x);e.Handled=true;};
    art.LostMouseCapture+=(s,e)=>{if(p.drag){p.drag=false;p.state=7;p.vy=0;}};
   }
  }
  class PetArt:FrameworkElement {
   Creature p;static readonly Color[] coats={Color.FromRgb(248,251,255),Color.FromRgb(213,239,254),Color.FromRgb(255,237,221)},scarves={Color.FromRgb(216,87,112),Color.FromRgb(227,170,66),Color.FromRgb(80,169,146)};
   static readonly Brush ink=new SolidColorBrush(Color.FromRgb(45,60,78)),pink=new SolidColorBrush(Color.FromRgb(255,169,181)),foot=new SolidColorBrush(Color.FromRgb(188,214,231));
   public PetArt(Creature p){this.p=p;Cursor=System.Windows.Input.Cursors.Hand;}
   void Oval(DrawingContext dc,Brush b,double x,double y,double rx,double ry){dc.DrawEllipse(b,null,new Point(x,y),rx,ry);}
   protected override void OnRender(DrawingContext dc){
    dc.DrawRectangle(Brushes.Transparent,null,new Rect(0,0,ActualWidth,ActualHeight));double wiggle=(p.state==2||p.state==3||p.state==4||p.state==5)?Math.Sin(p.t*12)*1.5:0;
    dc.PushTransform(new TranslateTransform(24,50+wiggle));int extra=0;if(p.state==3){dc.PushTransform(new RotateTransform(p.x<80?-14:14));extra++;}if(p.state==8){dc.DrawRoundedRectangle(new SolidColorBrush(Color.FromRgb(173,76,68)),null,new Rect(-21,-5,42,5),2,2);dc.DrawLine(new Pen(foot,1.8),new Point(-20,1),new Point(18,1));dc.PushTransform(new TranslateTransform(0,-5));extra++;}if(p.state==9){dc.PushTransform(new RotateTransform(82+Math.Sin(p.t*9)*7,0,-13));dc.PushTransform(new ScaleTransform(.8,.8,0,-13));extra+=2;}if(p.state==10){dc.PushTransform(new ScaleTransform(1.02,.72+Math.Sin(p.t*4)*.025,0,0));extra++;}var coat=new SolidColorBrush(coats[p.id]);var scarf=new SolidColorBrush(scarves[p.id]);double step=(p.state==2||p.state==4||p.state==5)?Math.Sin(p.t*13)*2:0;
    Oval(dc,new SolidColorBrush(Color.FromArgb(60,40,65,84)),0,1,13,2.5);Oval(dc,foot,-6,-3+step,5.5,3.8);Oval(dc,foot,6,-3-step,5.5,3.8);
    double arm=p.state==9?Math.Sin(p.t*13)*8:p.drag||p.state==3||p.throwPose>0?-6:Math.Sin(p.t*6);Oval(dc,coat,-12,-16+arm,4.6,6.5);Oval(dc,coat,12,-16-arm,4.6,6.5);
    if(p.id==0){Oval(dc,coat,-7,-36,3.8,8);Oval(dc,coat,7,-36,3.8,8);Oval(dc,pink,-7,-36,1.8,5);Oval(dc,pink,7,-36,1.8,5);}else{Oval(dc,coat,-9,-33,5,7);Oval(dc,coat,9,-33,5,7);}
    Oval(dc,new LinearGradientBrush(coats[p.id],Color.FromRgb(180,205,225),90),0,-17,13.7,16);Oval(dc,coat,0,-21,12.4,11.8);
    dc.DrawRoundedRectangle(scarf,null,new Rect(-12,-13,24,4.5),2,2);dc.DrawRoundedRectangle(scarf,null,new Rect(p.dir>0?7:-12,-11,5,9),2,2);
    foreach(double x in new[]{-6.0,6.0}){if(p.happy>0||p.t%4.6<.11||p.state==10)dc.DrawLine(new Pen(ink,1.6),new Point(x-2,-24),new Point(x+2,-24));else{Oval(dc,ink,x,-24,2.5,3.3);Oval(dc,Brushes.White,x-.6,-25,.8,.9);}}
    Oval(dc,pink,-9,-19.5,2.5,1.7);Oval(dc,pink,9,-19.5,2.5,1.7);if(p.drag||p.surprise>0)Oval(dc,ink,0,-18,2,2.8);else{var g=new StreamGeometry();using(var c=g.Open()){c.BeginFigure(new Point(-3,-19),false,false);c.QuadraticBezierTo(new Point(0,-15),new Point(3,-19),true,false);}dc.DrawGeometry(null,new Pen(ink,1.2),g);}
    if(p.state==10){var z=new Pen(new SolidColorBrush(Color.FromRgb(121,160,193)),1.4);dc.DrawLine(z,new Point(8,-38),new Point(13,-38));dc.DrawLine(z,new Point(13,-38),new Point(8,-33));dc.DrawLine(z,new Point(8,-33),new Point(13,-33));dc.DrawLine(z,new Point(14,-45),new Point(20,-45));dc.DrawLine(z,new Point(20,-45),new Point(14,-39));dc.DrawLine(z,new Point(14,-39),new Point(20,-39));}
    if(p.windup>0){Oval(dc,foot,p.dir*12,-20,5,5);Oval(dc,Brushes.White,p.dir*12,-21,4.2,4.2);}
    if(p.carry){Oval(dc,foot,9,-7,7,7);Oval(dc,Brushes.White,8,-8,6,6);}
    if(p.happy>.6){var g=new StreamGeometry();using(var c=g.Open()){c.BeginFigure(new Point(0,-37),true,true);c.BezierTo(new Point(-10,-42),new Point(-5,-49),new Point(0,-43),true,false);c.BezierTo(new Point(5,-49),new Point(10,-42),new Point(0,-37),true,false);}dc.DrawGeometry(new SolidColorBrush(Color.FromRgb(255,121,144)),null,g);}
    for(int i=0;i<extra;i++)dc.Pop();dc.Pop();
   }
  }
 }

 class Program {
  [STAThread] static void Main(){
   bool first;var mutex=new System.Threading.Mutex(true,@"Local\SnowBuddha.Windows.Singleton",out first);if(!first){mutex.Dispose();return;} var app=new Application{ShutdownMode=ShutdownMode.OnExplicitShutdown};
   var view=new Overlay();var win=new Window{WindowStyle=WindowStyle.None,AllowsTransparency=true,Background=Brushes.Transparent,ShowInTaskbar=false,ShowActivated=false,Topmost=true,ResizeMode=ResizeMode.NoResize,Left=SystemParameters.WorkArea.Left,Top=SystemParameters.WorkArea.Top,Width=SystemParameters.WorkArea.Width,Height=SystemParameters.WorkArea.Height,Content=view};
   win.SourceInitialized+=(s,e)=>{var handle=new WindowInteropHelper(win).Handle;Native.SetWindowLong(handle,-20,Native.GetWindowLong(handle,-20)|0x20|0x08000000|0x80);};win.Show();view.Pets=new PetWorld(view,win);
   var tray=new Forms.NotifyIcon{Icon=Drawing.SystemIcons.Information,Text="Снег",Visible=true};
   var menu=new Forms.ContextMenuStrip();
   Action<string,bool,Action<bool>> toggle=(name,on,set)=>{var i=new Forms.ToolStripMenuItem(name){Checked=on,CheckOnClick=true};i.CheckedChanged+=(s,e)=>set(i.Checked);menu.Items.Add(i);};
   toggle("Снег и сугробы",true,v=>view.SnowOn=v);toggle("Снег на значках",true,v=>view.IconSnow=v);toggle("Милые снежные чудики",true,v=>view.Pets.Enabled=v);toggle("Снежки и тающие пятнышки",true,v=>view.Pets.FightOn=v);toggle("Свечение гирлянды",true,v=>view.Brightness=v ? .85 : 0);
   toggle("Показывать гирлянду",true,v=>view.LightsOn=v);toggle("Поверх других приложений",false,v=>view.AllWindows=v);
   var settings=new Forms.ToolStripMenuItem("Яркость гирлянды…");settings.Click+=(s,e)=>{
    var panel=new StackPanel{Margin=new Thickness(22)};panel.Children.Add(new TextBlock{Text="Яркость гирлянды",FontSize=17,Margin=new Thickness(0,0,0,15)});
    var slider=new Slider{Minimum=0,Maximum=100,Value=view.Brightness*100,TickFrequency=1};slider.ValueChanged+=(a,b)=>view.Brightness=slider.Value/100;panel.Children.Add(slider);
    var w=new Window{Title="Снег — настройки",Width=330,Height=145,Content=panel,ResizeMode=ResizeMode.NoResize,WindowStartupLocation=WindowStartupLocation.CenterScreen};w.Show();
   };menu.Items.Add(settings);menu.Items.Add("Выход",null,(s,e)=>{view.Pets.Close();tray.Visible=false;tray.Dispose();app.Shutdown();});tray.ContextMenuStrip=menu;
   var timer=new DispatcherTimer{Interval=TimeSpan.FromMilliseconds(33)};int frame=0;bool reading=false;
   timer.Tick+=(s,e)=>{
    view.desktop=true;var source=PresentationSource.FromVisual(win);
    if(source!=null){
     var matrix=source.CompositionTarget.TransformFromDevice;
     if(frame%3==0){view.Covers=Native.Covers(matrix,win.Left,win.Top);if(view.AllWindows)view.Clip=null;else{Geometry clip=new RectangleGeometry(new Rect(0,0,view.ActualWidth,view.ActualHeight));foreach(var r in view.Covers)clip=new CombinedGeometry(GeometryCombineMode.Exclude,clip,new RectangleGeometry(r));view.Clip=clip;}}
     if(frame%30==0&&!reading&&(view.IconSnow||view.Pets.Enabled)){reading=true;double left=win.Left,top=win.Top;System.Threading.ThreadPool.QueueUserWorkItem(delegate{List<Rect> icons=null;try{icons=Native.Icons(matrix,left,top);}catch{}win.Dispatcher.BeginInvoke(new Action(delegate{if(icons!=null)view.Icons=icons;reading=false;}));});}
    }
    frame++;view.Tick();view.Pets.Tick();
   };timer.Start();app.Run();GC.KeepAlive(mutex);
  }
 }
}