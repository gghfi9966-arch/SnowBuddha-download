import AppKit
import CoreGraphics

struct Flake { var x: CGFloat; var y: CGFloat; var r: CGFloat; var v: CGFloat; var phase: CGFloat }
final class Preferences { var snow = true; var lights = true; var iconSnow = true; var all = false; var brightness: CGFloat = 0.85; var glow = true; var pets = true; var fight = true }
final class SnowView: NSView {
    let prefs: Preferences
    var petWorld:MacPets?
    var flakes: [Flake] = []
    var icons: [CGPoint] = []
    var bank = Array(repeating: CGFloat(0), count: 160)
    var age: CGFloat = 0
    var time: CGFloat = 0
    override var isFlipped: Bool { true }
    init(frame: NSRect, prefs: Preferences) { self.prefs = prefs; super.init(frame: frame) }
    required init?(coder: NSCoder) { fatalError() }
    func reset(_ anywhere: Bool = false) -> Flake {
        Flake(x: .random(in: 0...max(1,bounds.width)), y: anywhere ? .random(in: 0...max(1,bounds.height)) : -10, r: .random(in: 0.8...3.0), v: .random(in: 25...82), phase: .random(in: 0...6.28))
    }
    func heightAt(_ i: Int) -> CGFloat {
        let x = CGFloat(i)/159
        let a = sin(x*12.7+1), b = sin(x*24+0.8)
        return age*(7+8*a*a+9*b*b)+bank[i]
    }
    func tick() {
        guard bounds.width > 5, bounds.height > 5 else { return }
        if flakes.isEmpty { flakes = (0..<105).map { _ in reset(true) } }
        if prefs.snow {
            age = min(1, age+1/1350); time += 1/30
            for i in flakes.indices {
                var f = flakes[i]
                f.y += f.v/30; f.x += sin(time*0.9+f.phase)*0.7
                if f.x < 0 { f.x += bounds.width }; if f.x > bounds.width { f.x -= bounds.width }
                let k = min(159,max(0,Int(f.x/bounds.width*159)))
                if f.y >= bounds.height-heightAt(k) {
                    for j in -3...3 where k+j >= 0 && k+j < 160 { bank[k+j] = min(12,bank[k+j]+0.55*(1-CGFloat(abs(j))/4)) }
                    f = reset()
                }
                flakes[i] = f
            }
        }
        petWorld?.tick()
        needsDisplay = true
    }
    func cap(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat) {
        guard h > 0.4 else { return }
        let p = NSBezierPath(); p.move(to: NSPoint(x:x,y:y+1))
        p.curve(to: NSPoint(x:x+w*0.45,y:y-h*0.78),controlPoint1:NSPoint(x:x+w*0.05,y:y-h*0.8),controlPoint2:NSPoint(x:x+w*0.25,y:y-h*1.1))
        p.curve(to: NSPoint(x:x+w,y:y+1),controlPoint1:NSPoint(x:x+w*0.65,y:y-h*1.3),controlPoint2:NSPoint(x:x+w*0.87,y:y-h*0.68)); p.close()
        NSGradient(starting: NSColor(white: 1,alpha: 0.96),ending: NSColor(red:0.72,green:0.84,blue:0.94,alpha:0.85))?.draw(in:p,angle:90)
    }
    override func draw(_ dirtyRect: NSRect) {
        NSGraphicsContext.current?.cgContext.clear(dirtyRect)
        let w = bounds.width, h = bounds.height
        if prefs.snow {
            for f in flakes {
                NSColor(white:1,alpha:0.45+f.r*0.12).setFill()
                NSBezierPath(ovalIn:NSRect(x:f.x-f.r,y:f.y-f.r,width:f.r*2,height:f.r*2)).fill()
            }
            let p = NSBezierPath();p.move(to:NSPoint(x:0,y:h))
            for i in 0..<160 { p.line(to:NSPoint(x:CGFloat(i)*w/159,y:h-heightAt(i))) }
            p.line(to:NSPoint(x:w,y:h));p.close()
            NSGradient(starting:NSColor(red:0.96,green:0.99,blue:1,alpha:0.93),ending:NSColor(red:0.68,green:0.82,blue:0.92,alpha:0.8))?.draw(in:p,angle:90)
            if prefs.iconSnow && !prefs.all {
                for pt in icons where bounds.contains(pt) { cap(pt.x-19,pt.y-20,38,7*age) }
            }
        }
        petWorld?.drawHouses()
        if prefs.lights {
            let path=NSBezierPath();path.move(to:NSPoint(x:0,y:10))
            for i in 1...max(1,Int(ceil(w/130))) {
                let x=CGFloat(i)*130
                path.curve(to:NSPoint(x:x,y:10),controlPoint1:NSPoint(x:x-89,y:26),controlPoint2:NSPoint(x:x-41,y:26))
            }
            NSColor(red:0.18,green:0.3,blue:0.22,alpha:0.7).setStroke();path.lineWidth=1;path.stroke()
            let palette=[NSColor.systemRed,NSColor.systemYellow,NSColor.systemGreen,NSColor.systemTeal,NSColor.systemBlue]
            let b=prefs.glow ? prefs.brightness : 0
            for i in 0..<max(0,Int(w/30)) {
                let x=CGFloat(i)*30+12,u=x.truncatingRemainder(dividingBy:130)/130,y=10+48*u*(1-u)
                let c=palette[i%palette.count].usingColorSpace(.deviceRGB) ?? NSColor.white
                if b>0.01 { for j in (1...7).reversed() { let r=CGFloat(j)*(1.2+1.5*b); c.withAlphaComponent(0.045*b).setFill(); NSBezierPath(ovalIn:NSRect(x:x-r,y:y+4-r,width:r*2,height:r*2)).fill() } }
                NSColor.darkGray.setFill(); NSBezierPath(roundedRect:NSRect(x:x-2,y:y-2,width:4,height:4),xRadius:1,yRadius:1).fill()
                NSColor(red:c.redComponent*(0.27+0.73*b),green:c.greenComponent*(0.27+0.73*b),blue:c.blueComponent*(0.27+0.73*b),alpha:1).setFill()
                NSBezierPath(ovalIn:NSRect(x:x-3,y:y-1,width:6,height:9)).fill()
            }
        }
    }
}

