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
  public bool desktop=true;public List<Rect> Icons=new List<Rect>(); Random rng=new Random();List<Flake> flakes=new List<Flake>();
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
    if(IconSnow&&desktop)foreach(var r in Icons)if(r.Right>0&&r.Left<w&&r.Top>0&&r.Top<h)Cap(dc,r.X+r.Width*.11,r.Y+1,r.Width*.78,Math.Min(7,r.Width*.15)*age);
   }
   if(LightsOn){var wire=new StreamGeometry();using(var p=wire.Open()){p.BeginFigure(new Point(0,10),false,false);for(int i=1;i<=Math.Ceiling(w/130);i++)p.QuadraticBezierTo(new Point(i*130-65,34),new Point(i*130,10),true,false);}dc.DrawGeometry(null,new Pen(Brush(Color.FromArgb(150,45,75,60)),1),wire);
    for(int i=0;i<w/30;i++){double x=i*30+12,u=(x%130)/130;double y=10+48*u*(1-u);Color c=Colorset[i%4];double b=Brightness;
     if(b>.01){var glow=new RadialGradientBrush(Color.FromArgb((byte)(150*b),c.R,c.G,c.B),Color.FromArgb(0,c.R,c.G,c.B));dc.DrawEllipse(glow,null,new Point(x,y+4),6+12*b,6+12*b);}
     dc.DrawRoundedRectangle(Brush(Color.FromArgb(160,45,64,59)),null,new Rect(x-2,y-2,4,4),1,1);
     dc.DrawEllipse(Brush(Color.FromRgb((byte)(c.R*(.27+.73*b)),(byte)(c.G*(.27+.73*b)),(byte)(c.B*(.27+.73*b)))),null,new Point(x,y+4),3.1,4.8);
    }
   }
  }
 }
 class Program {
  [STAThread] static void Main(){
   var app=new Application{ShutdownMode=ShutdownMode.OnExplicitShutdown};
   var view=new Overlay();var win=new Window{WindowStyle=WindowStyle.None,AllowsTransparency=true,Background=Brushes.Transparent,ShowInTaskbar=false,ShowActivated=false,Topmost=true,ResizeMode=ResizeMode.NoResize,Left=SystemParameters.VirtualScreenLeft,Top=SystemParameters.VirtualScreenTop,Width=SystemParameters.VirtualScreenWidth,Height=SystemParameters.VirtualScreenHeight,Content=view};
   win.SourceInitialized+=(s,e)=>{var handle=new WindowInteropHelper(win).Handle;Native.SetWindowLong(handle,-20,Native.GetWindowLong(handle,-20)|0x20|0x08000000|0x80);};win.Show();
   var tray=new Forms.NotifyIcon{Icon=Drawing.SystemIcons.Information,Text="Снег",Visible=true};
   var menu=new Forms.ContextMenuStrip();
   Action<string,bool,Action<bool>> toggle=(name,on,set)=>{var i=new Forms.ToolStripMenuItem(name){Checked=on,CheckOnClick=true};i.CheckedChanged+=(s,e)=>set(i.Checked);menu.Items.Add(i);};
   toggle("Снег и сугробы",true,v=>view.SnowOn=v);toggle("Снег на значках",true,v=>view.IconSnow=v);toggle("Свечение гирлянды",true,v=>view.Brightness=v ? .85 : 0);
   toggle("Показывать гирлянду",true,v=>view.LightsOn=v);toggle("Поверх других приложений",false,v=>view.AllWindows=v);
   var settings=new Forms.ToolStripMenuItem("Яркость гирлянды…");settings.Click+=(s,e)=>{
    var panel=new StackPanel{Margin=new Thickness(22)};panel.Children.Add(new TextBlock{Text="Яркость гирлянды",FontSize=17,Margin=new Thickness(0,0,0,15)});
    var slider=new Slider{Minimum=0,Maximum=100,Value=view.Brightness*100,TickFrequency=1};slider.ValueChanged+=(a,b)=>view.Brightness=slider.Value/100;panel.Children.Add(slider);
    var w=new Window{Title="Снег — настройки",Width=330,Height=145,Content=panel,ResizeMode=ResizeMode.NoResize,WindowStartupLocation=WindowStartupLocation.CenterScreen};w.Show();
   };menu.Items.Add(settings);menu.Items.Add("Выход",null,(s,e)=>{tray.Visible=false;tray.Dispose();app.Shutdown();});tray.ContextMenuStrip=menu;
   var timer=new DispatcherTimer{Interval=TimeSpan.FromMilliseconds(33)};int frame=0;timer.Tick+=(s,e)=>{view.desktop=Native.DesktopActive();if(frame++%90==0&&view.desktop&&view.IconSnow){var source=PresentationSource.FromVisual(win);if(source!=null)view.Icons=Native.Icons(source.CompositionTarget.TransformFromDevice,win.Left,win.Top);}view.Tick();};timer.Start();app.Run();
  }
 }
}