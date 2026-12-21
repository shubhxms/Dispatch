import SwiftUI
import Sparkle
import Carbon
import Security
import ImageIO

enum Vault {
    static let key: [String:Any] = [kSecClass as String:kSecClassGenericPassword,
        kSecAttrService as String:"app.sav1tr.dispatch.telegram", kSecAttrAccount as String:"connection"]
    static func load() throws -> [String] {
        var q = key
        q[kSecReturnData as String] = true
        var value: CFTypeRef?
        let status = SecItemCopyMatching(q as CFDictionary,&value)
        if status == errSecItemNotFound { return [] }
        guard status == 0, let data = value as? Data,
              let fields = try? JSONDecoder().decode([String].self,from:data), fields.count == 3
        else { throw Failure("Couldn’t read Keychain. Unlock it and reopen Dispatch.") }
        return fields
    }
    static func save(_ fields:[String]) throws {
        let data = try JSONEncoder().encode(fields)
        var q = key
        q[kSecValueData as String] = data
        var result = SecItemAdd(q as CFDictionary,nil)
        if result == errSecDuplicateItem {
            result = SecItemUpdate(key as CFDictionary,[kSecValueData as String:data] as CFDictionary)
        }
        guard result == 0 else { throw Failure("Couldn’t save to Keychain.") }
    }
}

final class ComposerPanel:NSPanel {
    override var canBecomeKey:Bool { true }
    override var canBecomeMain:Bool { false }
    override func cancelOperation(_ sender:Any?) { orderOut(nil) }
}