final class MacPets {
    final class Pet {
        var i:Int; var x:CGFloat; var y:CGFloat; var tx:CGFloat=0; var ty:CGFloat=0
        var fx:CGFloat=0; var fy:CGFloat=0; var progress:CGFloat=0; var duration:CGFloat=1
        var state=0; var dir:CGFloat=1; var time:CGFloat=0; var wait:CGFloat=0.7; var happy:CGFloat=0; var vy:CGFloat=0
        var cooldown:CGFloat=1.5; var windup:CGFloat=0; var throwPose:CGFloat=0;var surprise:CGFloat=0;var drag=false; var carry=false; var house:House?; var panel:NSPanel?; var art:PetArt?
        init(_ i:Int,_ x:CGFloat,_ y:CGFloat){self.i=i;self.x=x;self.y=y}
    }
    final class House {var x:CGFloat;var blocks=0;init(_ x:CGFloat){self.x=x}}
    final class Angel {var x:CGFloat;var life:CGFloat=8;init(_ x:CGFloat){self.x=x}}
    final class Ball{var x:CGFloat=0,y:CGFloat=0,sx:CGFloat=0,sy:CGFloat=0,tx:CGFloat=0,ty:CGFloat=0,t:CGFloat=0,d:CGFloat=1;weak var target:Pet?}
    final class Splat{var x:CGFloat=0,y:CGFloat=0,r:CGFloat=0,life:CGFloat=0,maxLife:CGFloat=0;var dots:[(CGFloat,CGFloat,CGFloat)]=[]}
    weak var view:SnowView?
    let screenFrame:NSRect
    var pets:[Pet]=[];var houses:[House]=[];var balls:[Ball]=[];var splats:[Splat]=[];var angels:[Angel]=[]
    init(view:SnowView,frame:NSRect){self.view=view;self.screenFrame=frame}
    func clamp(_ x:CGFloat,_ a:CGFloat,_ b:CGFloat)->CGFloat{max(a,min(b,x))}
    func floor(_ x:CGFloat)->CGFloat{
        guard let v=view else{return 100}
        let k=Int(clamp(x/max(1,v.bounds.width)*159,0,159))
        return v.bounds.height-(v.prefs.snow ? v.heightAt(k):0)-2
    }
    // The small interactive panels follow the snow overlay instead of staying behind apps.
    var petLevel:NSWindow.Level {
        if let window=view?.window {return NSWindow.Level(rawValue:window.level.rawValue+1)}
        return NSWindow.Level(rawValue:Int(CGWindowLevelForKey(.desktopIconWindow))+2)
    }
    func syncLevels(){
        guard let v=view,v.prefs.pets else{return}
        let level=petLevel
        for p in pets{if let panel=p.panel{panel.level=level;panel.orderFrontRegardless()}}
    }
    func close(){for p in pets {p.panel?.orderOut(nil);p.panel?.close();p.panel=nil;p.art=nil};pets=[]}
    func tick(){
        guard let v=view else{return}
        let w=v.bounds.width,h=v.bounds.height
        guard v.prefs.pets,w>100,h>100 else{for p in pets{p.panel?.orderOut(nil)};balls=[];splats=[];return}
        if houses.isEmpty {houses=[House(w*0.15),House(w*0.84)]}
        while pets.count<3{
            let i=pets.count,x=w*(0.16+CGFloat(i)*0.23)
            let p=Pet(i,x,floor(x));p.wait=0.8+CGFloat(i)*0.8;p.cooldown=CGFloat.random(in:1.2...3.8)
            let panel=NSPanel(contentRect:NSRect(x:screenFrame.minX+x-24,y:screenFrame.maxY-p.y-4,width:48,height:54),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
            panel.isOpaque=false;panel.backgroundColor = .clear;panel.hasShadow=false;panel.isReleasedWhenClosed=false
            panel.hidesOnDeactivate=false;panel.becomesKeyOnlyIfNeeded=true;panel.ignoresMouseEvents=false
            panel.level=petLevel
            panel.collectionBehavior=[.canJoinAllSpaces,.stationary,.ignoresCycle,.fullScreenAuxiliary]
            let art=PetArt(frame:NSRect(x:0,y:0,width:48,height:54),pet:p,world:self)
            panel.contentView=art;p.panel=panel;p.art=art;pets.append(p);panel.orderFrontRegardless()
        }
        for p in pets{
            if let panel=p.panel{if panel.level.rawValue != petLevel.rawValue{panel.level=petLevel;panel.orderFrontRegardless()}else if !panel.isVisible{panel.orderFrontRegardless()}}
            p.x=clamp(p.x,24,w-24);p.y=clamp(p.y,49,floor(p.x));p.time+=1/30;p.happy=max(0,p.happy-1/30)
            if !p.drag {move(p,w)};fight(p)
            position(p);p.art?.needsDisplay=true
        }
        if v.prefs.fight && v.prefs.snow{advanceBalls()}else{balls=[];splats=[]};for a in angels{a.life-=1/30};angels.removeAll{$0.life<=0 || !v.prefs.snow}
    }
    func fight(_ p:Pet){
        guard let v=view else{return};let dt:CGFloat=1/30
        p.throwPose=max(0,p.throwPose-dt);p.surprise=max(0,p.surprise-dt)
        if !v.prefs.fight || !v.prefs.snow || p.drag || p.state>=8 {p.windup=0;return}
        if p.windup>0{p.windup-=dt;if p.windup<=0{throwBall(p)};return}
        p.cooldown-=dt
        if p.cooldown<=0 && !p.carry && ![3,6,7].contains(p.state){p.windup=0.42;p.cooldown=CGFloat.random(in:3.2...6.6);p.happy=0.55}
    }
    func throwBall(_ p:Pet){
        guard let v=view,balls.count<8 else{return}
        let b=Ball();let target=Int.random(in:0..<5)==0 ? nil:pets.filter{$0 !== p && !$0.drag}.min(by:{hypot($0.x-p.x,$0.y-p.y)<hypot($1.x-p.x,$1.y-p.y)})
        b.target=target;b.tx=clamp(target?.x ?? CGFloat.random(in:20...max(20,v.bounds.width-20)),9,v.bounds.width-9)
        b.ty=clamp(target.map{$0.y-20} ?? CGFloat.random(in:45...max(46,v.bounds.height-65)),10,v.bounds.height-10)
        p.dir=b.tx>=p.x ? 1:-1;b.x=p.x+p.dir*12;b.y=p.y-18;b.sx=b.x;b.sy=b.y;b.d=clamp(hypot(b.tx-b.x,b.ty-b.y)/340,0.32,1.15);p.throwPose=0.24;balls.append(b)
    }
    func advanceBalls(){
        let dt:CGFloat=1/30
        for b in balls{b.t+=dt;let u=min(1,b.t/b.d);b.x=b.sx+(b.tx-b.sx)*u;b.y=b.sy+(b.ty-b.sy)*u-sin(u*CGFloat.pi)*min(60,abs(b.tx-b.sx)*0.2+13)
            if u>=1{let a=Splat();a.x=b.tx;a.y=b.ty;a.r=CGFloat.random(in:8...13);a.life=CGFloat.random(in:1.9...2.8);a.maxLife=a.life
                for _ in 0..<8{a.dots.append((CGFloat.random(in:-1.25...1.25),CGFloat.random(in:-0.8...0.8),CGFloat.random(in:0.16...0.42)))}
                splats.append(a);if splats.count>9{splats.removeFirst()}
                if let p=b.target,abs(p.x-b.tx)<32,abs(p.y-20-b.ty)<32{p.surprise=0.8;p.cooldown=min(p.cooldown,0.55)}
            }}
        balls.removeAll{$0.t >= $0.d}
        for a in splats{a.life-=dt};splats.removeAll{$0.life<=0}
    }
    func drawFight(){
        func oval(_ x:CGFloat,_ y:CGFloat,_ rx:CGFloat,_ ry:CGFloat,_ color:NSColor){color.setFill();NSBezierPath(ovalIn:NSRect(x:x-rx,y:y-ry,width:rx*2,height:ry*2)).fill()}
        for b in balls{oval(b.x,b.y+1,5.6,5.6,NSColor(red:0.69,green:0.82,blue:0.9,alpha:1));oval(b.x,b.y,4.8,4.8,.white)}
        for a in splats{let alpha=clamp(a.life/0.85,0,1)*0.84,y=a.y+(a.maxLife-a.life)*1.5
            let snow=NSColor(white:0.99,alpha:alpha);oval(a.x,y,a.r,a.r*0.65,NSColor(red:0.7,green:0.82,blue:0.9,alpha:alpha*0.65));oval(a.x,y,a.r*0.86,a.r*0.52,snow)
            for (dx,dy,r) in a.dots{oval(a.x+dx*a.r,y+dy*a.r,r*a.r,r*a.r,snow)}
        }
    }
    func position(_ p:Pet){p.panel?.setFrameOrigin(NSPoint(x:screenFrame.minX+p.x-24,y:screenFrame.maxY-p.y-4))}
    func supported(_ p:Pet)->Bool{if p.y>=floor(p.x)-5 || p.y<=50{return true};guard let v=view else{return false};return v.icons.contains{abs($0.x-p.x)<23 && abs($0.y-23-p.y)<6}}
    func choose(_ p:Pet,_ w:CGFloat){
        guard let v=view else{return};let ground=p.y>=floor(p.x)-18,q=Int.random(in:0..<10)
        if ground && v.prefs.snow && q>=7{p.carry=false;p.windup=0;p.y=floor(p.x);if q==7{p.state=8;p.tx=clamp(p.x+(p.x<w/2 ? 1:-1)*CGFloat.random(in:85...145),26,w-26);p.wait=1.5}else if q==8{p.state=9;p.wait=1.5;angels.append(Angel(p.x));if angels.count>4{angels.removeFirst()}}else{p.state=10;p.wait=CGFloat.random(in:2...3.8)};return}
        if ground && v.prefs.snow && q<=2{
            if let a=houses.min(by:{abs($0.x-p.x)<abs($1.x-p.x)}){p.house=a;p.tx=clamp(a.x+(p.i%2==0 ? 25:-25),25,w-25);p.carry=true;p.state=4;return}
        }
        if ground && q==3 {p.tx=p.x<w/2 ? 25:w-25;p.state=2;return}
        if p.y<70 {p.tx=p.x<w/2 ? w-25:25;p.state=5;return}
        if !ground && q==0{p.state=7;p.vy=0;return}
        p.fx=p.x;p.fy=p.y
        let icons=v.icons.filter{$0.x>25 && $0.x<w-25 && $0.y>70 && $0.y<v.bounds.height-35 && abs($0.x-p.x)+abs($0.y-23-p.y)>20}
        if let icon=icons.randomElement(){p.tx=clamp(icon.x,24,w-24);p.ty=clamp(icon.y-23,49,floor(p.tx))}
        else{if !ground{p.state=7;p.vy=0;return};p.tx=CGFloat.random(in:25...max(25,w-25));p.ty=floor(p.tx)}
        p.progress=0;p.duration=clamp(hypot(p.tx-p.x,p.ty-p.y)/180,0.6,3);p.state=6
    }
    func move(_ p:Pet,_ w:CGFloat){
        let dt:CGFloat=1/30
        if p.state>=8{if view?.prefs.snow != true {p.state=0;p.wait=0.4;return};p.wait-=dt;p.y=floor(p.x);if p.state==8{let dx=p.tx-p.x;p.dir=dx>=0 ? 1:-1;p.x+=p.dir*min(abs(dx),140*dt);if abs(dx)<1{p.wait=0}};if p.wait<=0{p.state=0;p.wait=CGFloat.random(in:0.3...0.8);p.happy=0.8};return}
        if p.state==0{if !supported(p){p.state=7;p.vy=0;return};p.wait-=dt;if p.wait<=0{choose(p,w)};return}
        if p.state==3{p.y=max(49,p.y-55*dt);if p.y<=49{p.state=5;p.tx=p.x<w/2 ? w-25:25;p.happy=1.5};return}
        if p.state==6{p.progress=min(1,p.progress+dt/p.duration);let u=p.progress,v=u*u*(3-2*u);p.x=p.fx+(p.tx-p.fx)*v;p.y=clamp(p.fy+(p.ty-p.fy)*v-sin(u*CGFloat.pi)*18,49,floor(p.x));p.dir=p.tx>=p.fx ? 1:-1;if u>=1{p.state=supported(p) ? 0:7;p.vy=0;p.wait=CGFloat.random(in:0.5...1.3)};return}
        if p.state==7{let prev=p.y;p.vy+=280*dt;p.y+=p.vy*dt;if let v=view{for icon in v.icons{let y=icon.y-23;if y>=49 && abs(icon.x-p.x)<23 && prev<y && p.y>=y{p.y=y;p.vy=0;p.state=0;p.wait=0.9;p.happy=0.8;return}}};if p.y>=floor(p.x){p.y=floor(p.x);p.state=0;p.wait=0.8;p.happy=1.5};return}
        let dx=p.tx-p.x;p.dir=dx>=0 ? 1:-1;p.x+=p.dir*min(abs(dx),48*dt);p.y=p.state==5 ? 49:floor(p.x)
        if abs(p.tx-p.x)<1{
            if p.state==2{p.state=3;return}
            if p.state==4,let house=p.house{if house.blocks<8{house.blocks+=1;deposit(p.x)};p.carry=false;p.happy=1.7}
            p.state=0;p.wait=CGFloat.random(in:0.5...1.3)
        }
    }
    func deposit(_ x:CGFloat){if let v=view {let k=Int(clamp(x/max(1,v.bounds.width)*159,0,159));v.bank[k]=min(12,v.bank[k]+3)}}
    func drawHouses(){
        guard let v=view,v.prefs.pets,v.prefs.snow else{return}
        for a in houses where a.blocks>0{
            let r:CGFloat=15+CGFloat(a.blocks)*3.5,ht:CGFloat=r*(0.66+CGFloat(a.blocks)*0.035),x=a.x,y=floor(x)+3
            let path=NSBezierPath();path.move(to:NSPoint(x:x-r,y:y));path.curve(to:NSPoint(x:x,y:y-ht),controlPoint1:NSPoint(x:x-r,y:y-ht*0.65),controlPoint2:NSPoint(x:x-r*0.55,y:y-ht));path.curve(to:NSPoint(x:x+r,y:y),controlPoint1:NSPoint(x:x+r*0.62,y:y-ht),controlPoint2:NSPoint(x:x+r,y:y-ht*0.53));path.close()
            NSGradient(starting:NSColor(white:0.99,alpha:1),ending:NSColor(red:0.6,green:0.73,blue:0.84,alpha:1))?.draw(in:path,angle:90);NSColor(red:0.26,green:0.4,blue:0.5,alpha:1).setStroke();path.lineWidth=1.6;path.stroke()
            NSGraphicsContext.saveGraphicsState();path.addClip();let lines=NSBezierPath(),n=a.blocks/2+1
            if n>1 {for i in 1..<n{let yy=y-ht*CGFloat(i)/CGFloat(n);lines.move(to:NSPoint(x:x-r,y:yy));lines.line(to:NSPoint(x:x+r,y:yy));for j in -3...3{let xx=x+(CGFloat(j)+CGFloat(i%2)*0.5)*r*0.37;lines.move(to:NSPoint(x:xx,y:yy));lines.line(to:NSPoint(x:xx,y:yy+ht/CGFloat(n)))}}}
            NSColor(red:0.43,green:0.57,blue:0.68,alpha:1).setStroke();lines.lineWidth=1.25;lines.stroke();NSGraphicsContext.restoreGraphicsState()
            if a.blocks>=3 {NSColor(red:0.27,green:0.4,blue:0.52,alpha:1).setFill();NSBezierPath(roundedRect:NSRect(x:x-r*0.31,y:y-ht*0.67,width:r*0.62,height:ht*0.67),xRadius:r*0.3,yRadius:r*0.3).fill()}
            if a.blocks>=8{NSColor(red:1,green:0.82,blue:0.51,alpha:1).setFill();NSBezierPath(ovalIn:NSRect(x:x+r*0.52-2.5,y:y-ht*0.45-2.5,width:5,height:5)).fill()}
        };for a in angels{let alpha=clamp(a.life/2,0,1)*0.55,y=floor(a.x)-6;NSColor(red:0.61,green:0.73,blue:0.83,alpha:alpha).setFill();NSBezierPath(ovalIn:NSRect(x:a.x-20,y:y-14,width:20,height:20)).fill();NSBezierPath(ovalIn:NSRect(x:a.x,y:y-14,width:20,height:20)).fill();NSColor(red:0.84,green:0.92,blue:0.97,alpha:alpha).setFill();NSBezierPath(ovalIn:NSRect(x:a.x-7,y:y-13,width:14,height:26)).fill();NSBezierPath(ovalIn:NSRect(x:a.x-5,y:y-20,width:10,height:10)).fill()};drawFight()
    }
    final class PetArt:NSView {
        weak var pet:Pet?;weak var world:MacPets?;var start=NSPoint.zero,origin=NSPoint.zero
        override var isFlipped:Bool{true}
        init(frame:NSRect,pet:Pet,world:MacPets){self.pet=pet;self.world=world;super.init(frame:frame)}
        required init?(coder:NSCoder){fatalError()}
        override func acceptsFirstMouse(for event:NSEvent?)->Bool{true}
        override func mouseDown(with event:NSEvent){guard let p=pet else{return};p.drag=true;p.carry=false;p.windup=0;start=NSEvent.mouseLocation;origin=NSPoint(x:p.x,y:p.y)}
        override func mouseDragged(with event:NSEvent){guard let p=pet,let m=world,let v=m.view else{return};let now=NSEvent.mouseLocation;p.x=m.clamp(origin.x+now.x-start.x,24,v.bounds.width-24);p.y=m.clamp(origin.y-now.y+start.y,49,m.floor(p.x));m.position(p);needsDisplay=true}
        override func mouseUp(with event:NSEvent){guard let p=pet,let m=world else{return};p.drag=false;p.happy=1.8;if hypot(p.x-origin.x,p.y-origin.y)<5,m.view?.prefs.fight==true,m.view?.prefs.snow==true{p.windup=0.15;p.cooldown=CGFloat.random(in:3...6)};p.vy=0;p.wait=0.7;p.state=p.y<m.floor(p.x)-20 ? 7:0;m.deposit(p.x)}
        func oval(_ x:CGFloat,_ y:CGFloat,_ rx:CGFloat,_ ry:CGFloat,_ color:NSColor){color.setFill();NSBezierPath(ovalIn:NSRect(x:x-rx,y:y-ry,width:rx*2,height:ry*2)).fill()}
        func rgb(_ r:CGFloat,_ g:CGFloat,_ b:CGFloat)->NSColor{NSColor(red:r/255,green:g/255,blue:b/255,alpha:1)}
        override func draw(_ dirtyRect:NSRect){
            NSGraphicsContext.current?.cgContext.clear(dirtyRect)
            guard let p=pet,let context=NSGraphicsContext.current?.cgContext else{return}
            context.saveGState();let moving=[2,3,4,5].contains(p.state)
            context.translateBy(x:24,y:50+(moving ? sin(p.time*12)*1.5:0))
            if p.state==3{context.rotate(by:p.x<80 ? -0.23:0.23)}
            if p.state==8{rgb(173,76,68).setFill();NSBezierPath(roundedRect:NSRect(x:-21,y:-5,width:42,height:5),xRadius:2,yRadius:2).fill();let rail=NSBezierPath();rail.move(to:NSPoint(x:-20,y:1));rail.line(to:NSPoint(x:18,y:1));rgb(117,149,172).setStroke();rail.lineWidth=1.8;rail.stroke();context.translateBy(x:0,y:-5)}
            if p.state==9{context.translateBy(x:0,y:-13);context.rotate(by:1.43+sin(p.time*9)*0.12);context.scaleBy(x:0.8,y:0.8);context.translateBy(x:0,y:13)}
            if p.state==10{context.scaleBy(x:1.02,y:0.72+sin(p.time*4)*0.025)}
            let coat=[rgb(248,251,255),rgb(213,239,254),rgb(255,237,221)][p.i],scarf=[rgb(216,87,112),rgb(227,170,66),rgb(80,169,146)][p.i],foot=rgb(188,214,231),ink=rgb(45,60,78),pink=rgb(255,169,181)
            oval(0,1,13,2.5,NSColor.black.withAlphaComponent(0.2));let step:CGFloat=moving ? sin(p.time*13)*2:0
            oval(-6,-3+step,5.5,3.8,foot);oval(6,-3-step,5.5,3.8,foot)
            let arm:CGFloat=p.state==9 ? sin(p.time*13)*8:((p.drag || p.state==3 || p.throwPose>0) ? -6:sin(p.time*6));oval(-12,-16+arm,4.6,6.5,coat);oval(12,-16-arm,4.6,6.5,coat)
            if p.i==0{oval(-7,-36,3.8,8,coat);oval(7,-36,3.8,8,coat);oval(-7,-36,1.8,5,pink);oval(7,-36,1.8,5,pink)}else{oval(-9,-33,5,7,coat);oval(9,-33,5,7,coat)}
            let body=NSBezierPath(ovalIn:NSRect(x:-13.7,y:-33,width:27.4,height:32));NSGradient(starting:coat,ending:rgb(180,205,225))?.draw(in:body,angle:90);oval(0,-21,12.4,11.8,coat)
            scarf.setFill();NSBezierPath(roundedRect:NSRect(x:-12,y:-13,width:24,height:4.5),xRadius:2,yRadius:2).fill();NSBezierPath(roundedRect:NSRect(x:p.dir>0 ? 7:-12,y:-11,width:5,height:9),xRadius:2,yRadius:2).fill()
            for x in [CGFloat(-6),CGFloat(6)]{if p.happy>0 || p.time.truncatingRemainder(dividingBy:4.6)<0.11 || p.state==10{let l=NSBezierPath();l.move(to:NSPoint(x:x-2,y:-24));l.line(to:NSPoint(x:x+2,y:-24));ink.setStroke();l.lineWidth=1.6;l.stroke()}else{oval(x,-24,2.5,3.3,ink);oval(x-0.6,-25,0.8,0.9,.white)}}
            oval(-9,-19.5,2.5,1.7,pink);oval(9,-19.5,2.5,1.7,pink)
            if p.drag || p.surprise>0{oval(0,-18,2,2.8,ink)}else{let path=NSBezierPath();path.move(to:NSPoint(x:-3,y:-19));path.curve(to:NSPoint(x:3,y:-19),controlPoint1:NSPoint(x:-2,y:-15),controlPoint2:NSPoint(x:2,y:-15));ink.setStroke();path.lineWidth=1.2;path.stroke()}
            if p.state==10{let z=NSBezierPath();z.move(to:NSPoint(x:8,y:-39));z.line(to:NSPoint(x:13,y:-39));z.line(to:NSPoint(x:8,y:-34));z.line(to:NSPoint(x:13,y:-34));z.move(to:NSPoint(x:14,y:-45));z.line(to:NSPoint(x:20,y:-45));z.line(to:NSPoint(x:14,y:-39));z.line(to:NSPoint(x:20,y:-39));rgb(121,160,193).setStroke();z.lineWidth=1.4;z.stroke()}
            if p.windup>0{oval(p.dir*12,-20,5,5,foot);oval(p.dir*12,-21,4.2,4.2,.white)}
            if p.carry{oval(9,-7,7,7,foot);oval(8,-8,6,6,.white)}
            if p.happy>0.6{let path=NSBezierPath();path.move(to:NSPoint(x:0,y:-37));path.curve(to:NSPoint(x:0,y:-43),controlPoint1:NSPoint(x:-10,y:-42),controlPoint2:NSPoint(x:-5,y:-49));path.curve(to:NSPoint(x:0,y:-37),controlPoint1:NSPoint(x:5,y:-49),controlPoint2:NSPoint(x:10,y:-42));path.close();rgb(255,121,144).setFill();path.fill()}
            context.restoreGState()
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    let prefs = Preferences()
    var windows: [NSWindow] = []; var views: [SnowView] = []
    var status: NSStatusItem!; var timer: Timer?; var iconTimer: Timer?; var busy=false
    var positions: [CGPoint] = []
    var settingsWindow: NSWindow?
    func applicationDidFinishLaunching(_ notification: Notification) {
        status=NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
        status.button?.title="❄"
        let menu=NSMenu()
        func add(_ name:String,_ action:Selector,_ checked:Bool) { let item=NSMenuItem(title:name,action:action,keyEquivalent:"");item.target=self;item.state=checked ? .on : .off;menu.addItem(item) }
        add("Снег и сугробы",#selector(toggleSnow(_:)),true)
        add("Снег на значках (Finder)",#selector(toggleIcons(_:)),true)
        add("Милые снежные чудики",#selector(togglePets(_:)),true)
        add("Снежки и тающие пятнышки",#selector(toggleFight(_:)),true)
        add("Свечение гирлянды",#selector(toggleGlow(_:)),true)
        add("Показывать гирлянду",#selector(toggleLights(_:)),true)
        add("Поверх других приложений",#selector(toggleAll(_:)),false)
        let bright=NSMenuItem(title:"Яркость гирлянды…",action:#selector(showSettings),keyEquivalent:""); bright.target=self;menu.addItem(bright)
        menu.addItem(.separator());let quit=NSMenuItem(title:"Выход",action:#selector(quitApp),keyEquivalent:"q");quit.target=self;menu.addItem(quit);status.menu=menu
        rebuild()
        NotificationCenter.default.addObserver(self,selector:#selector(screenChanged),name:NSApplication.didChangeScreenParametersNotification,object:nil)
        timer=Timer.scheduledTimer(withTimeInterval:1.0/30,repeats:true){[weak self] _ in self?.views.forEach{$0.tick()}}
        iconTimer=Timer.scheduledTimer(withTimeInterval:1.5,repeats:true){[weak self] _ in self?.refreshIcons()}
        refreshIcons()
    }
    @objc func screenChanged(){ rebuild() }
    func setLevels(){ for w in windows { w.level = prefs.all ? .floating : NSWindow.Level(rawValue:Int(CGWindowLevelForKey(.desktopIconWindow))+1); w.orderFrontRegardless() };views.forEach{$0.petWorld?.syncLevels()} }
    func rebuild(){
        views.forEach{$0.petWorld?.close()};windows.forEach{$0.orderOut(nil)};windows=[];views=[]
        for screen in NSScreen.screens {
            let frame=screen.frame
            let window=NSWindow(contentRect:frame,styleMask:.borderless,backing:.buffered,defer:false,screen:screen)
            window.isOpaque=false;window.backgroundColor = .clear;window.hasShadow=false;window.ignoresMouseEvents=true;window.isReleasedWhenClosed=false
            window.collectionBehavior=[.canJoinAllSpaces,.stationary,.ignoresCycle,.fullScreenAuxiliary]
            let view=SnowView(frame:NSRect(origin:.zero,size:frame.size),prefs:prefs);window.contentView=view
            view.petWorld=MacPets(view:view,frame:frame)
            windows.append(window);views.append(view)
        }
        setLevels();assignPositions()
    }
    func assignPositions(){
        guard let primary=NSScreen.screens.first else{return}
        for (i,w) in windows.enumerated(){ if i>=views.count{continue};let origin=w.frame.origin;let top=primary.frame.maxY-w.frame.maxY
            views[i].icons=positions.map{CGPoint(x:$0.x-origin.x,y:$0.y-top)}
        }
    }
    var finderDenied=false
    func refreshIcons(){
        guard (prefs.iconSnow || prefs.pets) && !finderDenied && !busy else{return};busy=true
        DispatchQueue.global(qos:.utility).async { [weak self] in
            var err:NSDictionary?
            let script=NSAppleScript(source:"tell application \"Finder\" to get desktop position of every item of desktop")
            let d=script?.executeAndReturnError(&err)
            var found:[CGPoint]=[]
            if let d=d, d.numberOfItems>0 {
                for i in 1...d.numberOfItems { if let item=d.atIndex(i),item.numberOfItems>=2,let x=item.atIndex(1),let y=item.atIndex(2) { found.append(CGPoint(x:Int(x.int32Value),y:Int(y.int32Value))) } }
            }
            let denied=err != nil
            DispatchQueue.main.async{guard let self=self else{return}; self.busy=false;self.finderDenied=denied;self.positions=found;self.assignPositions()}
        }
    }
    func state(_ item:NSMenuItem,_ on:Bool){item.state=on ? .on : .off}
    @objc func toggleSnow(_ item:NSMenuItem){prefs.snow.toggle();state(item,prefs.snow)}
    @objc func toggleIcons(_ item:NSMenuItem){prefs.iconSnow.toggle();state(item,prefs.iconSnow);if prefs.iconSnow{finderDenied=false;refreshIcons()}}
    @objc func toggleFight(_ item:NSMenuItem){prefs.fight.toggle();state(item,prefs.fight)}
    @objc func togglePets(_ item:NSMenuItem){prefs.pets.toggle();state(item,prefs.pets);if prefs.pets{finderDenied=false;refreshIcons()}}
    @objc func toggleLights(_ item:NSMenuItem){prefs.lights.toggle();state(item,prefs.lights)}
    @objc func toggleGlow(_ item:NSMenuItem){prefs.glow.toggle();state(item,prefs.glow)}
    @objc func toggleAll(_ item:NSMenuItem){prefs.all.toggle();state(item,prefs.all);setLevels()}
    @objc func changeBrightness(_ slider:NSSlider){prefs.brightness=CGFloat(slider.doubleValue/100);prefs.glow=true}
    @objc func showSettings(){
        if settingsWindow == nil {
            let w=NSWindow(contentRect:NSRect(x:0,y:0,width:330,height:120),styleMask:[.titled,.closable],backing:.buffered,defer:false)
            w.title="Снег — настройки";w.isReleasedWhenClosed=false
            let label=NSTextField(labelWithString:"Яркость гирлянды");label.frame=NSRect(x:24,y:70,width:280,height:24);w.contentView?.addSubview(label)
            let slider=NSSlider(value:Double(prefs.brightness*100),minValue:0,maxValue:100,target:self,action:#selector(changeBrightness(_:)));slider.frame=NSRect(x:24,y:31,width:282,height:26);slider.isContinuous=true;w.contentView?.addSubview(slider)
            w.center();settingsWindow=w
        }
        NSApp.activate(ignoringOtherApps:true);settingsWindow?.makeKeyAndOrderFront(nil)
    }
    @objc func quitApp(){NSApp.terminate(nil)}
}
let app=NSApplication.shared
let delegate=AppDelegate()
app.delegate=delegate
app.setActivationPolicy(.accessory)
app.run()
