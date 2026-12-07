import Cocoa
import AVFoundation

// MARK: - Data

struct VoiceItem: Codable {
    var name: String
    var id: String
}

enum Store {
    static let builtInVoices: [VoiceItem] = [
        VoiceItem(name: "adsanalytics videof2", id: "292a8624-2d20-417b-84df-f0dc2a8e2bfe"),
        VoiceItem(name: "adsanalytics", id: "e6348afa-127d-4a5c-949e-95dc1086da2b")
    ]

    static var apiKey: String {
        get { return UserDefaults.standard.string(forKey: "apiKey") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "apiKey") }
    }

    static var clonedVoices: [VoiceItem] {
        get {
            if let data = UserDefaults.standard.data(forKey: "clonedVoices"),
               let arr = try? JSONDecoder().decode([VoiceItem].self, from: data) {
                return arr
            }
            return []
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                UserDefaults.standard.set(data, forKey: "clonedVoices")
            }
        }
    }

    static var allVoices: [VoiceItem] {
        return builtInVoices + clonedVoices
    }
}

let languages: [(name: String, code: String)] = [
    ("English", "en"), ("Bengali", "bn"), ("Hindi", "hi"), ("Arabic", "ar"),
    ("French", "fr"), ("German", "de"), ("Spanish", "es"), ("Portuguese", "pt"),
    ("Italian", "it"), ("Japanese", "ja"), ("Korean", "ko"), ("Chinese", "zh"),
    ("Russian", "ru"), ("Turkish", "tr"), ("Urdu", "ur"), ("Tamil", "ta"),
    ("Indonesian", "id"), ("Malay", "ms"), ("Dutch", "nl"), ("Polish", "pl")
]

let accentMap: [String: [String]] = [
    "en": ["african-american", "arabic-english", "australian", "british", "california",
           "canadian-english", "general-american", "indian-english", "irish",
           "midwestern-american", "new-york", "new-zealand", "philippine-english",
           "scottish", "singaporean", "south-african", "southern-us"],
    "bn": ["indian-bengali", "jessore"],
    "hi": ["standard-hindi", "bagheli"],
    "ar": ["egyptian-arabic", "emirati-arabic", "khaleeji", "middle-eastern-arabic", "modern-standard-arabic"],
    "fr": ["african-french", "belgian-french", "canadian-french", "parisian"],
    "de": ["austrian-german", "standard-german", "swiss-standard"],
    "es": ["argentinian", "camba", "castilian", "chilean", "colombian", "dominican", "mexican",
           "panamanian", "peruvian", "puerto-rican", "united-states-spanish"],
    "pt": ["brazilian-portuguese", "european-portuguese"],
    "ur": ["indian-urdu", "urdu"]
]

let emotions: [String] = [
    "neutral", "happy", "excited", "enthusiastic", "elated", "euphoric", "triumphant", "amazed",
    "surprised", "flirtatious", "curious", "content", "peaceful", "serene", "calm", "grateful",
    "affectionate", "trust", "sympathetic", "anticipation", "mysterious", "angry", "mad",
    "outraged", "frustrated", "agitated", "threatened", "disgusted", "contempt", "envious",
    "sarcastic", "ironic", "sad", "dejected", "melancholic", "disappointed", "hurt", "guilty",
    "bored", "tired", "rejected", "nostalgic", "wistful", "apologetic", "hesitant", "insecure",
    "confused", "resigned", "anxious", "panicked", "alarmed", "scared", "proud", "confident",
    "distant", "skeptical", "contemplative", "determined"
]

let sampleRates: [(title: String, value: Int)] = [
    ("8 kHz", 8000), ("16 kHz", 16000), ("22.05 kHz", 22050),
    ("24 kHz", 24000), ("44.1 kHz", 44100), ("48 kHz", 48000)
]

let allowedClipExtensions: [String] = ["flac", "mp3", "mpeg", "mpga", "oga", "ogg", "wav", "webm", "m4a"]

let apiVersion = "2026-08-14"

// MARK: - Colors

let colMain = NSColor(white: 0.075, alpha: 1)
let colSidebar = NSColor(white: 0.095, alpha: 1)
let colPanel = NSColor(white: 0.105, alpha: 1)
let colBorder = NSColor(white: 1.0, alpha: 0.12)
let colGreen = NSColor(red: 0.66, green: 0.82, blue: 0.62, alpha: 1)
let colDarkBtn = NSColor(white: 0.19, alpha: 1)
let colTextDim = NSColor(white: 0.62, alpha: 1)

// MARK: - Basic helpers

extension Data {
    mutating func appendString(_ s: String) {
        if let d = s.data(using: .utf8) {
            self.append(d)
        }
    }
}

func mimeType(forExtension ext: String) -> String {
    switch ext.lowercased() {
    case "mp3", "mpeg", "mpga": return "audio/mpeg"
    case "wav": return "audio/wav"
    case "flac": return "audio/flac"
    case "ogg", "oga": return "audio/ogg"
    case "webm": return "audio/webm"
    case "m4a": return "audio/mp4"
    default: return "application/octet-stream"
    }
}

func prettyAccent(_ id: String) -> String {
    return id.replacingOccurrences(of: "-", with: " ").capitalized
}

func fmtTime(_ t: Double) -> String {
    let total = Int(t)
    return String(format: "%d:%02d", total / 60, total % 60)
}

// MARK: - View helpers