@MainActor final class Controller:NSObject, NSApplicationDelegate, NSWindowDelegate, ObservableObject {
    let item = NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
    let updates = SPUStandardUpdaterController(startingUpdater:false,updaterDelegate:nil,userDriverDelegate:nil)
    @Published var automaticChecks = false {
        didSet {
            if automaticChecks != updates.updater.automaticallyChecksForUpdates {
                updates.updater.automaticallyChecksForUpdates = automaticChecks
            }
        }
    }
    func applyTheme(_ mode:String) {
        switch mode {
        case "Light": NSApp.appearance = NSAppearance(named:.aqua)
        case "Dark": NSApp.appearance = NSAppearance(named:.darkAqua)
        default: NSApp.appearance = nil
        }
    }
    let panel = ComposerPanel(contentRect:NSRect(x:0,y:0,width:394,height:296),
                              styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
    private var anchor:NSPoint?
    private var display:NSScreen?
    private var preferredSize = NSSize(width:394,height:296)
    var choosingPhoto = false
    var registration:EventHotKeyRef?
    @Published var connection:[String] = []
    @Published var settings = true
    @Published var warning = ""
    @Published var shortcut = ""
    @Published var focus = 0
    var monitor:Any?
    @Published var recording = false
    func applicationDidFinishLaunching(_ notification:Notification) {
        applyTheme(UserDefaults.standard.string(forKey:"appearance") ?? "System")
        updates.startUpdater()
        automaticChecks = updates.updater.automaticallyChecksForUpdates
        do { connection = try Vault.load() } catch { warning = error.localizedDescription }
        settings = connection.isEmpty
        item.button?.image = Mark.template
        item.button?.target = self
        item.button?.action = #selector(menuClick)
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.canJoinAllApplications,.transient,.ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.delegate = self
        let host = NSHostingController(rootView:Composer(app:self))
        host.sizingOptions = [.intrinsicContentSize]
        panel.contentViewController = host
        resize(host.view.intrinsicContentSize)
        NotificationCenter.default.addObserver(self,selector:#selector(displayChanged),name:NSApplication.didChangeScreenParametersNotification,object:nil)
        var spec = EventTypeSpec(eventClass:OSType(kEventClassKeyboard),eventKind:UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(),{ _,_,ptr in
            guard let ptr else { return OSStatus(eventNotHandledErr) }
            MainActor.assumeIsolated { Unmanaged<Controller>.fromOpaque(ptr).takeUnretainedValue().toggle() }
            return noErr
        },1,&spec,Unmanaged.passUnretained(self).toOpaque(),nil)
        let d = UserDefaults.standard
        let dock = UserDefaults.standard.persistentDomain(forName:"com.apple.symbolichotkeys")?["AppleSymbolicHotKeys"] as? [String:Any]
        let dockDisabled = (dock?["52"] as? [String:Any])?["enabled"] as? Bool == false
        if let saved = d.string(forKey:"label"), saved != "⌃⌥D" || d.bool(forKey:"updatedShortcut") {
            bind(d.integer(forKey:"code"),d.integer(forKey:"mods"),saved)
        } else {
            if dockDisabled { bind(kVK_ANSI_D,optionKey | cmdKey,"⌥⌘D") }
            if shortcut.isEmpty { bind(kVK_ANSI_D,controlKey | optionKey | cmdKey,"⌃⌥⌘D") }
        }
        if !shortcut.isEmpty { d.set(true,forKey:"updatedShortcut") }
        DispatchQueue.main.async { self.showComposer() }
    }
    func application(_ application:NSApplication,open urls:[URL]) {
        if urls.contains(where: { $0.absoluteString == "dispatchcomposer://compose" }) {
            DispatchQueue.main.async { self.showComposer() }
        }
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool) -> Bool {
        showComposer()
        return false
    }
    func showComposer(fromMenu:Bool = false) {
        guard !choosingPhoto else { return }
        let pointer = NSEvent.mouseLocation
        display = NSScreen.screens.first { $0.frame.contains(pointer) } ?? NSScreen.main
        anchor = nil
        if fromMenu, let button = item.button, let window = button.window {
            let rect = window.convertToScreen(button.convert(button.bounds,to:nil))
            if display?.frame.contains(NSPoint(x:rect.midX,y:rect.midY)) == true {
                anchor = NSPoint(x:rect.midX,y:rect.minY)
            } else { anchor = pointer }
        }
        resize(preferredSize)
        panel.makeKeyAndOrderFront(nil)
        focus += 1
    }
    func resize(_ size:NSSize) {
        guard size.width > 0, size.height > 0 else { return }
        preferredSize = size
        guard let screen = display else { return }
        let frame = Placement.frame(size:size,visible:screen.visibleFrame,anchor:anchor)
        if panel.frame != frame { panel.setFrame(frame,display:true) }
    }
    @objc func displayChanged() {
        if panel.isVisible && !choosingPhoto { showComposer() }
    }
    func windowDidResignKey(_ notification:Notification) {
        if !choosingPhoto { stopRecording(); panel.orderOut(nil) }
    }
    @objc func menuClick() { toggle(fromMenu:true) }
    func bind(_ code:Int,_ mods:Int,_ label:String) {
        if shortcut == label { return }
        var next:EventHotKeyRef?
        guard RegisterEventHotKey(UInt32(code),UInt32(mods),EventHotKeyID(signature:0x44535054,id:UInt32(code)),GetApplicationEventTarget(),0,&next) == noErr else {
            warning = "Shortcut unavailable. Choose another combination."
            return
        }
        if let registration { UnregisterEventHotKey(registration) }
        registration = next
        shortcut = label
        warning = ""
        let d = UserDefaults.standard
        d.set(code,forKey:"code")
        d.set(mods,forKey:"mods")
        d.set(label,forKey:"label")
    }
    func stopRecording() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        recording = false
    }
    func record() {
        stopRecording()
        recording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching:.keyDown) { [weak self] e in
            guard let self else { return e }
            self.stopRecording()
            if e.keyCode == 53 { return nil }
            var mods = 0, label = ""
            for (flag,mask,symbol) in [(NSEvent.ModifierFlags.control,controlKey,"⌃"),(.option,optionKey,"⌥"),(.shift,shiftKey,"⇧"),(.command,cmdKey,"⌘")] where e.modifierFlags.contains(flag) {
                mods |= mask
                label += symbol
            }
            guard label.count >= 2, let key = e.charactersIgnoringModifiers?.uppercased(), key.range(of:"^[A-Z0-9]$",options:.regularExpression) != nil else {
                self.warning = "Use two or more modifiers and a letter or number."
                return nil
            }
            self.bind(Int(e.keyCode),mods,label+key)
            return nil
        }
    }
    func toggle(fromMenu:Bool = false) {
        guard !choosingPhoto else { return }
        if panel.isVisible { stopRecording(); panel.orderOut(nil) }
        else { showComposer(fromMenu:fromMenu) }
    }
}

