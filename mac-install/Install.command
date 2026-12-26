#!/bin/bash
set -u
printf '\033]0;Установка Снег\007'
echo "❄  Установка приложения «Снег»"
echo "Приложение собирается непосредственно на твоём Mac."
echo
if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "Этот установщик предназначен только для macOS."
  exit 1
fi
version="$(sw_vers -productVersion)"
major="${version%%.*}"
if [[ "$major" -lt 12 ]]; then
  echo "Нужна macOS 12 или новее. Текущая версия: $version."
  read -r -p "Нажми Enter, чтобы закрыть окно. " _
  exit 1
fi
if ! /usr/bin/xcode-select -p >/dev/null 2>&1 || ! /usr/bin/xcrun --find swiftc >/dev/null 2>&1; then
  echo "Для сборки нужны бесплатные инструменты разработчика Apple."
  echo "Сейчас macOS может предложить установить их."
  /usr/bin/xcode-select --install || true
  echo "После окончания установки снова открой «Установить Снег.command»."
  read -r -p "Нажми Enter, чтобы закрыть окно. " _
  exit 0
fi
work="$(mktemp -d "${TMPDIR:-/tmp}/snow-install.XXXXXX")" || exit 1
trap 'rm -rf "$work"' EXIT
fail() {
  echo
  echo "Не удалось завершить установку. Сфотографируй это окно и отправь в чат."
  read -r -p "Нажми Enter, чтобы закрыть окно. " _
  exit 1
}
app="$work/Снег.app"
mkdir -p "$app/Contents/MacOS" || fail
cat > "$work/Snow.swift" <<'SNOW_SOURCE_EOF'
import AppKit
import CoreGraphics

struct Flake { var x: CGFloat; var y: CGFloat; var r: CGFloat; var v: CGFloat; var phase: CGFloat }
final class Preferences { var snow = true; var lights = true; var iconSnow = true; var all = false; var brightness: CGFloat = 0.85; var glow = true }
final class SnowView: NSView {
    let prefs: Preferences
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
        NSColor.clear.setFill(); NSRectFillUsingOperation(dirtyRect, .copy)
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
        add("Свечение гирлянды",#selector(toggleGlow(_:)),true)
        add("Показывать гирлянду",#selector(toggleLights(_:)),true)
        add("Поверх других приложений",#selector(toggleAll(_:)),false)
        let bright=NSMenuItem(title:"Яркость гирлянды…",action:#selector(showSettings),keyEquivalent:""); bright.target=self;menu.addItem(bright)
        menu.addItem(.separator());let quit=NSMenuItem(title:"Выход",action:#selector(quitApp),keyEquivalent:"q");quit.target=self;menu.addItem(quit);status.menu=menu
        rebuild()
        NotificationCenter.default.addObserver(self,selector:#selector(screenChanged),name:NSApplication.didChangeScreenParametersNotification,object:nil)
        timer=Timer.scheduledTimer(withTimeInterval:1.0/30,repeats:true){[weak self] _ in self?.views.forEach{$0.tick()}}
        iconTimer=Timer.scheduledTimer(withTimeInterval:5,repeats:true){[weak self] _ in self?.refreshIcons()}
        refreshIcons()
    }
    @objc func screenChanged(){ rebuild() }
    func setLevels(){ for w in windows { w.level = prefs.all ? .floating : NSWindow.Level(rawValue:Int(CGWindowLevelForKey(.desktopIconWindow))+1); w.orderFrontRegardless() } }
    func rebuild(){
        windows.forEach{$0.orderOut(nil)};windows=[];views=[]
        for screen in NSScreen.screens {
            let frame=screen.frame
            let window=NSWindow(contentRect:frame,styleMask:.borderless,backing:.buffered,defer:false,screen:screen)
            window.isOpaque=false;window.backgroundColor = .clear;window.hasShadow=false;window.ignoresMouseEvents=true;window.isReleasedWhenClosed=false
            window.collectionBehavior=[.canJoinAllSpaces,.stationary,.ignoresCycle,.fullScreenAuxiliary]
            let view=SnowView(frame:NSRect(origin:.zero,size:frame.size),prefs:prefs);window.contentView=view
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
        guard prefs.iconSnow && !finderDenied && !busy else{return};busy=true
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

SNOW_SOURCE_EOF
cat > "$app/Contents/Info.plist" <<'SNOW_PLIST_EOF'
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"><plist version="1.0"><dict><key>CFBundleExecutable</key><string>Snow</string><key>CFBundleIdentifier</key><string>app.snowbuddha.desktop</string><key>CFBundleName</key><string>Снег</string><key>CFBundleDisplayName</key><string>Снег</string><key>CFBundleVersion</key><string>1</string><key>CFBundleShortVersionString</key><string>1.0</string><key>CFBundlePackageType</key><string>APPL</string><key>LSMinimumSystemVersion</key><string>12.0</string><key>LSUIElement</key><true/><key>NSAppleEventsUsageDescription</key><string>Снег узнаёт только координаты значков Finder, чтобы создавать маленькие сугробы сверху.</string><key>NSHighResolutionCapable</key><true/></dict></plist>
SNOW_PLIST_EOF
echo "Собираю приложение… Это может занять несколько минут."
/usr/bin/xcrun swiftc -swift-version 5 -O "$work/Snow.swift" -o "$app/Contents/MacOS/Snow" || fail
/usr/bin/codesign --force --sign - "$app" || fail
/usr/bin/codesign --verify --deep --strict "$app" || fail
if [[ -w /Applications ]]; then
  folder="/Applications"
else
  folder="$HOME/Applications"
  mkdir -p "$folder" || fail
fi
dest="$folder/Снег.app"
if [[ -e "$dest" ]]; then
  echo "Предыдущая копия «Снег» найдена."
  echo "Закрой её через значок ❄ в строке меню, если она работает."
  read -r -p "Установить новую версию, сохранив старую копию? (да/нет) " reply
  case "$reply" in
    да|y|Y|yes|YES) ;;
    *) echo "Установка отменена."; exit 0 ;;
  esac
  backup="$folder/Снег — резервная копия $(date +%Y%m%d-%H%M%S).app"
  mv "$dest" "$backup" || fail
fi
if ! /usr/bin/ditto "$app" "$dest"; then
  if [[ -n "${backup:-}" && ! -e "$dest" ]]; then mv "$backup" "$dest"; fi
  fail
fi
echo "Готово! Приложение установлено: $dest"
echo "Настройки — по значку ❄ в верхней строке меню."
echo "Для сугробов на значках разреши программе получать их позиции в Finder, если macOS спросит."
/usr/bin/open "$dest" || fail
echo
read -r -p "Нажми Enter, чтобы закрыть установщик. " _