class BoxView: NSView {
    init(fill: NSColor, border: NSColor?, radius: CGFloat) {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = fill.cgColor
        layer?.cornerRadius = radius
        if let b = border {
            layer?.borderColor = b.cgColor
            layer?.borderWidth = 1
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

final class DropBox: BoxView {
    var onDrop: ((URL) -> Void)?

    override init(fill: NSColor, border: NSColor?, radius: CGFloat) {
        super.init(fill: fill, border: border, radius: radius)
        registerForDraggedTypes([.fileURL])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        return .copy
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let opts: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        if let urls = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: opts) as? [URL],
           let first = urls.first {
            if let handler = onDrop {
                handler(first)
            }
            return true
        }
        return false
    }
}

enum ButtonKind {
    case green
    case dark
}

func styleButton(_ b: NSButton, title: String, kind: ButtonKind) {
    b.isBordered = false
    b.wantsLayer = true
    b.layer?.cornerRadius = 8
    b.layer?.backgroundColor = (kind == .green ? colGreen : colDarkBtn).cgColor
    let para = NSMutableParagraphStyle()
    para.alignment = .center
    let textColor: NSColor = (kind == .green) ? NSColor(white: 0.08, alpha: 1) : NSColor.white
    b.attributedTitle = NSAttributedString(string: "     " + title + "     ", attributes: [
        .foregroundColor: textColor,
        .font: NSFont.systemFont(ofSize: 14, weight: .medium),
        .paragraphStyle: para
    ])
}

func makeButton(_ title: String, _ kind: ButtonKind, _ target: AnyObject?, _ action: Selector?) -> NSButton {
    let b = NSButton(title: title, target: target, action: action)
    styleButton(b, title: title, kind: kind)
    b.translatesAutoresizingMaskIntoConstraints = false
    b.heightAnchor.constraint(equalToConstant: 36).isActive = true
    return b
}

func setEnabled(_ b: NSButton, _ on: Bool) {
    b.isEnabled = on
    b.alphaValue = on ? 1.0 : 0.5
}

func makeText(_ s: String, size: CGFloat, weight: NSFont.Weight = .regular, color: NSColor = NSColor.white) -> NSTextField {
    let t = NSTextField(labelWithString: s)
    t.font = NSFont.systemFont(ofSize: size, weight: weight)
    t.textColor = color
    t.translatesAutoresizingMaskIntoConstraints = false
    return t
}

func makeWrap(_ s: String, size: CGFloat, color: NSColor) -> NSTextField {
    let t = NSTextField(wrappingLabelWithString: s)
    t.font = NSFont.systemFont(ofSize: size)
    t.textColor = color
    t.isSelectable = true
    t.translatesAutoresizingMaskIntoConstraints = false
    return t
}

func makeMono(_ s: String) -> NSTextField {
    let t = NSTextField(labelWithString: s)
    t.font = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
    t.textColor = colTextDim
    t.translatesAutoresizingMaskIntoConstraints = false
    return t
}

func makePopup(_ items: [String]) -> NSPopUpButton {
    let p = NSPopUpButton(frame: .zero, pullsDown: false)
    p.addItems(withTitles: items)
    return p
}

func makeSpacer() -> NSView {
    let v = NSView()
    v.translatesAutoresizingMaskIntoConstraints = false
    v.setContentHuggingPriority(NSLayoutConstraint.Priority(1), for: .horizontal)
    v.setContentCompressionResistancePriority(NSLayoutConstraint.Priority(1), for: .horizontal)
    return v
}

func pinEdges(_ child: NSView, _ parent: NSView, _ l: CGFloat = 0, _ t: CGFloat = 0, _ r: CGFloat = 0, _ b: CGFloat = 0) {
    child.translatesAutoresizingMaskIntoConstraints = false
    parent.addSubview(child)
    NSLayoutConstraint.activate([
        child.leadingAnchor.constraint(equalTo: parent.leadingAnchor, constant: l),
        child.topAnchor.constraint(equalTo: parent.topAnchor, constant: t),
        child.trailingAnchor.constraint(equalTo: parent.trailingAnchor, constant: -r),
        child.bottomAnchor.constraint(equalTo: parent.bottomAnchor, constant: -b)
    ])
}

func fillWidth(_ views: [NSView], _ stack: NSStackView) {
    for v in views {
        v.translatesAutoresizingMaskIntoConstraints = false
        v.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
    }
}

func makeHeader(_ title: String) -> NSView {
    let h = NSView()
    h.translatesAutoresizingMaskIntoConstraints = false
    let t = makeText(title, size: 17, weight: .medium)
    let line = BoxView(fill: colBorder, border: nil, radius: 0)
    line.translatesAutoresizingMaskIntoConstraints = false
    h.addSubview(t)
    h.addSubview(line)
    NSLayoutConstraint.activate([
        h.heightAnchor.constraint(equalToConstant: 64),
        t.leadingAnchor.constraint(equalTo: h.leadingAnchor, constant: 28),
        t.centerYAnchor.constraint(equalTo: h.centerYAnchor),
        line.leadingAnchor.constraint(equalTo: h.leadingAnchor),
        line.trailingAnchor.constraint(equalTo: h.trailingAnchor),
        line.bottomAnchor.constraint(equalTo: h.bottomAnchor),
        line.heightAnchor.constraint(equalToConstant: 1)
    ])
    return h
}

func makeSliderRow(_ slider: NSSlider, _ valueLabel: NSTextField) -> NSStackView {
    valueLabel.alignment = .right
    valueLabel.translatesAutoresizingMaskIntoConstraints = false
    valueLabel.widthAnchor.constraint(equalToConstant: 52).isActive = true
    slider.translatesAutoresizingMaskIntoConstraints = false
    slider.setContentHuggingPriority(NSLayoutConstraint.Priority(1), for: .horizontal)
    slider.trackFillColor = colGreen
    let s = NSStackView(views: [slider, valueLabel])
    s.orientation = .horizontal
    s.alignment = .centerY
    s.distribution = .fill
    s.spacing = 8
    return s
}

// MARK: - Controller

final class AppController: NSObject, NSApplicationDelegate, AVAudioRecorderDelegate {
    var window: NSWindow!

    // Sidebar
    let apiKeyField = NSSecureTextField()
    var keyStatus: NSTextField!
    var navTTS: NSButton!
    var navClone: NSButton!
    var ttsPage: NSView!
    var clonePage: NSView!

    // Text to Speech
    let voicePopup = NSPopUpButton(frame: .zero, pullsDown: false)
    let modelPopup = makePopup(["sonic-3.6", "sonic-3.5", "sonic-3"])
    let ttsLanguagePopup = makePopup(languages.map { $0.name })
    let sampleRatePopup = makePopup(sampleRates.map { $0.title })
    let speedSlider = NSSlider(value: 1.0, minValue: 0.6, maxValue: 1.5, target: nil, action: nil)
    let volumeSlider = NSSlider(value: 1.0, minValue: 0.5, maxValue: 2.0, target: nil, action: nil)
    let speedValueLabel = makeText("1.00x", size: 12, color: colTextDim)
    let volumeValueLabel = makeText("1.00x", size: 12, color: colTextDim)
    let emotionPopup = makePopup(["(auto)"] + emotions)
    let pronField = NSTextField(string: "")
    let transcriptView = NSTextView(frame: NSRect(x: 0, y: 0, width: 600, height: 300))
    var generateButton: NSButton!
    var playButton: NSButton!
    var downloadButton: NSButton!
    var playerTitle: NSTextField!
    var playerSub: NSTextField!
    var progress: NSProgressIndicator!
    let ttsStatus = makeWrap("", size: 12, color: colTextDim)
    var lastAudio: Data?
    var player: AVAudioPlayer?
    var playShowsPause = false
    var lastVoiceName = ""
    var lastRateTitle = ""
    var uiTimer: Timer?

    // Instant Clone
    var stepLabel: NSTextField!
    var stepTitle: NSTextField!
    var steps: [NSView] = []
    var currentStep = 0
    var uploadButton: NSButton!
    var recordButton: NSButton!
    var step1Status: NSTextField!
    var previewButton: NSButton!
    var clipNameLabel: NSTextField!
    var clipInfoLabel: NSTextField!
    var replaceButton: NSButton!
    var nextButton: NSButton!
    var step2Status: NSTextField!
    let cloneNameField = NSTextField(string: "")
    let cloneDescField = NSTextField(string: "")
    let cloneLanguagePopup = makePopup(languages.map { $0.name })
    let cloneAccentPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    var audioSummary: NSTextField!
    let consentCheckbox = NSButton(checkboxWithTitle: "I have consent to clone this voice", target: nil, action: nil)
    var backButton3: NSButton!
    var cloneButton: NSButton!
    var tryButton: NSButton!
    var cloneStatus: NSTextField!
    var currentAccentIds: [String] = []
    var clipURL: URL?
    var previewPlayer: AVAudioPlayer?
    var previewActive = false
    var recorder: AVAudioRecorder?
    var isRecording = false

    // MARK: Launch

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.appearance = NSAppearance(named: .darkAqua)
        buildMenu()
        buildWindow()
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return true
    }

    func buildMenu() {
        let mainMenu = NSMenu()

        let appItem = NSMenuItem()
        mainMenu.addItem(appItem)
        let appMenu = NSMenu()
        appItem.submenu = appMenu
        appMenu.addItem(NSMenuItem(title: "Quit Voice Studio", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))

        let editItem = NSMenuItem()
        mainMenu.addItem(editItem)
        let editMenu = NSMenu(title: "Edit")
        editItem.submenu = editMenu
        editMenu.addItem(NSMenuItem(title: "Undo", action: Selector(("undo:")), keyEquivalent: "z"))
        editMenu.addItem(NSMenuItem.separator())
        editMenu.addItem(NSMenuItem(title: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x"))
        editMenu.addItem(NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
        editMenu.addItem(NSMenuItem(title: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v"))
        editMenu.addItem(NSMenuItem(title: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"))

        NSApp.mainMenu = mainMenu
    }

    func buildWindow() {
        let root = BoxView(fill: colMain, border: nil, radius: 0)

        let sidebar = buildSidebar()
        let main = NSView()
        main.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(sidebar)
        root.addSubview(main)

        NSLayoutConstraint.activate([
            sidebar.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            sidebar.topAnchor.constraint(equalTo: root.topAnchor),
            sidebar.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            sidebar.widthAnchor.constraint(equalToConstant: 220),
            main.leadingAnchor.constraint(equalTo: sidebar.trailingAnchor),
            main.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            main.topAnchor.constraint(equalTo: root.topAnchor),
            main.bottomAnchor.constraint(equalTo: root.bottomAnchor)
        ])

        ttsPage = buildTTSPage()
        clonePage = buildClonePage()
        pinEdges(ttsPage, main)
        pinEdges(clonePage, main)

        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1120, height: 780),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable],
                          backing: .buffered,
                          defer: false)
        window.title = "Voice Studio"
        window.appearance = NSAppearance(named: .darkAqua)
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 920, height: 720)
        window.contentView = root
        window.center()
        showPage(0)
        window.makeKeyAndOrderFront(nil)

        uiTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            self.updateUI()
        }
    }

    // MARK: Sidebar

    func buildSidebar() -> NSView {
        let sb = BoxView(fill: colSidebar, border: nil, radius: 0)
        sb.translatesAutoresizingMaskIntoConstraints = false

        let brand = makeText("VOICE STUDIO", size: 15, weight: .bold)
        let models = makeText("Models", size: 12, weight: .medium, color: colTextDim)

        navTTS = makeNavButton(#selector(navTTSTapped))
        navClone = makeNavButton(#selector(navCloneTapped))
        let navStack = NSStackView(views: [navTTS, navClone])
        navStack.orientation = .vertical
        navStack.alignment = .leading
        navStack.spacing = 4
        navStack.translatesAutoresizingMaskIntoConstraints = false
        navTTS.widthAnchor.constraint(equalTo: navStack.widthAnchor).isActive = true
        navClone.widthAnchor.constraint(equalTo: navStack.widthAnchor).isActive = true

        let keyTitle = makeText("API Key", size: 12, weight: .medium, color: colTextDim)
        apiKeyField.placeholderString = "sk_car_..."
        apiKeyField.stringValue = Store.apiKey
        let saveKeyButton = makeButton("Save key", .dark, self, #selector(saveKeyTapped))
        keyStatus = makeWrap("", size: 11, color: colTextDim)
        let keyStack = NSStackView(views: [keyTitle, apiKeyField, saveKeyButton, keyStatus])
        keyStack.orientation = .vertical
        keyStack.alignment = .leading
        keyStack.spacing = 8
        keyStack.translatesAutoresizingMaskIntoConstraints = false
        fillWidth([apiKeyField, saveKeyButton, keyStatus], keyStack)

        sb.addSubview(brand)
        sb.addSubview(models)
        sb.addSubview(navStack)
        sb.addSubview(keyStack)

        NSLayoutConstraint.activate([
            brand.leadingAnchor.constraint(equalTo: sb.leadingAnchor, constant: 20),
            brand.topAnchor.constraint(equalTo: sb.topAnchor, constant: 26),
            models.leadingAnchor.constraint(equalTo: sb.leadingAnchor, constant: 20),
            models.topAnchor.constraint(equalTo: brand.bottomAnchor, constant: 34),
            navStack.leadingAnchor.constraint(equalTo: sb.leadingAnchor, constant: 10),
            navStack.trailingAnchor.constraint(equalTo: sb.trailingAnchor, constant: -10),
            navStack.topAnchor.constraint(equalTo: models.bottomAnchor, constant: 8),
            keyStack.leadingAnchor.constraint(equalTo: sb.leadingAnchor, constant: 14),
            keyStack.trailingAnchor.constraint(equalTo: sb.trailingAnchor, constant: -14),
            keyStack.bottomAnchor.constraint(equalTo: sb.bottomAnchor, constant: -18)
        ])
        return sb
    }

    func makeNavButton(_ action: Selector) -> NSButton {
        let b = NSButton(title: "", target: self, action: action)
        b.isBordered = false
        b.alignment = .left
        b.wantsLayer = true
        b.layer?.cornerRadius = 8
        b.translatesAutoresizingMaskIntoConstraints = false
        b.heightAnchor.constraint(equalToConstant: 38).isActive = true
        return b
    }

    func styleNav(_ b: NSButton, selected: Bool, title: String) {
        let para = NSMutableParagraphStyle()
        para.alignment = .left
        let color: NSColor = selected ? NSColor.white : NSColor(white: 0.72, alpha: 1)
        b.attributedTitle = NSAttributedString(string: "   " + title, attributes: [
            .foregroundColor: color,
            .font: NSFont.systemFont(ofSize: 14, weight: .medium),
            .paragraphStyle: para
        ])
        b.layer?.backgroundColor = selected ? NSColor(white: 0.22, alpha: 1).cgColor : NSColor.clear.cgColor
    }

    @objc func navTTSTapped() { showPage(0) }
    @objc func navCloneTapped() { showPage(1) }

    func showPage(_ i: Int) {
        ttsPage.isHidden = (i != 0)
        clonePage.isHidden = (i != 1)
        styleNav(navTTS, selected: i == 0, title: "Text-to-Speech")
        styleNav(navClone, selected: i == 1, title: "Instant Clone")
    }

    @objc func saveKeyTapped() {
        let k = currentKey()
        if k.isEmpty {
            setStatus(keyStatus, "API key is empty.", error: true)
        } else {
            setStatus(keyStatus, "Saved.")
        }
    }

    func currentKey() -> String {
        let k = apiKeyField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if !k.isEmpty {
            Store.apiKey = k
        }
        return k
    }

    func setStatus(_ label: NSTextField, _ text: String, error: Bool = false) {
        label.stringValue = text
        label.textColor = error ? NSColor.systemRed : colTextDim
    }

    func errorText(_ data: Data?, _ status: Int) -> String {
        var msg = "Request failed (HTTP \(status))"
        if let d = data, let s = String(data: d, encoding: .utf8), !s.isEmpty {
            msg += ": " + String(s.prefix(400))
        }
        return msg
    }

    // MARK: Text-to-Speech page

    func buildTTSPage() -> NSView {
        let page = NSView()
        page.translatesAutoresizingMaskIntoConstraints = false
        let header = makeHeader("Text-to-Speech")
        page.addSubview(header)

        let left = BoxView(fill: colPanel, border: colBorder, radius: 10)
        let right = BoxView(fill: colPanel, border: colBorder, radius: 10)
        left.translatesAutoresizingMaskIntoConstraints = false
        right.translatesAutoresizingMaskIntoConstraints = false
        page.addSubview(left)
        page.addSubview(right)

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: page.topAnchor),
            header.leadingAnchor.constraint(equalTo: page.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: page.trailingAnchor),
            right.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 20),
            right.trailingAnchor.constraint(equalTo: page.trailingAnchor, constant: -24),
            right.bottomAnchor.constraint(equalTo: page.bottomAnchor, constant: -24),
            right.widthAnchor.constraint(equalToConstant: 300),
            left.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 20),
            left.leadingAnchor.constraint(equalTo: page.leadingAnchor, constant: 24),
            left.trailingAnchor.constraint(equalTo: right.leadingAnchor, constant: -16),
            left.bottomAnchor.constraint(equalTo: page.bottomAnchor, constant: -24)
        ])

        buildTranscriptPanel(left)
        buildSettingsPanel(right)
        return page
    }

    func buildTranscriptPanel(_ panel: NSView) {
        let title = makeMono("transcript")
        ttsLanguagePopup.translatesAutoresizingMaskIntoConstraints = false

        transcriptView.isRichText = false
        transcriptView.font = NSFont.systemFont(ofSize: 15)
        transcriptView.textColor = NSColor.white
        transcriptView.insertionPointColor = NSColor.white
        transcriptView.drawsBackground = false
        transcriptView.textContainerInset = NSSize(width: 10, height: 10)
        transcriptView.isVerticallyResizable = true
        transcriptView.isHorizontallyResizable = false
        transcriptView.autoresizingMask = [.width]
        transcriptView.minSize = NSSize(width: 0, height: 0)
        transcriptView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        transcriptView.textContainer?.widthTracksTextView = true
        transcriptView.isAutomaticQuoteSubstitutionEnabled = false
        transcriptView.isAutomaticDashSubstitutionEnabled = false

        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        scroll.documentView = transcriptView
        scroll.translatesAutoresizingMaskIntoConstraints = false

        generateButton = makeButton("Generate", .green, self, #selector(generateTapped))
        let bar = buildPlayerBar()

        panel.addSubview(title)
        panel.addSubview(ttsLanguagePopup)
        panel.addSubview(scroll)
        panel.addSubview(ttsStatus)
        panel.addSubview(generateButton)
        panel.addSubview(bar)

        NSLayoutConstraint.activate([
            title.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 14),
            title.topAnchor.constraint(equalTo: panel.topAnchor, constant: 12),
            ttsLanguagePopup.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 14),
            ttsLanguagePopup.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 8),
            ttsLanguagePopup.widthAnchor.constraint(greaterThanOrEqualToConstant: 170),
            scroll.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 8),
            scroll.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -8),
            scroll.topAnchor.constraint(equalTo: ttsLanguagePopup.bottomAnchor, constant: 8),
            scroll.bottomAnchor.constraint(equalTo: generateButton.topAnchor, constant: -10),
            generateButton.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -14),
            generateButton.bottomAnchor.constraint(equalTo: bar.topAnchor, constant: -12),
            ttsStatus.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 14),
            ttsStatus.trailingAnchor.constraint(equalTo: generateButton.leadingAnchor, constant: -12),
            ttsStatus.centerYAnchor.constraint(equalTo: generateButton.centerYAnchor),
            bar.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 14),
            bar.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -14),
            bar.bottomAnchor.constraint(equalTo: panel.bottomAnchor, constant: -14),
            bar.heightAnchor.constraint(equalToConstant: 90)
        ])
    }

    func buildPlayerBar() -> NSView {
        let bar = BoxView(fill: NSColor(white: 0.07, alpha: 1), border: colBorder, radius: 12)
        bar.translatesAutoresizingMaskIntoConstraints = false

        playButton = makeButton("Play", .green, self, #selector(playPauseTapped))
        downloadButton = makeButton("Download", .dark, self, #selector(saveTapped))
        playerTitle = makeText("No audio generated yet", size: 14, weight: .semibold)
        playerTitle.lineBreakMode = .byTruncatingTail
        playerTitle.setContentCompressionResistancePriority(NSLayoutConstraint.Priority(1), for: .horizontal)
        playerSub = makeText("Click Generate to create speech", size: 12, color: colTextDim)
        playerSub.lineBreakMode = .byTruncatingTail
        playerSub.setContentCompressionResistancePriority(NSLayoutConstraint.Priority(1), for: .horizontal)

        progress = NSProgressIndicator()
        progress.style = .bar
        progress.isIndeterminate = false
        progress.minValue = 0
        progress.maxValue = 1
        progress.doubleValue = 0
        progress.translatesAutoresizingMaskIntoConstraints = false

        bar.addSubview(playButton)
        bar.addSubview(downloadButton)
        bar.addSubview(playerTitle)
        bar.addSubview(playerSub)
        bar.addSubview(progress)

        NSLayoutConstraint.activate([
            playButton.leadingAnchor.constraint(equalTo: bar.leadingAnchor, constant: 12),
            playButton.topAnchor.constraint(equalTo: bar.topAnchor, constant: 12),
            downloadButton.trailingAnchor.constraint(equalTo: bar.trailingAnchor, constant: -12),
            downloadButton.topAnchor.constraint(equalTo: bar.topAnchor, constant: 12),
            playerTitle.leadingAnchor.constraint(equalTo: playButton.trailingAnchor, constant: 12),
            playerTitle.trailingAnchor.constraint(equalTo: downloadButton.leadingAnchor, constant: -12),
            playerTitle.topAnchor.constraint(equalTo: bar.topAnchor, constant: 12),
            playerSub.leadingAnchor.constraint(equalTo: playerTitle.leadingAnchor),
            playerSub.trailingAnchor.constraint(equalTo: playerTitle.trailingAnchor),
            playerSub.topAnchor.constraint(equalTo: playerTitle.bottomAnchor, constant: 3),
            progress.leadingAnchor.constraint(equalTo: bar.leadingAnchor, constant: 14),
            progress.trailingAnchor.constraint(equalTo: bar.trailingAnchor, constant: -14),
            progress.bottomAnchor.constraint(equalTo: bar.bottomAnchor, constant: -14)
        ])
        return bar
    }

    func buildSettingsPanel(_ panel: NSView) {
        speedSlider.target = self
        speedSlider.action = #selector(sliderChanged(_:))
        volumeSlider.target = self
        volumeSlider.action = #selector(sliderChanged(_:))
        sampleRatePopup.selectItem(at: 4)
        refreshVoicePopup(selectLast: false)
        pronField.placeholderString = "Optional"

        let speedRow = makeSliderRow(speedSlider, speedValueLabel)
        let volumeRow = makeSliderRow(volumeSlider, volumeValueLabel)

        let stack = NSStackView(views: [
            makeMono("voice"), voicePopup,
            makeMono("model_id"), modelPopup,
            makeMono("sample_rate"), sampleRatePopup,
            makeMono("generation_config"),
            makeMono("speed"), speedRow,
            makeMono("volume"), volumeRow,
            makeMono("emotion"), emotionPopup,
            makeMono("pronunciation_dict_id"), pronField
        ])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.setCustomSpacing(16, after: voicePopup)
        stack.setCustomSpacing(16, after: modelPopup)
        stack.setCustomSpacing(18, after: sampleRatePopup)
        stack.setCustomSpacing(14, after: speedRow)
        stack.setCustomSpacing(18, after: volumeRow)
        stack.setCustomSpacing(16, after: emotionPopup)
        fillWidth([voicePopup, modelPopup, sampleRatePopup, speedRow, volumeRow, emotionPopup, pronField], stack)

        panel.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -16),
            stack.topAnchor.constraint(equalTo: panel.topAnchor, constant: 16)
        ])
    }

    func refreshVoicePopup(selectLast: Bool) {
        voicePopup.removeAllItems()
        let voices = Store.allVoices
        for v in voices {
            voicePopup.menu?.addItem(NSMenuItem(title: v.name, action: nil, keyEquivalent: ""))
        }
        if selectLast && voices.count > 0 {
            voicePopup.selectItem(at: voices.count - 1)
        } else if voices.count > 0 {
            voicePopup.selectItem(at: 0)
        }
    }

    @objc func sliderChanged(_ sender: NSSlider) {
        let v = (sender.doubleValue * 100).rounded() / 100
        if sender === speedSlider {
            speedValueLabel.stringValue = String(format: "%.2fx", v)
        } else {
            volumeValueLabel.stringValue = String(format: "%.2fx", v)
        }
    }

    @objc func generateTapped() {
        let key = currentKey()
        if key.isEmpty {
            setStatus(ttsStatus, "Enter your Cartesia API key in the sidebar first.", error: true)
            return
        }
        let text = transcriptView.string.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty {
            setStatus(ttsStatus, "Type some text in the transcript box first.", error: true)
            return
        }
        let voices = Store.allVoices
        let vIndex = voicePopup.indexOfSelectedItem
        if vIndex < 0 || vIndex >= voices.count {
            setStatus(ttsStatus, "Select a voice.", error: true)
            return
        }
        let voiceId = voices[vIndex].id
        let model = modelPopup.titleOfSelectedItem ?? "sonic-3.6"
        let lIndex = max(0, ttsLanguagePopup.indexOfSelectedItem)
        let langCode = languages[lIndex].code
        let rIndex = max(0, sampleRatePopup.indexOfSelectedItem)
        let rate = sampleRates[rIndex].value

        lastVoiceName = voices[vIndex].name
        lastRateTitle = sampleRates[rIndex].title
        let snippet = String(text.prefix(70))

        var gen: [String: Any] = [
            "speed": (speedSlider.doubleValue * 100).rounded() / 100,
            "volume": (volumeSlider.doubleValue * 100).rounded() / 100
        ]
        if emotionPopup.indexOfSelectedItem > 0, let e = emotionPopup.titleOfSelectedItem {
            gen["emotion"] = e
        }

        var payload: [String: Any] = [
            "model_id": model,
            "transcript": text,
            "voice": ["mode": "id", "id": voiceId],
            "language": langCode,
            "output_format": ["container": "wav", "encoding": "pcm_s16le", "sample_rate": rate],
            "generation_config": gen
        ]
        let pron = pronField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if !pron.isEmpty {
            payload["pronunciation_dict_id"] = pron
        }

        guard let body = try? JSONSerialization.data(withJSONObject: payload) else {
            setStatus(ttsStatus, "Could not build the request.", error: true)
            return
        }
        guard let url = URL(string: "https://api.cartesia.ai/tts/bytes") else { return }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 180
        req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        req.setValue(apiVersion, forHTTPHeaderField: "Cartesia-Version")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = body

        setEnabled(generateButton, false)
        styleButton(generateButton, title: "Generating...", kind: .green)
        setStatus(ttsStatus, "")

        URLSession.shared.dataTask(with: req) { [weak self] data, response, error in
            DispatchQueue.main.async {
                guard let self = self else { return }
                setEnabled(self.generateButton, true)
                styleButton(self.generateButton, title: "Generate", kind: .green)
                if let error = error {
                    self.setStatus(self.ttsStatus, "Network error: \(error.localizedDescription)", error: true)
                    return
                }
                let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                guard status == 200, let data = data, !data.isEmpty else {
                    self.setStatus(self.ttsStatus, self.errorText(data, status), error: true)
                    return
                }
                self.lastAudio = data
                self.playerTitle.stringValue = snippet
                self.setStatus(self.ttsStatus, "Done.")
                self.playAudio(data)
            }
        }.resume()
    }

    func playAudio(_ data: Data) {
        player?.stop()
        do {
            let p = try AVAudioPlayer(data: data)
            p.prepareToPlay()
            p.play()
            player = p
            playShowsPause = true
            styleButton(playButton, title: "Pause", kind: .green)
        } catch {
            setStatus(ttsStatus, "Could not play audio: \(error.localizedDescription)", error: true)
        }
    }

    @objc func playPauseTapped() {
        guard let p = player else {
            setStatus(ttsStatus, "Nothing to play yet. Click Generate first.", error: true)
            return
        }
        if p.isPlaying {
            p.pause()
        } else {
            p.play()
        }
    }

    @objc func saveTapped() {
        guard let data = lastAudio else {
            setStatus(ttsStatus, "Nothing to download yet. Click Generate first.", error: true)
            return
        }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "speech.wav"
        panel.begin { [weak self] response in
            guard let self = self else { return }
            guard response == .OK, let url = panel.url else { return }
            do {
                try data.write(to: url)
                self.setStatus(self.ttsStatus, "Saved: \(url.path)")
            } catch {
                self.setStatus(self.ttsStatus, "Could not save: \(error.localizedDescription)", error: true)
            }
        }
    }

    func updateUI() {
        if let p = player, p.duration > 0 {
            progress.doubleValue = min(1.0, p.currentTime / p.duration)
            let playing = p.isPlaying
            if playing != playShowsPause {
                playShowsPause = playing
                styleButton(playButton, title: playing ? "Pause" : "Play", kind: .green)
            }
            playerSub.stringValue = "\(lastVoiceName) - \(lastRateTitle)   \(fmtTime(p.currentTime)) / \(fmtTime(p.duration))"
        }
        if previewActive, let pp = previewPlayer, !pp.isPlaying {
            previewActive = false
            styleButton(previewButton, title: "Play", kind: .dark)
        }
    }

    // MARK: Instant Clone page

    func buildClonePage() -> NSView {
        let page = NSView()
        page.translatesAutoresizingMaskIntoConstraints = false
        let header = makeHeader("Instant Clone")
        page.addSubview(header)

        let column = NSView()
        column.translatesAutoresizingMaskIntoConstraints = false
        page.addSubview(column)

        stepLabel = makeText("STEP 1 OF 3", size: 12, weight: .medium, color: colTextDim)
        stepTitle = makeText("Add audio", size: 24, weight: .medium)
        column.addSubview(stepLabel)
        column.addSubview(stepTitle)

        let s1 = buildStep1()
        let s2 = buildStep2()
        let s3 = buildStep3()
        steps = [s1, s2, s3]

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: page.topAnchor),
            header.leadingAnchor.constraint(equalTo: page.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: page.trailingAnchor),
            column.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 32),
            column.centerXAnchor.constraint(equalTo: page.centerXAnchor),
            column.widthAnchor.constraint(equalToConstant: 560),
            column.bottomAnchor.constraint(equalTo: page.bottomAnchor, constant: -24),
            stepLabel.leadingAnchor.constraint(equalTo: column.leadingAnchor),
            stepLabel.topAnchor.constraint(equalTo: column.topAnchor),
            stepTitle.leadingAnchor.constraint(equalTo: column.leadingAnchor),
            stepTitle.topAnchor.constraint(equalTo: stepLabel.bottomAnchor, constant: 6)
        ])

        for s in steps {
            s.translatesAutoresizingMaskIntoConstraints = false
            column.addSubview(s)
            NSLayoutConstraint.activate([
                s.topAnchor.constraint(equalTo: stepTitle.bottomAnchor, constant: 14),
                s.leadingAnchor.constraint(equalTo: column.leadingAnchor),
                s.trailingAnchor.constraint(equalTo: column.trailingAnchor)
            ])
        }
        showStep(0)
        return page
    }

    func buildStep1() -> NSView {
        let v = NSView()
        let sub = makeWrap("Upload or record 10 to 60 seconds of one person speaking in a quiet room.", size: 14, color: colTextDim)

        let drop = DropBox(fill: colPanel, border: colBorder, radius: 12)
        drop.onDrop = { [weak self] url in
            guard let self = self else { return }
            self.setClip(url)
        }
        drop.translatesAutoresizingMaskIntoConstraints = false
        drop.heightAnchor.constraint(equalToConstant: 280).isActive = true

        let dropTitle = makeText("Drop audio here", size: 17, weight: .semibold)
        let dropSub = makeText("FLAC, M4A, MP3, OGG, WAV or WEBM, up to 16 MB", size: 12, color: colTextDim)
        uploadButton = makeButton("Upload file", .green, self, #selector(chooseClipTapped))
        recordButton = makeButton("Record", .dark, self, #selector(recordTapped))
        let btns = NSStackView(views: [uploadButton, recordButton])
        btns.orientation = .horizontal
        btns.spacing = 10
        let inner = NSStackView(views: [dropTitle, dropSub, btns])
        inner.orientation = .vertical
        inner.alignment = .centerX
        inner.spacing = 10
        inner.translatesAutoresizingMaskIntoConstraints = false
        drop.addSubview(inner)
        inner.centerXAnchor.constraint(equalTo: drop.centerXAnchor).isActive = true
        inner.centerYAnchor.constraint(equalTo: drop.centerYAnchor).isActive = true

        step1Status = makeWrap("", size: 13, color: colTextDim)

        let stack = NSStackView(views: [sub, drop, step1Status])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 16
        pinEdges(stack, v)
        fillWidth([sub, drop, step1Status], stack)
        return v
    }

    func buildStep2() -> NSView {
        let v = NSView()
        let sub = makeWrap("Listen back and check that the clip sounds right.", size: 14, color: colTextDim)

        let box = BoxView(fill: colPanel, border: colBorder, radius: 12)
        box.translatesAutoresizingMaskIntoConstraints = false
        box.heightAnchor.constraint(equalToConstant: 84).isActive = true
        previewButton = makeButton("Play", .dark, self, #selector(previewTapped))
        clipNameLabel = makeText("", size: 14, weight: .semibold)
        clipNameLabel.lineBreakMode = .byTruncatingMiddle
        clipNameLabel.setContentCompressionResistancePriority(NSLayoutConstraint.Priority(1), for: .horizontal)
        clipInfoLabel = makeText("", size: 12, color: colTextDim)
        box.addSubview(previewButton)
        box.addSubview(clipNameLabel)
        box.addSubview(clipInfoLabel)
        NSLayoutConstraint.activate([
            previewButton.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 16),
            previewButton.centerYAnchor.constraint(equalTo: box.centerYAnchor),
            clipNameLabel.leadingAnchor.constraint(equalTo: previewButton.trailingAnchor, constant: 16),
            clipNameLabel.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -16),
            clipNameLabel.topAnchor.constraint(equalTo: box.topAnchor, constant: 24),
            clipInfoLabel.leadingAnchor.constraint(equalTo: clipNameLabel.leadingAnchor),
            clipInfoLabel.topAnchor.constraint(equalTo: clipNameLabel.bottomAnchor, constant: 4)
        ])

        step2Status = makeWrap("", size: 13, color: colTextDim)
        replaceButton = makeButton("Replace audio", .dark, self, #selector(replaceTapped))
        nextButton = makeButton("Next", .green, self, #selector(nextTapped))
        let btnRow = NSStackView(views: [replaceButton, makeSpacer(), nextButton])
        btnRow.orientation = .horizontal
        btnRow.alignment = .centerY
        btnRow.distribution = .fill
        btnRow.spacing = 10

        let stack = NSStackView(views: [sub, box, step2Status, btnRow])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 16
        pinEdges(stack, v)
        fillWidth([sub, box, step2Status, btnRow], stack)
        return v
    }

    func buildStep3() -> NSView {
        let v = NSView()
        cloneNameField.placeholderString = "Voice name"
        cloneDescField.placeholderString = "Notes about the voice (optional)"
        cloneLanguagePopup.target = self
        cloneLanguagePopup.action = #selector(cloneLanguageChanged)
        refreshAccentPopup()

        audioSummary = makeWrap("", size: 12, color: colTextDim)
        let consentNote = makeWrap("and will not use anything generated for illegal or harmful purposes.", size: 12, color: colTextDim)

        backButton3 = makeButton("Back", .dark, self, #selector(backTapped))
        cloneButton = makeButton("Clone voice", .green, self, #selector(cloneTapped))
        let btnRow = NSStackView(views: [backButton3, makeSpacer(), cloneButton])
        btnRow.orientation = .horizontal
        btnRow.alignment = .centerY
        btnRow.distribution = .fill
        btnRow.spacing = 10

        cloneStatus = makeWrap("", size: 13, color: colTextDim)
        tryButton = makeButton("Try in Text-to-Speech", .green, self, #selector(tryTapped))
        tryButton.isHidden = true

        let nameT = makeMono("Name")
        let descT = makeMono("Description")
        let langT = makeMono("Language")
        let accT = makeMono("Accent")

        let stack = NSStackView(views: [
            nameT, cloneNameField,
            descT, cloneDescField,
            langT, cloneLanguagePopup,
            accT, cloneAccentPopup,
            audioSummary, consentCheckbox, consentNote,
            btnRow, cloneStatus, tryButton
        ])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        for l in [nameT, descT, langT, accT] {
            stack.setCustomSpacing(4, after: l)
        }
        stack.setCustomSpacing(2, after: consentCheckbox)
        pinEdges(stack, v)
        fillWidth([cloneNameField, cloneDescField, cloneLanguagePopup, cloneAccentPopup, audioSummary, consentNote, btnRow, cloneStatus], stack)
        return v
    }

    func showStep(_ i: Int) {
        currentStep = i
        for (idx, s) in steps.enumerated() {
            s.isHidden = (idx != i)
        }
        stepLabel.stringValue = "STEP \(i + 1) OF 3"
        let titles = ["Add audio", "Check your clip", "Name your voice"]
        stepTitle.stringValue = titles[i]
        if i == 0 {
            tryButton.isHidden = true
            cloneStatus.stringValue = ""
        }
    }

    @objc func replaceTapped() {
        stopPreview()
        showStep(0)
    }

    @objc func nextTapped() {
        stopPreview()
        showStep(2)
    }

    @objc func backTapped() {
        showStep(1)
    }

    @objc func tryTapped() {
        showPage(0)
    }

    func refreshAccentPopup() {
        cloneAccentPopup.removeAllItems()
        cloneAccentPopup.menu?.addItem(NSMenuItem(title: "(none)", action: nil, keyEquivalent: ""))
        let lIndex = max(0, cloneLanguagePopup.indexOfSelectedItem)
        let code = languages[lIndex].code
        currentAccentIds = accentMap[code] ?? []
        for id in currentAccentIds {
            cloneAccentPopup.menu?.addItem(NSMenuItem(title: prettyAccent(id), action: nil, keyEquivalent: ""))
        }
        cloneAccentPopup.selectItem(at: 0)
    }

    @objc func cloneLanguageChanged() {
        refreshAccentPopup()
    }

    @objc func chooseClipTapped() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.begin { [weak self] response in
            guard let self = self else { return }
            guard response == .OK, let url = panel.url else { return }
            self.setClip(url)
        }
    }

    func setClip(_ url: URL) {
        let ext = url.pathExtension.lowercased()
        if !allowedClipExtensions.contains(ext) {
            setStatus(step1Status, "Unsupported file type. Use FLAC, M4A, MP3, OGG, WAV or WEBM.", error: true)
            return
        }
        let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
        let size = (attrs?[.size] as? NSNumber)?.intValue ?? 0
        if size > 16 * 1024 * 1024 {
            setStatus(step1Status, "File is larger than 16 MB.", error: true)
            return
        }
        clipURL = url
        var durText = "--:--"
        if let p = try? AVAudioPlayer(contentsOf: url) {
            durText = fmtTime(p.duration)
        }
        let mb = Double(size) / 1048576.0
        clipNameLabel.stringValue = url.lastPathComponent
        clipInfoLabel.stringValue = "Duration " + durText + "   Size " + String(format: "%.1f", mb) + " MB"
        audioSummary.stringValue = "Audio: " + url.lastPathComponent + " (" + durText + ")"
        setStatus(step1Status, "")
        setStatus(step2Status, "")
        stopPreview()
        showStep(1)
    }

    // Preview

    @objc func previewTapped() {
        if previewActive, let pp = previewPlayer, pp.isPlaying {
            stopPreview()
            return
        }
        guard let url = clipURL else { return }
        do {
            let p = try AVAudioPlayer(contentsOf: url)
            p.prepareToPlay()
            p.play()
            previewPlayer = p
            previewActive = true
            styleButton(previewButton, title: "Stop", kind: .dark)
        } catch {
            setStatus(step2Status, "This file type cannot be previewed here, but it can still be cloned.", error: false)
        }
    }

    func stopPreview() {
        previewPlayer?.stop()
        previewActive = false
        if previewButton != nil {
            styleButton(previewButton, title: "Play", kind: .dark)
        }
    }

    // Recording

    @objc func recordTapped() {
        if isRecording {
            finishRecording()
            return
        }
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            startRecording()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .audio) { granted in
                DispatchQueue.main.async {
                    if granted {
                        self.startRecording()
                    } else {
                        self.setStatus(self.step1Status, "Microphone access was denied.", error: true)
                    }
                }
            }
        default:
            setStatus(step1Status, "Microphone access is off. Turn it on in System Settings > Privacy & Security > Microphone, then quit and reopen the app.", error: true)
        }
    }

    func startRecording() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("voice-recording.wav")
        try? FileManager.default.removeItem(at: url)
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatLinearPCM),
            AVSampleRateKey: 44100.0,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false
        ]
        do {
            let r = try AVAudioRecorder(url: url, settings: settings)
            r.delegate = self
            if r.record(forDuration: 60) {
                recorder = r
                isRecording = true
                styleButton(recordButton, title: "Stop recording", kind: .dark)
                setStatus(step1Status, "Recording... speak for 10 to 60 seconds, then click Stop recording.")
            } else {
                setStatus(step1Status, "Could not start recording.", error: true)
            }
        } catch {
            setStatus(step1Status, "Could not start recording: \(error.localizedDescription)", error: true)
        }
    }

    func finishRecording() {
        if !isRecording { return }
        isRecording = false
        recorder?.stop()
        styleButton(recordButton, title: "Record", kind: .dark)
        if let url = recorder?.url, FileManager.default.fileExists(atPath: url.path) {
            setClip(url)
        }
    }

    func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        DispatchQueue.main.async {
            self.finishRecording()
        }
    }

    // Cloning

    @objc func cloneTapped() {
        let key = currentKey()
        if key.isEmpty {
            setStatus(cloneStatus, "Enter your Cartesia API key in the sidebar first.", error: true)
            return
        }
        guard let clip = clipURL else {
            setStatus(cloneStatus, "Add an audio clip first.", error: true)
            return
        }
        let name = cloneNameField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty {
            setStatus(cloneStatus, "Enter a name for the voice.", error: true)
            return
        }
        if consentCheckbox.state != .on {
            setStatus(cloneStatus, "Please tick the consent box first.", error: true)
            return
        }
        guard let fileData = try? Data(contentsOf: clip) else {
            setStatus(cloneStatus, "Could not read the audio file.", error: true)
            return
        }

        let lIndex = max(0, cloneLanguagePopup.indexOfSelectedItem)
        var fields: [(String, String)] = [
            ("name", name),
            ("language", languages[lIndex].code),
            ("access", "private")
        ]
        let desc = cloneDescField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if !desc.isEmpty {
            fields.append(("description", desc))
        }
        let aIndex = cloneAccentPopup.indexOfSelectedItem
        if aIndex > 0 && aIndex - 1 < currentAccentIds.count {
            fields.append(("accent", currentAccentIds[aIndex - 1]))
        }

        let boundary = "Boundary-" + UUID().uuidString
        var body = Data()
        for (k, v) in fields {
            body.appendString("--\(boundary)\r\n")
            body.appendString("Content-Disposition: form-data; name=\"\(k)\"\r\n\r\n")
            body.appendString("\(v)\r\n")
        }
        body.appendString("--\(boundary)\r\n")
        body.appendString("Content-Disposition: form-data; name=\"clip\"; filename=\"\(clip.lastPathComponent)\"\r\n")
        body.appendString("Content-Type: \(mimeType(forExtension: clip.pathExtension))\r\n\r\n")
        body.append(fileData)
        body.appendString("\r\n--\(boundary)--\r\n")

        guard let url = URL(string: "https://api.cartesia.ai/voices/clone") else { return }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 180
        req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        req.setValue(apiVersion, forHTTPHeaderField: "Cartesia-Version")
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        req.httpBody = body

        setEnabled(cloneButton, false)
        setStatus(cloneStatus, "Cloning voice... this can take a few seconds.")

        URLSession.shared.dataTask(with: req) { [weak self] data, response, error in
            DispatchQueue.main.async {
                guard let self = self else { return }
                setEnabled(self.cloneButton, true)
                if let error = error {
                    self.setStatus(self.cloneStatus, "Network error: \(error.localizedDescription)", error: true)
                    return
                }
                let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                guard status == 200, let data = data else {
                    self.setStatus(self.cloneStatus, self.errorText(data, status), error: true)
                    return
                }
                guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let newId = obj["id"] as? String else {
                    self.setStatus(self.cloneStatus, "Unexpected response from Cartesia.", error: true)
                    return
                }
                var list = Store.clonedVoices
                list.append(VoiceItem(name: name, id: newId))
                Store.clonedVoices = list
                self.refreshVoicePopup(selectLast: true)
                self.setStatus(self.cloneStatus, "Voice cloned and saved: \(name) (ID: \(newId)).")
                self.tryButton.isHidden = false
            }
        }.resume()
    }
}

// MARK: - Start

let application = NSApplication.shared
let appController = AppController()
application.delegate = appController
application.setActivationPolicy(.regular)
application.run()