struct Composer:View {
    @ObservedObject var app:Controller
    @AppStorage("palette") private var palette = "System"
    var ember:Bool { palette == "Ember" }
    var accent:Color { ember ? .orange : Color(nsColor:.controlAccentColor) }
    var surface:Color {
        if !ember { return Color(nsColor:.textBackgroundColor) }
        return theme == .dark ? Color.black.opacity(0.22) : Color.white.opacity(0.85)
    }
    @AppStorage("appearance") private var appearance = "System"
    @State private var general = false
    @State private var token = ""
    @State private var channel = ""
    @State private var draft = ""
    @State private var photo:Data?
    @State private var busy = false
    @State private var notice = ""
    @State private var sent = false
    @Environment(\.colorScheme) private var theme
    @FocusState private var writing:Bool
    var content:String { draft.trimmingCharacters(in:.whitespacesAndNewlines) }
    var remaining:Int { (photo == nil ? 4096 : 1024) - content.unicodeScalars.count }
    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            HStack {
                Image(nsImage:Mark.template).foregroundStyle(ember ? .orange : accent)
                    .frame(width:36,height:36).background(ember ? Color(white:0.12) : accent.opacity(0.12),in:RoundedRectangle(cornerRadius:10))
                VStack(alignment:.leading,spacing:2) {
                    Text("DISPATCH  /  TELEGRAM").font(.system(size:10,weight:.bold,design:.monospaced)).tracking(1).foregroundStyle(.secondary)
                    Text(app.settings ? "Settings" : app.connection.last ?? "").font(.system(size:17,weight:.bold,design:.rounded)).lineLimit(2)
                }
                Spacer()
                if !app.connection.isEmpty {
                    Button {
                        app.stopRecording()
                        token = ""
                        channel = ""
                        notice = ""; sent = false
                        general = true
                        app.settings.toggle()
                        writing = !app.settings
                    } label:{ Image(systemName:app.settings ? "xmark" : "gearshape") }.buttonStyle(.plain).frame(width:28,height:28).background(.quaternary,in:Circle()).help(app.settings ? "Back to composer" : "Settings")
                }
            }
            TearLine()
            if app.settings { setup } else { editor }
            if !app.warning.isEmpty { Text(app.warning).foregroundStyle(.red).fixedSize(horizontal:false,vertical:true) }
            if !notice.isEmpty { Text(notice).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true) }
        }
        .padding(16).frame(width:394).fixedSize(horizontal:false,vertical:true)
        .background(LinearGradient(colors:[Color.orange.opacity(ember ? (theme == .dark ? 0.12 : 0.10) : 0),Color.clear],startPoint:.topLeading,endPoint:.bottomTrailing))
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius:16,style:.continuous))
        .background(GeometryReader { proxy in
            Color.clear.onChange(of:proxy.size,initial:true) {
                let size = proxy.size
                DispatchQueue.main.async { app.resize(size) }
            }
        })
        .fontDesign(.rounded)
        .tint(accent)
        .disabled(busy)
        .onChange(of:appearance) { app.applyTheme(appearance) }
        .onChange(of:app.focus) { writing = !app.settings }
        .onDisappear { sent = false; app.stopRecording() }
    }
    var setup:some View {
        VStack(alignment:.leading,spacing:10) {
            Picker("Settings", selection:$general) {
                Text("Channel").tag(false)
                Text("General").tag(true)
            }.pickerStyle(.segmented).labelsHidden()
            if !general {
            if !app.connection.isEmpty {
                Text("Connected to " + app.connection[2]).bold()
                Button("Disconnect",role:.destructive) {
                    let result = SecItemDelete(Vault.key as CFDictionary)
                    guard result == 0 || result == errSecItemNotFound else { notice = "Couldn’t remove the connection."; return }
                    app.connection = []
                    token = ""; channel = ""; notice = ""
                }
            }
            Link("1. Create a bot with @BotFather ↗",destination:URL(string:"https://t.me/BotFather")!)
            Text("2. Add the bot as a channel administrator with Post Messages enabled.").fixedSize(horizontal:false,vertical:true)
            SecureField("Bot token",text:$token)
            TextField("@channel or private channel ID (−100…)",text:$channel)
            Text("Saved in your Mac’s Keychain. Connecting won’t send a post.").font(.caption).foregroundStyle(.secondary)
            Button {
                run {
                    let target = channel.trimmingCharacters(in:.whitespacesAndNewlines).replacingOccurrences(of:"−",with:"-")
                    let name = target.replacingOccurrences(of:"https://t.me/",with:"").trimmingCharacters(in:CharacterSet(charactersIn:"/"))
                    let values = try await Telegram.verify(token.trimmingCharacters(in:.whitespacesAndNewlines),name.hasPrefix("-") || name.hasPrefix("@") ? name : "@"+name)
                    try Vault.save(values)
                    app.connection = values
                    token = ""; channel = ""; app.settings = false; writing = true
                }
            } label: {
                Text("Verify and connect").opacity(busy ? 0 : 1)
                    .overlay { if busy { ProgressView().controlSize(.small) } }
            }.buttonStyle(.borderedProminent).disabled(token.isEmpty || channel.isEmpty)
            } else {
            HStack {
                Text("Colors")
                Spacer()
                Picker("Colors",selection:$palette) {
                    Text("System").tag("System")
                    Text("Ember").tag("Ember")
                }.labelsHidden().pickerStyle(.segmented).frame(width:218)
            }
            HStack {
                Text("Appearance")
                Spacer()
                Picker("Appearance",selection:$appearance) {
                    ForEach(["System","Light","Dark"],id:\.self) { Text($0).tag($0) }
                }.labelsHidden().pickerStyle(.segmented).frame(width:218)
            }
            HStack {
                Text("Global shortcut")
                Spacer()
                Button(app.recording ? "Press keys…  Esc to cancel" : app.shortcut.isEmpty ? "Record" : app.shortcut) {
                    if app.recording { app.stopRecording() } else { app.record() }
                }
            }
            if let url = Bundle.main.url(forResource:"Send with Dispatch",withExtension:"shortcut") {
                Button { NSWorkspace.shared.open(url) } label:{
                    Label("Add to Spotlight via Shortcuts", systemImage:"magnifyingglass")
                }
                Text("Search for “Send with Dispatch” to open a post. Press ⌘Return to publish.").font(.caption).foregroundStyle(.secondary)
            }
            TearLine()
            HStack {
                Text("Dispatch " + (Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String ?? "")).bold()
                Spacer()
                Button("Check for Updates…") {
                    app.panel.orderOut(nil)
                    NSApp.activate(ignoringOtherApps:true)
                    app.updates.checkForUpdates(nil)
                }
            }
            Toggle("Check for updates daily",isOn:$app.automaticChecks).toggleStyle(.switch).controlSize(.small)
            Text("Checks GitHub for releases. You decide when to install. Save any draft before restarting.").font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            }
            Button("Quit Dispatch") { NSApp.terminate(nil) }.buttonStyle(.link)
        }.textFieldStyle(.roundedBorder)
    }
    var editor:some View {
        VStack(spacing:12) {
            ZStack(alignment:.topLeading) {
                if draft.isEmpty && !sent { Text(photo == nil ? "Write a post…" : "Add a caption…").foregroundStyle(.tertiary).padding(.leading,5).padding(.top,1) }
                TextEditor(text:$draft).scrollContentBackground(.hidden).focused($writing)
            }.font(.system(size:17,design:.rounded)).frame(height:118)
                .overlay {
                    if sent {
                        VStack(spacing:6) {
                            Image(systemName:"checkmark.circle.fill").font(.system(size:30)).foregroundStyle(.green)
                            Text("Sent to " + (app.connection.last ?? "channel")).font(.headline).lineLimit(2).multilineTextAlignment(.center)
                        }
                        .frame(maxWidth:.infinity,maxHeight:.infinity)
                        .background(Color.green.opacity(0.10),in:RoundedRectangle(cornerRadius:9))
                        .allowsHitTesting(false)
                    }
                }
                .task(id:sent) {
                    guard sent else { return }
                    try? await Task.sleep(for:.milliseconds(1800))
                    if !Task.isCancelled { withAnimation(.easeOut(duration:0.15)) { sent = false } }
                }
                .padding(11)
                .background(surface,in:RoundedRectangle(cornerRadius:14))
                .overlay(RoundedRectangle(cornerRadius:14).stroke(sent ? Color.green.opacity(0.55) : accent.opacity(writing ? 0.48 : 0.16)))
            if let photo, let preview = NSImage(data:photo) {
                Image(nsImage:preview).resizable().scaledToFit().frame(maxWidth:.infinity,maxHeight:145)
                    .background(.quaternary,in:RoundedRectangle(cornerRadius:10))
                    .overlay(alignment:.topTrailing) {
                        Button { self.photo = nil } label:{ Image(systemName:"xmark.circle.fill") }.padding(6)
                    }
            }
            TearLine()
            HStack(spacing:12) {
                Button {
                    let p = NSOpenPanel()
                    p.allowedContentTypes = [.image]
                    app.choosingPhoto = true
                    defer { app.choosingPhoto = false; app.panel.makeKeyAndOrderFront(nil) }
                    if p.runModal() == .OK, let url = p.url { attach(try? Data(contentsOf:url)) }
                } label:{ Image(systemName:"photo.badge.plus").font(.title3) }.help("Choose an image")
                Button { attach(NSImage(pasteboard:.general)?.tiffRepresentation) } label:{ Image(systemName:"doc.on.clipboard").font(.title3) }.help("Paste image from clipboard")
                Spacer()
                ZStack {
                    Circle().stroke(.secondary.opacity(0.18),lineWidth:3)
                    Circle().trim(from:0,to:min(1,CGFloat(content.unicodeScalars.count)/(photo == nil ? 4096 : 1024)))
                        .stroke(remaining < 0 ? Color.red : accent,style:StrokeStyle(lineWidth:3,lineCap:.round)).rotationEffect(.degrees(-90))
                }.frame(width:15,height:15)
                Text(String(remaining)).monospacedDigit().font(.caption).foregroundStyle(remaining < 0 ? Color.red : .secondary)
                Button {
                    run {
                        let c = app.connection
                        var fields = ["chat_id":c[1]]
                        if !content.isEmpty { fields[photo == nil ? "text":"caption"] = content }
                        _ = try await Telegram.call(c[0],photo == nil ? "sendMessage":"sendPhoto",fields,photo)
                        draft = ""; photo = nil; sent = true; writing = true
                        NSAccessibility.post(element:app.panel.contentViewController!.view,notification:.announcementRequested,userInfo:[.announcement:"Sent to " + c[2],.priority:NSAccessibilityPriorityLevel.high.rawValue])
                    }
                } label: {
                    HStack(spacing:6) {
                        Text("Send")
                        Image(systemName:"arrow.up.right")
                            .frame(width:16,height:16)
                            .opacity(busy ? 0 : 1)
                            .overlay { if busy { ProgressView().controlSize(.small) } }
                    }
                }
                .accessibilityLabel(busy ? "Sending" : "Send")
                .keyboardShortcut(.return,modifiers:.command).modifier(SendStyle(ember:ember)).help("Publish to channel (⌘Return)")
                .disabled(remaining < 0 || (content.isEmpty && photo == nil))
            }.buttonStyle(.borderless)
        }.onChange(of:draft) { if !draft.isEmpty { sent = false; notice = "" } }
    }
    func attach(_ data:Data?) {
        guard let data, let src = CGImageSourceCreateWithData(data as CFData,nil),
              let img = CGImageSourceCreateThumbnailAtIndex(src,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:2560] as CFDictionary),
              let jpg = NSBitmapImageRep(cgImage:img).representation(using:.jpeg,properties:[.compressionFactor:0.89]),
              jpg.count <= 10_000_000 else { notice = "Choose a smaller, readable image."; return }
        sent = false
        photo = jpg
        notice = ""
    }
    func run(_ action:@escaping @MainActor () async throws -> Void) {
        guard !busy else { return }
        busy = true; notice = ""
        Task { @MainActor in
            defer { busy = false }
            do { try await action() }
            catch { notice = error.localizedDescription }
        }
    }
}

@main struct DispatchApp:App {
    @NSApplicationDelegateAdaptor(Controller.self) var controller
    var body:some Scene { Settings { EmptyView() } }
}
