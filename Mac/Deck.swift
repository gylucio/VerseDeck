import AVFoundation
import SwiftUI
import UniformTypeIdentifiers

struct LyricLine {
  let time: Double
  let text: String

  static func load(_ path: String) -> [LyricLine] {
    guard let lrc = try? String(contentsOfFile: path, encoding: .utf8) else { return [] }
    return lrc.split(whereSeparator: \.isNewline).compactMap { row -> LyricLine? in
      guard let start = row.firstIndex(of: "["), let end = row[start...].firstIndex(of: "]") else { return nil }
      let stamp = row[row.index(after: start)..<end].split(separator: ":")
      let text = row[row.index(after: end)...].trimmingCharacters(in: .whitespaces)
      guard stamp.count == 2, let minutes = Int(stamp[0]), minutes >= 0,
        let seconds = Double(stamp[1]), (0..<60).contains(seconds), !text.isEmpty else { return nil }
      return LyricLine(time: Double(minutes) * 60 + seconds, text: text)
    }.sorted { $0.time < $1.time }
  }
}

struct RollingLyrics: View {
  let lines: [LyricLine]
  let current: Int?
  let jump: (Double) -> Void
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    ScrollViewReader { proxy in
      ScrollView(.vertical, showsIndicators: false) {
        VStack(spacing: 0) {
          ForEach(lines.indices, id: \.self) { i in
            let active = i == current
            Button { jump(lines[i].time) } label: {
              Text(lines[i].text)
                .font(.system(size: 18, weight: active ? .bold : .medium))
                .foregroundStyle(active ? lime : Color.white.opacity(0.65))
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                .scaleEffect(active ? 1.10 : 1)
                .padding(.horizontal, 44).padding(.vertical, 9)
                .frame(maxWidth: .infinity, minHeight: 42).contentShape(Rectangle())
            }.buttonStyle(.plain).id(i)
              .help("从 " + clock(Int(lines[i].time)) + " 播放")
          }
        }.padding(.vertical, 88)
      }
      .onChange(of: current, initial: true) { _, new in
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.28)) {
          proxy.scrollTo(new ?? 0, anchor: .center)
        }
      }
    }
    .frame(height: 210)
    .mask(LinearGradient(colors: [.clear, .black, .black, .black, .clear],
                         startPoint: .top, endPoint: .bottom))
    .background(lime.opacity(0.035), in: RoundedRectangle(cornerRadius: 14))
  }
}

struct Transport: View {
  let path: String
  let title: String
  var lyricPath: String? = nil
  @State private var lines = [LyricLine]()
  @State private var playbackID = UUID()
  @State private var seeking = false
  @State private var player: AVAudioPlayer?
  @State private var playing = false
  @State private var position = 0.0
  @State private var failed = false
  let tick = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()
  private func play(from start: Double) {
    if player == nil { player = try? AVAudioPlayer(contentsOf: file(path)) }
    guard let a = player else { failed = true; return }
    NotificationCenter.default.post(name: Notification.Name("VerseDeckPlayback"), object: playbackID)
    position = start >= a.duration ? 0 : max(0, start)
    a.currentTime = position
    failed = !a.play()
    playing = a.isPlaying
  }
  var body: some View {
    VStack(spacing: 10) {
      if lyricPath != nil {
        if lines.isEmpty {
          Text(ui("暂无同步歌词，可在「歌词与导出」重新打包。")).foregroundStyle(.secondary)
        } else {
          RollingLyrics(lines: lines, current: lines.lastIndex { $0.time <= position }, jump: play)
        }
      }
      controls
    }
  }
  private var controls: some View {
    HStack(spacing: 14) {
      Button {
        if playing, let a = player {
          a.pause()
          position = a.currentTime
          playing = false
        } else {
          play(from: position)
        }
      } label: {
        Image(systemName: playing ? "pause.fill" : "play.fill").frame(width: 34, height: 34)
          .background(lime, in: Circle()).foregroundColor(.black).contentShape(Rectangle())
          .accessibilityLabel(playing ? "暂停" : "播放")
      }.buttonStyle(.plain)
      Text(ui(failed ? "播放失败" : title)).bold().frame(width: 105, alignment: .leading)
      Slider(
        value: $position, in: 0...max(player?.duration ?? 0, 1),
        onEditingChanged: { dragging in
          seeking = dragging
          if !dragging { player?.currentTime = position }
        }
      ).disabled(player == nil)
      Text(clock(Int(position)) + " / " + clock(Int(player?.duration ?? 0))).monospacedDigit()
        .foregroundStyle(.secondary)
    }.padding(14).background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 13))
      .onAppear {
        player = try? AVAudioPlayer(contentsOf: file(path))
        if let lyricPath { lines = LyricLine.load(lyricPath) }
      }
      .onReceive(NotificationCenter.default.publisher(for: Notification.Name("VerseDeckPlayback")))
    { note in
      guard note.object as? UUID != playbackID else { return }
      if playing {
        player?.pause()
        position = player?.currentTime ?? position
        playing = false
      }
      if note.object as? String == path, let start = note.userInfo?["start"] as? Double,
        let a = player
      {
        position = max(0, start - 0.6)
        a.currentTime = position
        playing = a.play()
        failed = !playing
      }
    }
      .onReceive(tick) { _ in
        if playing, !seeking, let a = player {
          playing = a.isPlaying
          position = playing ? a.currentTime : 0
        }
      }.onDisappear {
        player?.stop()
        playing = false
      }
  }
}

struct Match: Decodable {
  struct Issue: Decodable {
    let line: Int
    let time: Double
    let reason: String
  }
  var issues: [Issue]?
  let times: [Double]
  let ratio: Double
  var estimated: Bool?
  var lineMatch: [Double?]?
}
struct Deck: View {
  @StateObject var s = Studio()
  @AppStorage("englishUI") private var english = false
  @State var showRequests = false
  @State var keys = false
  @State var writing = Writing.plan
  private enum LyricTool: String {
    case rhyme = "韵脚与重复句 · 本机检查"
    case cloud = "可选工具 · 云端构思与审核"
  }
  @State private var lyricTool: LyricTool?
  private func toolButton(_ tool: LyricTool) -> some View {
    Button {
      lyricTool = lyricTool == tool ? nil : tool
    } label: {
      HStack {
        Image(systemName: lyricTool == tool ? "chevron.down" : "chevron.right")
          .frame(width: 14)
        Text(ui(tool.rawValue)).bold()
        Spacer()
      }.padding(10).background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 9))
        .contentShape(Rectangle())
    }.buttonStyle(.plain).foregroundStyle(lyricTool == tool ? lime : .white).id(tool)
  }
  @State private var showDraft: Bool?
  @State private var revision = ""
  @State private var generating = false
  @AppStorage("offlineLyrics") private var offlineLyrics = true
  @AppStorage("fastDeepSeek") var fastDeepSeek = false
  @AppStorage("planProvider") var planner = Provider.deep
  @AppStorage("draftProvider") var writer = Provider.deep
  @AppStorage("reviewProvider") var reviewer = Provider.deep
  @State private var setup = !ready("core")
  @State var compare = false
  @State private var repairStart = 0.0
  @State private var repairEnd = 12.0
  @State private var repairNote = ""
  @State private var library: [AlbumTrack] = []
  @AppStorage("artistProfile") private var artistProfile = Data()
  @State var versionsCount = 1
  @AppStorage("musicEngine") var musicEngine = MusicEngine.mureka
  @State var confirmMusic = false
  var service: Binding<Provider> {
    switch writing {
    case .plan: return $planner
    case .draft: return $writer
    case .review: return $reviewer
    }
  }
  var i: Int { s.p.stage }
  var position: Int { order.firstIndex(of: i) ?? 0 }
  var direction: Binding<Direction> { Binding(get: { s.p.design }, set: { s.p.direction = $0 }) }
  var languages: some View { LanguagePanel(d: direction, english: p.english, sections: p.sections) }

  var p: Song { s.p }
  var locked: Bool { s.busy || s.recording }
  func edit<T>(_ key: WritableKeyPath<Song, T>, _ step: Int = 8) -> Binding<T> {
    Binding(
      get: { s.p[keyPath: key] },
      set: { v in
        var q = s.p
        q[keyPath: key] = v
        if step < 8 { q.clear(step) }
        s.p = q
        s.info = ""
      })
  }
  func go(_ n: Int) {
    s.p.stage = n
    s.info = ""
  }
  func hint(_ text: String) -> some View {
    Text(text).foregroundStyle(.secondary).lineSpacing(5).fixedSize(
      horizontal: false, vertical: true)
  }
  func field(_ placeholder: String, _ value: Binding<String>) -> some View {
    TextField(placeholder, text: value).textFieldStyle(.plain).font(.system(size: 16)).padding(13)
      .background(.white.opacity(0.065), in: RoundedRectangle(cornerRadius: 10))
  }
  func editor(_ value: Binding<String>, _ h: CGFloat) -> some View {
    TextEditor(text: value).font(.system(size: 16)).lineSpacing(6).scrollContentBackground(.hidden)
      .padding(14).frame(height: h).background(
        .white.opacity(0.055), in: RoundedRectangle(cornerRadius: 14))
  }
  @ViewBuilder func audio(_ path: String, _ title: String) -> some View {
    if !path.isEmpty { Transport(path: path, title: ui(title)).id(path) }
  }
  func next(_ step: Int) -> some View {
    Button {
      go(step)
    } label: {
      Label(ui("下一步 · ") + ui(steps[step]), systemImage: "arrow.right").padding(6)
    }.controlSize(.large)
  }
  var preferences: some View {
    let apply = p.takes[6].isEmpty && p.artist == Song.defaultArtist
    return Keys(apply: apply, currentArtist: p.artist) { name in
      s.snapshot()
      edit(\.artist, 6).wrappedValue = name
    }.preferredColorScheme(.dark).tint(lime)
  }
  var sidebar: some View {
    VStack(alignment: .leading, spacing: 9) {
      HStack {
        Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 52, height: 52)
        VStack(alignment: .leading, spacing: 1) {
          Text("VerseDeck").font(.system(size: 22, weight: .bold, design: .rounded))
          Text("AI MUSIC STUDIO").font(.caption2.bold()).tracking(2).foregroundStyle(lime)
        }
      }.padding(.bottom, 18)
      Button {
        s.snapshot()
        s.p = Song.preferred
        s.info = "已新建作品"
      } label: {
        Label(ui("新建作品"), systemImage: "plus").frame(maxWidth: .infinity).padding(7)
      }.controlSize(.large)
      LanguageSwitch()
      Button(ui("环境与模型 · Setup")) { setup = true }.buttonStyle(.plain).foregroundStyle(lime).padding(8)
      Divider().padding(.vertical, 2)
      ForEach(order, id: \.self) { n in
        Button {
          go(n)
        } label: {
          HStack(spacing: 12) {
            Image(systemName: icons[n]).frame(width: 20)
            Text(ui(steps[n])).fontWeight(.medium)
            Spacer()
            if (n < 8 && !p.takes[n].isEmpty) || (n == 7 && !p.takes[6].isEmpty) {
              Image(systemName: "checkmark.circle.fill")
            } else {
              Text(String(format: "%02d", (order.firstIndex(of: n) ?? 0) + 1)).font(
                .caption.monospaced())
            }
          }.padding(.horizontal, 12).padding(.vertical, 8).foregroundStyle(
            i == n ? .black : .white.opacity(0.8)
          )
          .background(i == n ? lime : .clear, in: RoundedRectangle(cornerRadius: 10))
          .contentShape(Rectangle())
        }.buttonStyle(.plain)
      }
      Spacer()
      Button {
        keys = true
      } label: {
        Label(ui("设置 · 艺名与模型"), systemImage: "gearshape")
      }.buttonStyle(.plain).foregroundStyle(lime)
      Label(ui("本机自动保存"), systemImage: "internaldrive").font(.caption).foregroundStyle(.secondary)
    }.padding(18).frame(width: 224).background(.white.opacity(0.036)).disabled(locked)
  }
  @ViewBuilder var source: some View {
    HStack {
      Button {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.plainText, .json, .commaSeparatedText, UTType(filenameExtension: "md") ?? .plainText]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try s.importChat(url) } catch { s.error = error.localizedDescription }
      } label: { Label(ui("导入聊天记录"), systemImage: "square.and.arrow.down") }
      Text("TXT / CSV / JSON / Markdown").font(.caption).foregroundStyle(.secondary)
      Spacer()
      Button(ui("添加虚构聊天")) {
        do { try s.importChat(root.appendingPathComponent("story.txt")) }
        catch { s.error = error.localizedDescription }
      }
    }
    if let chat = p.chat, !chat.isEmpty {
      DisclosureGroup(ui("聊天记录 · ")+String(chat.count)+(englishUI ? " characters · review or redact" : " 字 · 点击查看或脱敏")) {
        editor(Binding(get: { p.chat ?? "" }, set: { s.p.chat = $0 }), 125)
        Button(ui("移除聊天记录")) { s.snapshot(); s.p.chat = nil }
      }
    }
    Text(ui("作品名称")).bold()
    field(ui("歌名"), edit(\.title, 6))
    Text(ui("想写一首什么歌？")).bold()
    hint(ui("例如，把屋顶种花的聊天写成轻松说唱，让向日葵在副歌里抢拍。"))
    editor(edit(\.story), 126)
    requestChoices
    extraMaterial
    hint(ui("不选时由 AI 根据素材决定写法。选「事件锐评」可粘贴评论。请提供事件细节并去掉隐私信息，不会自动联网搜集。"))
  }
  @ViewBuilder var requestChoices: some View {
    HStack {
      Text(ui("创作要求 · 可多选")).bold()
      Button { showRequests.toggle() } label: {
        HStack {
          Text(p.chosen.isEmpty ? ui("让 AI 自选") : ui("已选") + " " + String(p.chosen.count))
          Spacer()
          Image(systemName: "chevron.down")
        }.frame(width: 138)
      }.popover(isPresented: $showRequests, arrowEdge: .bottom) {
        VStack(alignment: .leading, spacing: 10) {
          ForEach(Song.requests, id: \.self) { key in
            Toggle(ui(key), isOn: Binding(get: { p.chosen.contains(key) }, set: { on in
              if key == "事件锐评" { s.p.commentary = on; return }
              var values = p.requests ?? []
              if on { values.insert(key) } else { values.remove(key) }
              s.p.requests = values
            }))
          }
          Divider()
          Button(ui("清空选择")) { s.p.requests = nil; s.p.commentary = false }
          Button(ui("完成")) { showRequests = false }.keyboardShortcut(.defaultAction)
        }.padding(16)
      }
    }
    if !p.chosen.isEmpty { Text(p.chosen.joined(separator: " · ")).foregroundStyle(lime) }
  }
  @ViewBuilder var extraMaterial: some View {
    if !p.brief.isEmpty {
      DisclosureGroup(ui("旧版补充要求 · 仍会用于写词")) {
        editor(edit(\.brief), 75)
      }
    }
    if p.commentary == true {
      Text(ui("网友评论 · 可选，每行一条")).bold()
      editor(Binding(get: { p.comments ?? "" }, set: { s.p.comments = $0 }), 100)
    }
  }
  @ViewBuilder var writingTools: some View {
    Picker(ui("可选工具"), selection: $writing) {
      Text(ui("构思")).tag(Writing.plan)
      Text(ui("审核")).tag(Writing.review)
    }.pickerStyle(.segmented)
    HStack {
      Picker(ui("模型"), selection: service) {
        Text("GPT-6.3 Astra").tag(Provider.gpt)
        Text("DeepSeek V4 Pro").tag(Provider.deep)
        Text("DeepSeek Flash").tag(Provider.flash)
      }.frame(width: 202)
      Button(service.wrappedValue.rawValue + " · " + writing.rawValue) {
        let role = writing
        let provider = service.wrappedValue
        Task { await s.cloud(role, provider) }
      }.controlSize(.large).disabled(
        writing == .review ? p.lyrics.isEmpty : p.material.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && (p.outline ?? "").isEmpty)
      Spacer()
      Button(ui("全用 DeepSeek")) {
        planner = .deep
        writer = .deep
        reviewer = .deep
      }
      Button(ui("模型与密钥")) { keys = true }
    }
    if service.wrappedValue != .gpt { Toggle(ui("DeepSeek 快速模式（关闭深度思考）"), isOn: $fastDeepSeek) }
    hint(ui("点击模型按钮将把素材、要求及相关文本发给 ") + service.wrappedValue.model + "，按 API 计费。录音保留在本机。")
    if p.commentary == true {
      hint(ui("事件锐评 · 已选 ") + String(p.reactions.count) + " 条评论随素材发送。先在构思中删掉不想用的梗，再写词。")
    }
    if writing == .plan {
      Text(p.commentary == true ? "梗、韵脚与提纲 · 可编辑" : "创作提纲 · 可编辑").bold()
      editor(Binding(get: { p.outline ?? "" }, set: { s.p.outline = $0 }), 150)
    }
    if writing == .review {
      Text(ui("审核建议 · 可手动修改歌词")).bold()
      Text(p.review ?? "审核将检查叙事、押韵、节奏和素材依据。").textSelection(.enabled).lineSpacing(5)
    }
  }
  var hasLyrics: Bool { !LineReview.lines(p.lyrics).isEmpty }
  var viewingDraft: Bool { showDraft ?? hasLyrics }
  var modelChoice: some View {
    HStack {
      Picker(ui("写词模型"), selection: Binding(
        get: { offlineLyrics ? "local" : writer.rawValue },
        set: { name in
          offlineLyrics = name == "local"
          if let provider = Provider(rawValue: name) { writer = provider }
        })) {
        Text(ui("本地 Qwen · 免费")).tag("local")
        Text("DeepSeek Pro").tag(Provider.deep.rawValue)
        Text("DeepSeek Flash").tag(Provider.flash.rawValue)
        Text("GPT").tag(Provider.gpt.rawValue)
      }.frame(width: 230)
      if !offlineLyrics {
        Text(ui("发送素材和当前改稿内容，按 API 计费")).font(.caption).foregroundStyle(.orange)
        Button(ui("设置")) { keys = true }
      }
    }
  }
  func generateLyrics(_ changes: String = "") {
    guard !s.busy else { return }
    generating = true
    if offlineLyrics {
      s.run(revision: changes)
      if !s.busy { generating = false }
    } else {
      let provider = writer
      Task { await s.cloud(.draft, provider, revision: changes) }
    }
  }
  @ViewBuilder var lyricInput: some View {
    requestChoices
    settings
    DisclosureGroup(ui("更多偏好 · 语言、押韵、结构与唱法")) {
      languages
      PenPanel(d: direction)
      Picker(ui("歌曲结构"), selection: direction.form) {
        ForEach(Direction.forms.indices, id: \.self) { j in Text(ui(Direction.forms[j])).tag(j) }
      }
      deliveryPanel
    }
    HStack {
      Text(ui("创作素材")).bold()
      if let chat = p.chat, !chat.isEmpty { Text(ui("聊天记录 · ") + String(chat.count)).foregroundStyle(lime) }
      Spacer()
      Button(ui("导入或管理素材")) { go(0) }
    }
    editor(edit(\.story), 106).overlay(alignment: .topLeading) {
      if p.story.isEmpty {
        Text(ui("写下主题、故事或创作想法，已导入的聊天会一起使用")).foregroundStyle(.secondary)
          .padding(18).allowsHitTesting(false)
      }
    }
    extraMaterial
    HStack {
      modelChoice
      Spacer()
      Button { generateLyrics() } label: {
        Text(ui(hasLyrics ? "重新生成" : "开始生成")).bold().padding(.horizontal, 16).padding(.vertical, 9)
          .foregroundStyle(.black).background(lime, in: Capsule())
      }.buttonStyle(.plain)
        .disabled(p.material.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }
    HStack {
      Button(ui(hasLyrics ? "返回当前歌词" : "直接粘贴歌词")) { showDraft = true }
      Spacer()
      if !p.design.summary.isEmpty { Text(p.design.summary).foregroundStyle(.secondary) }
    }
  }
  @ViewBuilder var lyricOutput: some View {
    HStack {
      Text(ui("歌词 · 可直接编辑")).bold()
      Text(String(LineReview.lines(p.lyrics).count) + (englishUI ? " lines" : " 行")).foregroundStyle(.secondary)
      Spacer()
      Button(ui("调整偏好与素材")) { showDraft = false }
    }
    editor(Binding(get: { p.lyrics }, set: { value in
      showDraft = true
      edit(\.lyrics, 2).wrappedValue = value
    }), 228)
    if p.language == "Mandarin and English" && !p.lyrics.isEmpty {
      let body = p.lyrics.split(separator: "\n").filter { !$0.hasPrefix("[") }.joined()
      if body.range(of: "[a-zA-Z]", options: .regularExpression) == nil ||
        body.range(of: "[一-龥]", options: .regularExpression) == nil {
        Text(ui("歌词缺少一种目标语言，可手动补写或重新生成。")).foregroundStyle(.orange)
      }
    }
    HStack {
      TextField(ui("想怎么改？例如，保留主歌，把副歌改得更押韵"), text: $revision)
        .textFieldStyle(.roundedBorder)
      Button(ui("按要求修改")) { generateLyrics(revision) }
        .disabled(!hasLyrics || revision.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }
    HStack {
      modelChoice
      Spacer()
      next(9).disabled(LineReview.lines(p.lyrics).count < 2)
    }
    toolButton(.rhyme)
    if lyricTool == .rhyme {
      LineReview(song: p, versions: s.versions)
    }
  }
  @ViewBuilder var lyrics: some View {
    if s.busy {
      VStack(spacing: 18) {
        ProgressView()
        Text(ui(generating ? (revision.isEmpty || !viewingDraft ? "正在生成歌词…" : "正在修改歌词…") : s.info))
          .font(.headline)
        Text(ui("完成后会自动显示结果")).foregroundStyle(.secondary)
      }.frame(maxWidth: .infinity, minHeight: 300)
    } else {
      if viewingDraft { lyricOutput } else { lyricInput }
      toolButton(.cloud)
      if lyricTool == .cloud { writingTools }
    }
  }
  var settings: some View {
    HStack(spacing: 15) {
      Picker(ui("曲风"), selection: edit(\.style, 2)) {
        ForEach(Song.styles, id: \.self) { key in Text(Song.styleLabel(key)).tag(key) }
      }.frame(width: 275)
      Stepper("\(p.bpm) BPM", value: edit(\.bpm, 2), in: 70...155).fixedSize()
      Stepper(clock(p.seconds), value: edit(\.seconds, 2), in: 15...240).fixedSize()
      Menu(ui("时长")) {
        ForEach([22, 30, 60, 90, 120, 155, 180, 240], id: \.self) { v in
          Button(clock(v)) { edit(\.seconds, 2).wrappedValue = v }
        }
      }.frame(width: 102)
    }.padding(.vertical, 6)
  }
  var profilePanel: some View {
    DisclosureGroup(ui("我的风格 · ") + (ui(artistProfile.isEmpty ? "未保存" : "新作品自动使用"))) {
      VStack(alignment: .leading, spacing: 10) {
        field(ui("个人偏好，例如冷幽默、四川口语、少用英文"), Binding(
          get: { p.signature ?? "" }, set: { s.p.signature = $0 }))
        hint(ui("保存当前参考、写法、曲风、速度、唱法和混音设置。不会保存素材、歌词和录音。"))
        HStack {
          Button(ui("保存为新作品默认")) {
            do {
              artistProfile = try JSONEncoder().encode(p.template())
              s.info = "已保存个人风格"
            } catch { s.error = error.localizedDescription }
          }
          Button(ui("清除默认")) { artistProfile = Data() }.disabled(artistProfile.isEmpty)
        }
      }.padding(.vertical, 8)
    }
  }
  var repairPanel: some View {
    DisclosureGroup(ui("局部重做 · 本地 ACE-Step")) {
      VStack(alignment: .leading, spacing: 10) {
        hint(ui("作用于已选原唱。只替换指定秒数内的整段音乐和人声，结果另存为候选。"))
        HStack {
          Text(ui("开始秒数"))
          TextField(ui("开始"), value: $repairStart, format: .number.precision(.fractionLength(0...1))).frame(width: 65)
          Stepper(ui("开始"), value: $repairStart, in: 0...Double(p.seconds-1), step: 0.5).labelsHidden()
          Text(ui("结束秒数"))
          TextField(ui("结束"), value: $repairEnd, format: .number.precision(.fractionLength(0...1))).frame(width: 65)
          Stepper(ui("结束"), value: $repairEnd, in: 1...Double(p.seconds), step: 0.5).labelsHidden()
        }
        field(ui("这段想怎么改？例如鼓点停两拍，再用铜管回应"), $repairNote)
        HStack {
          Button(ui("从起点试听")) {
            NotificationCenter.default.post(name: Notification.Name("VerseDeckPlayback"),
              object: p.path(2, "01/song.wav"), userInfo: ["start": repairStart + 0.6])
          }
          Button(ui("重做这段")) {
            s.run(repair: (repairStart, repairEnd, repairNote))
          }.disabled(repairStart < 0 || repairEnd - repairStart < 1 || repairEnd > Double(p.seconds))
        }
      }.padding(.vertical, 8)
    }.onChange(of: p.takes[2], initial: true) { _, _ in
      repairStart = 0
      repairEnd = min(12, Double(p.seconds))
      repairNote = ""
    }
  }
  private func updateTracks(_ tracks: [AlbumTrack]) {
    var q = p
    q.clear(6)
    q.albumTracks = tracks
    s.p = q
  }
  var albumPanel: some View {
    let tracks = p.albumTracks ?? []
    return VStack(alignment: .leading, spacing: 10) {
      field(ui("专辑主题与贯穿动机，建议在写词前设好"), Binding(
        get: { p.theme ?? "" }, set: { s.p.theme = $0 }))
      Text("01   "+p.title+" · 当前曲目").bold()
      ForEach(Array(tracks.enumerated()), id: \.element.id) { j, track in
        HStack {
          Text(String(format: "%02d   ", j+2) + track.title + " · " + track.artist)
          Spacer()
          Button(ui("上移")) {
            var list = tracks
            list.swapAt(j,j-1)
            updateTracks(list)
          }.disabled(j == 0)
          Button(ui("移除")) { updateTracks(tracks.filter { $0.id != track.id }) }
        }
      }
      Menu(ui("从已导出的作品添加")) {
        ForEach(library) { track in
          Button(track.title + " · " + track.artist) { updateTracks(tracks + [track]) }
            .disabled(tracks.contains { $0.id == track.id } || track.title == p.title)
        }
      }.disabled(tracks.count >= 7 || library.isEmpty)
      hint(ui("当前曲目排第一，最多 8 首。多曲打包按 −14 LUFS 处理，保留各曲原有演唱。"))
    }.task(id: s.versions.count) {
      let files = s.versions
      let found = await Task.detached(priority: .utility) {
        var seen = Set<String>()
        return files.compactMap { url -> AlbumTrack? in
          guard let data = try? Data(contentsOf: url),
            let q = try? JSONDecoder().decode(Song.self, from: data), q.takes.count > 6,
            !q.takes[6].isEmpty, fm.fileExists(atPath: q.path(6, "专辑/01.lrc")),
            seen.insert(q.title+" · "+q.artist).inserted else { return nil }
          return AlbumTrack(folder: q.takes[6], title: q.title, artist: q.artist)
        }
      }.value
      if !Task.isCancelled { library = found }
    }
  }
  @ViewBuilder var voice: some View {
    Picker(
      ui("音色来源"),
      selection: Binding(
        get: { p.original == true ? 0 : p.personal ? 2 : 1 },
        set: { choice in
          s.p.original = choice == 0
          s.p.personal = choice == 2
          s.p.clear(4)
        })
    ) {
      Text(ui("保留原唱")).tag(0)
      Text(ui("合成测试音色")).tag(1)
      Text(ui("我的声音")).tag(2)
    }.pickerStyle(.segmented).disabled(s.recording)
    if p.original == true {
      hint(ui("跳过 Seed-VC，直接使用分轨主唱混音。"))
    } else if p.personal {
      VStack(alignment: .leading, spacing: 9) {
        Text(ui("01   像聊天一样说")).foregroundStyle(lime).bold()
        Text(ui("刚才下楼买了瓶水，老板问我，今天怎么这么高兴？\n我说，耳机里这首歌，唱的人是我。"))
        Text(ui("02   跟着心里的拍子念")).foregroundStyle(lime).bold().padding(.top, 4)
        Text(ui("红灯停，绿灯走，鼓点一响我点头。\n街角的风吹过衣袖，我把这句留在最后。"))
      }.font(.system(size: 17)).lineSpacing(5).textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading).padding(16)
        .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 14))
      hint(ui("两段连着念，读完点停止。用平常的声音，不用放伴奏。建议录 20 到 25 秒，换声只取前 25 秒，录音保存在本机。"))
      HStack {
        Button(ui(s.recording ? "停止录音" : "开始录音")) { s.mic() }.tint(.red).buttonStyle(.borderedProminent)
        Button(ui("导入音频")) {
          let panel = NSOpenPanel()
          panel.allowedContentTypes = [.audio]
          if panel.runModal() == .OK, let url = panel.url {
            s.p.recording = url.path
            s.p.clear(4)
          }
        }.disabled(s.recording)
        if s.recording {
          TimelineView(.periodic(from: .now, by: 1)) { _ in
            let seconds = Int(s.recorder?.currentTime ?? 0)
            Text(clock(seconds) + (seconds >= 25 ? "  已满 25 秒，可以停止" : " / 00:25"))
              .monospacedDigit().foregroundStyle(seconds >= 25 ? Color.orange : lime)
          }
        }
      }
      if !s.recording { audio(p.recording, "本人录音") }
    } else {
      audio(runtime.path + "/runs/test-tone/ref.wav", "参考音色")
    }
    if p.original != true {
      Toggle(ui("精细换声 · 参考音清理、24 步转换、平滑气息（较慢）"), isOn: Binding(
        get: { p.detailed == true }, set: { s.p.detailed = $0; s.p.clear(4) }))
    }
    audio(p.path(3, "01-guide.wav"), "原始主唱").disabled(s.recording)
    if p.original != true { audio(p.path(4, "01-lead.wav"), "转换后主唱").disabled(s.recording) }
  }
  @ViewBuilder var package: some View {
    HStack {
      field(ui("歌名"), edit(\.title, 6))
      Text(p.artist).foregroundStyle(.secondary)
      Button(ui("艺名设置")) { keys = true }
    }
    Picker(
      ui("作品类型"),
      selection: Binding(
        get: { p.albumTitle != nil },
        set: { album in
          s.p.albumTitle = album ? p.title : nil
          s.p.includeCover = false
          s.p.clear(6)
        })
    ) {
      Text(ui("单曲")).tag(false)
      Text(ui("专辑曲目")).tag(true)
    }.pickerStyle(.segmented)
    if p.albumTitle != nil {
      field(
        ui("专辑名称"),
        Binding(
          get: { p.albumTitle ?? "" },
          set: {
            s.p.albumTitle = $0
            s.p.clear(6)
          }))
      albumPanel
      Toggle(
        ui("生成专辑封面"),
        isOn: Binding(
          get: { p.hasCover },
          set: {
            s.p.includeCover = $0
            s.p.clear(6)
          }))
    }
    if p.hasCover {
      Picker(ui("封面配色"), selection: edit(\.palette, 6)) {
        Text(ui("落日橙")).tag("orange")
        Text(ui("电光绿")).tag("lime")
        Text(ui("冷光蓝")).tag("blue")
      }.pickerStyle(.segmented)
    }
    hint(ui("导出音频、歌词、LRC 和离线播放器。修改导出设置无需重新混音。"))
    if !p.takes[3].isEmpty {
      audio(p.path(5, "专辑/01.mp3"), "校对歌词")
      if let data = try? Data(contentsOf: file(p.path(3, "01-guide.match.json"))),
        let match = try? JSONDecoder().decode(Match.self, from: data)
      {
        if match.estimated == true { hint(ui("未能对齐歌词，当前按时长均分。导出前请试听校准。")) }
        DisclosureGroup(ui("调整每行起点 · 自动匹配 ") + String(Int(match.ratio * 100)) + "%") {
          hint(ui("每行开头的数字为秒，只修改数字，歌词供定位。重做包装即可更新歌词时间。"))
          let lines = p.lyrics.split(separator: "\n").map {
            String($0).trimmingCharacters(in: .whitespaces)
          }.filter { !$0.isEmpty && !$0.hasPrefix("[") }
          let original = zip(match.times, lines).map { String(format: "%.2f", $0.0) + "  " + $0.1 }
            .joined(separator: "\n")
          editor(
            Binding(
              get: { p.timing ?? original },
              set: {
                s.p.timing = $0
                s.p.clear(6)
              }), 200)
          Button(ui("恢复自动时间轴")) {
            s.p.timing = nil
            s.p.clear(6)
          }
        }
      }
    }
    if !p.takes[6].isEmpty { preview }
  }
  var preview: some View {
    HStack(spacing: 20) {
      if p.hasCover, let art = NSImage(contentsOfFile: p.path(6, "专辑/cover.png")) {
        Image(nsImage: art).resizable().frame(width: i == 7 ? 86 : 171, height: i == 7 ? 86 : 171).cornerRadius(12)
      }
      VStack(alignment: .leading, spacing: 14) {
        Text(p.title).font(.title.bold())
        Text(p.artist + "   /   " + ui(p.style) + "   /   " + clock(p.seconds)).foregroundStyle(
          .secondary)
        Button(ui("在 Finder 中查看歌词文件")) {
          NSWorkspace.shared.activateFileViewerSelecting([file(p.path(6, "专辑/01.lrc"))])
        }
      }
      if i == 7 {
        Spacer()
        Link(destination: URL(string: "https://music.163.com/musician/artist/home")!) {
          Label(ui("去网易云发布"), systemImage: "arrow.up.right.square")
            .font(.headline).padding(.horizontal, 15).padding(.vertical, 10)
            .foregroundStyle(.black).background(lime, in: Capsule())
        }.buttonStyle(.plain)
          .help("在浏览器打开网易云音乐人主页，手动上传作品")
      }
    }
  }
  @ViewBuilder var downloads: some View {
    if p.takes[6].isEmpty {
      hint(ui("请先在「歌词与导出」生成成品包。"))
      Button(ui("去制作")) { go(6) }
    } else {
      preview
      Transport(path: p.path(6, "专辑/01.mp3"), title: ui("最终混音"),
                lyricPath: p.path(6, "专辑/01.lrc")).id(p.takes[6])
      hint(ui("点击歌词从该句播放。发布时请在网易云音乐人页面手动上传。"))
      if p.albumTitle != nil {
        if let tracks = p.albumTracks, !tracks.isEmpty {
          DisclosureGroup(ui("专辑其余曲目 · 完整曲目请下载 ZIP")) {
            ForEach(Array(tracks.enumerated()), id: \.element.id) { j, item in
              Text(item.title)
              let key = String(format: "%02d", j+2)
              Transport(path: p.path(6,"专辑/"+key+".mp3"), title: key, lyricPath: p.path(6,"专辑/"+key+".lrc")).id(p.takes[6]+key)
            }
          }
        }
        Button(ui("沿用主题、音色和混音创作下一首")) {
          s.snapshot()
          s.p = p.template(album: true)
          s.info = "已带入专辑设置和已完成曲目"
        }.disabled((p.albumTracks ?? []).count >= 7)
      }
      LazyVGrid(columns: [GridItem(.adaptive(minimum: 156))], spacing: 12) {
        ForEach(
          [
            "01.wav", "01.mp3", "01-before.wav", "01-backing.wav", "01-lyrics.txt",
            "01.lrc",
          ] + (p.hasCover ? ["cover.png"] : []) + (p.legacy ? [] : ["index.html"]), id: \.self
        ) { f in
          Button {
            s.download("专辑/" + f)
          } label: {
            Label(f, systemImage: "arrow.down").frame(maxWidth: .infinity).padding(5)
          }
        }
      }
      if p.legacy {
        hint(ui("旧版分享包包含视频。重新生成成品包即可只导出音频和歌词，原文件会保留。"))
        Button(ui("前往重新打包")) { go(6) }
      } else {
        HStack {
          Button(ui("下载完整分享包 ZIP")) { s.download("VerseDeck.zip") }.buttonStyle(.borderedProminent)
            .foregroundStyle(.black).controlSize(.large)
          Button(ui("在 Finder 中显示")) {
            NSWorkspace.shared.activateFileViewerSelecting([file(p.path(6, "VerseDeck.zip"))])
          }
        }
      }
    }
  }
  @ViewBuilder var audition: some View {
    if p.candidates.isEmpty { hint(ui("还没有候选曲。生成一版后可以在这里试听。")) }
    if !p.takes[2].isEmpty { repairPanel }
    ForEach(Array(p.candidates.enumerated()), id: \.element.id) { index, t in
      VStack(alignment: .leading, spacing: 9) {
        HStack {
          Text(ui("版本 ") + String(index + 1) + "   ·   " + t.source + "   ·   " + clock(t.seconds))
            .bold()
          Spacer()
          if t.id == p.takes[2] {
            Label(ui("已选用"), systemImage: "checkmark.circle.fill").foregroundStyle(lime)
          } else {
            Button(ui("选用这版")) {
              s.snapshot()
              s.p.select(t)
              s.info = "已选择版本 " + String(index + 1) + "，可继续分轨"
            }
          }
        }
        let voice = t.delivery ?? Delivery()
        Text(t.delivery.map { Delivery.label($0.name) } ?? "历史版本 · 未设唱法").foregroundStyle(lime).bold()
        ForEach(p.sections.filter { voice.sections[$0] != nil }, id: \.self) { k in
          Text(Song.sectionLabel(k) + "   ·   " + Delivery.label(voice.sections[k] ?? "")).font(.caption)
        }
        if let d = t.direction {
          hint(
            [Direction.forms[d.form], d.summary].filter { !$0.isEmpty }.joined(separator: " · "))
        }
        if !t.caption.isEmpty { hint(t.caption) }
        audio(t.id + "/01/song.wav", "试听")
        ListeningNotes(
          style: voice,
          scores: Binding(
            get: { p.ratings?[t.id] ?? Array(repeating: -1, count: 7) },
            set: { v in
              var all = s.p.ratings ?? [:]
              all[t.id] = v
              s.p.ratings = all
            }))
      }
    }
    hint(ui("选用新版本会保留历史快照，并重置分轨及后续步骤。时长接近目标时分轨会校准到目标时长，差异较大时采用实际时长。"))
  }
  var deliveryPanel: some View {
    PerformancePanel(
      mode: Binding(get: { p.delivery ?? Delivery() }, set: { s.p.delivery = $0 }),
      sections: p.sections)
  }
  func effect(_ label: String, _ k: WritableKeyPath<Song, Double?>, _ fallback: Double = 0)
    -> some View
  {
    HStack {
      Text(label).frame(width: 100, alignment: .leading)
      Slider(
        value: Binding(
          get: { p[keyPath: k] ?? fallback },
          set: {
            s.p[keyPath: k] = $0
            s.p.clear(5)
          }), in: 0...100, step: 5)
      Text(String(Int(p[keyPath: k] ?? fallback)) + "%").monospacedDigit()
    }
  }
  var productionNotes: some View {
    VStack(alignment: .leading) {
      Text(ui("补充制作要求 · 可直接写中文")).bold()
      editor(Binding(get: { p.captionForEditing }, set: { s.p.caption = $0 }), 78)
    }
  }
  @ViewBuilder var page: some View {
    switch i {
    case 8:
      profilePanel
      field(ui("专辑主题（可选）· 例如每首歌写一次和过去的自己相遇"), Binding(
        get: { p.theme ?? "" }, set: { s.p.theme = $0 }))
      ArtistPanel(d: direction)
    case 9:
      settings
      productionNotes
      ProducerPanel(d: direction, song: p)
    case 0: source
    case 1: lyrics
    case 2:
      Picker(ui("原唱"), selection: $compare) {
        Text(ui("制作")).tag(false)
        Text(ui("试听选曲 · ") + String(p.candidates.count)).tag(true)
      }.pickerStyle(.segmented)
      if compare {
        audition
      } else {
        settings
        DisclosureGroup(ui("调整演唱风格与分段")) { deliveryPanel }
        if !p.design.summary.isEmpty { hint(p.design.summary) }
        hint(
          ui(Direction.forms[p.design.form]) + " · " + (englishUI ? p.language + " · Mureka " : p.languageGuide + " · Mureka 提示 ")
            + String(p.musicPrompt.count) + "/1024")
        if p.languageConflict { hint(ui("旧版制作提示和语言设置可能冲突，请核对下方文字。")) }
        productionNotes
        hint(ui("每次生成新增一个候选。调整提示可以对比不同编曲。修改曲风、速度、时长或歌词后，请重新生成。"))
        DisclosureGroup(ui("云端生成 · 手动确认后付费")) {
        Picker(ui("云端音乐"), selection: $musicEngine) {
          ForEach(MusicEngine.allCases, id: \.self) { engine in Text(engine.rawValue).tag(engine) }
        }
        HStack {
          Button(ui("云端生成一版")) { confirmMusic = true }.disabled(!p.ready)
            .confirmationDialog(
              englishUI ? "Send lyrics, genre and prompt to " + musicEngine.rawValue + "? Charges apply." : "发送歌词、曲风和提示至 " + musicEngine.rawValue + "，按平台计费。", isPresented: $confirmMusic,
              titleVisibility: .visible
            ) {
              Button(ui("确认生成 1 首")) {
                let engine = musicEngine
                Task { await s.music(engine) }
              }
            }
          Button(ui("模型与密钥")) { keys = true }
          if musicEngine.provider == .tencent {
            Link(
              ui("腾讯云价格 ↗"),
              destination: URL(string: "https://cloud.tencent.com/document/product/1823/130055")!)
          }
        }
        hint(
          musicEngine.provider == .tencent
            ? "使用腾讯云 TokenHub 密钥并开通对应语音模型。Mureka 9.5 可指定秒数。下方 ACE-Step 为本机生成。"
            : "仅适用于已有 MiniMax 国际站音乐权限的账户。")
        }
      }
      if !compare {
        DisclosureGroup(ui("更多本地候选 · 默认一版")) {
        Stepper(ui("本地生成 ") + String(versionsCount) + " 版", value: $versionsCount, in: 1...4)
        hint(
          p.variants.prefix(versionsCount).map { $0.name }.joined(separator: "  /  ")
            + "。第一版保留分段，其他版本使用全曲预设。")
        }
      }
    case 3:
      hint(p.selectedDelivery.focus)
      hint(ui("分离后逐轨试听，确认人声清楚、伴奏干净。若人声缺失，请返回上一页重做原唱。"))
      if !p.takes[3].isEmpty,
        let data = try? Data(contentsOf: file(p.path(3, "01-guide.match.json"))),
        let m = try? JSONDecoder().decode(Match.self, from: data)
      {
        if m.estimated == true {
          hint(ui("未能自动对齐，歌词时间按时长均分。请在导出页手动校准。"))
        } else {
          Text(ui("歌词读音匹配 ") + String(format: "%.1f%%", m.ratio * 100)).bold()
          hint(ui("识别可能受拖腔、连读和伴唱影响。此比例仅用于定位，不计入试听评分。"))
          if let issues = m.issues {
            let lines = LineReview.lines(p.lyrics)
            DisclosureGroup(ui("建议回听 · ") + String(issues.count) + " 处") {
              ForEach(issues.indices, id: \.self) { j in
                let issue = issues[j]
                if lines.indices.contains(issue.line) {
                  Button {
                    NotificationCenter.default.post(name: Notification.Name("VerseDeckPlayback"),
                      object: p.path(3,"01-guide.wav"), userInfo: ["start": issue.time])
                  } label: {
                    Label(clock(Int(issue.time)) + " · " + issue.reason + " · " + lines[issue.line], systemImage: "play.circle")
                      .frame(maxWidth: .infinity, alignment: .leading)
                  }.buttonStyle(.borderless)
                }
              }
            }
          } else if let ratios = m.lineMatch {
            let lines = p.lyrics.split(separator: "\n").map {
              $0.trimmingCharacters(in: .whitespaces)
            }.filter { !$0.isEmpty && !$0.hasPrefix("[") }
            let low = ratios.indices.filter {
              $0 < lines.count && $0 < m.times.count && (ratios[$0] ?? 1) < 0.55
            }
            if !low.isEmpty {
              DisclosureGroup(ui("建议回听 · 估计位置 · ") + String(low.count) + " 行") {
                ForEach(low, id: \.self) { i in
                  Button {
                    NotificationCenter.default.post(
                      name: Notification.Name("VerseDeckPlayback"),
                      object: p.path(3, "01-guide.wav"), userInfo: ["start": m.times[i]])
                  } label: {
                    Label(clock(Int(m.times[i])) + "   " + lines[i], systemImage: "play.circle")
                      .frame(maxWidth: .infinity, alignment: .leading)
                  }.buttonStyle(.borderless)
                }
              }
            }
          }
        }
      }
      audio(p.path(2, "01/song.wav"), "原唱")
      audio(p.path(3, "01-guide.wav"), "主唱")
      audio(p.path(3, "01-backing.wav"), "伴奏")
    case 4: voice
    case 5:
      audio(p.path(3, "01-guide.wav"), "原唱干轨")
      if p.original != true {
        audio(p.path(4, "01-lead.wav"), "换声干轨")
        effect(ui("换声轨占比"), \.blend, 100)
      }
      Toggle(ui("清晰人声 · 减少低频浑浊、控制齿音、演唱时伴奏轻微避让"), isOn: Binding(
        get: { p.polish == true }, set: { s.p.polish = $0; s.p.clear(5) }))
      DisclosureGroup(ui("手动细调 · 压缩、空间、叠声和音量")) {
        effect(ui("人声压缩"), \.compression)
        effect(ui("空间延迟"), \.space)
        effect(ui("立体叠声"), \.doubling)
        hint(ui("用微小音高变化和左右延迟模拟双轨，0 为关闭。"))
        audio(p.path(3, "01-backing.wav"), "伴奏")
        HStack {
          Text(ui("主唱增益"))
          Slider(value: edit(\.gain, 5), in: -12...9, step: 0.5)
          Text(String(format: "%+.1f dB", p.gain)).monospacedDigit()
        }
        hint(ui("目标响度 −14 LUFS。调整增益后重新渲染，无需重跑换声。"))
      }
      audio(p.path(5, "专辑/01.mp3"), "混音试听")
      if !p.takes[5].isEmpty, let data = try? Data(contentsOf: file(p.path(5, "check.json"))),
        let m = try? JSONDecoder().decode(MixCheck.self, from: data)
      {
        if let lufs = m.lufs, let peak = m.truePeak {
          Text(String(format: "成品 MP3 · %.1f LUFS · 真峰值 %.1f dBTP", lufs, peak))
            .foregroundStyle(peak > -1 ? .orange : lime)
        }
        Text(String(format: "采样峰值 %.1f dBFS   ·   最长内部静音 %.1f 秒", m.peak, m.gap)).foregroundStyle(
          m.gap > 1 || m.peak >= -0.01 ? Color.orange : lime)
      }
    case 6: package
    default: downloads
    }
  }
  private var workflowActions: some View {
    HStack {
      if i > 1 && i < 7 && !(i == 2 && compare) {
        Button {
          s.run(i == 2 ? Array(p.variants.prefix(versionsCount)) : [])
          versionsCount = 1
        } label: {
          Label(
            i == 2
              ? (englishUI ? "ACE-Step · Generate × " + String(versionsCount) : "ACE-Step 生成 " + String(versionsCount) + " 版")
              : i == 4 && p.original == true ? ui("确认使用原唱") : ui(actions[i]),
            systemImage: "sparkles"
          ).fontWeight(
            .semibold
          ).padding(6)
        }
        .controlSize(.large).buttonStyle(.borderedProminent).foregroundStyle(.black)
        .disabled(!p.ready || locked || (i == 4 && p.personal && p.recording.isEmpty))
      }
      Spacer()
      if i == 2 && !compare && !p.candidates.isEmpty {
        Button(ui("试听选曲")) { compare = true }.controlSize(.large)
      } else if i != 7 && i != 1 {
        next(order[position + 1]).disabled(
          locked || ((2...6).contains(i) && p.takes[i].isEmpty))
      }
    }.frame(maxWidth: 800).padding(.horizontal, 32).padding(.vertical, 10).disabled(locked)
  }
  var body: some View {
    HStack(spacing: 0) {
      sidebar
      Divider()
      VStack(spacing: 0) {
        HStack {
          Text(ui(p.title)).bold().lineLimit(1)
          Spacer()
          Button(ui("保存版本")) { s.snapshot() }.keyboardShortcut("s")
          Menu(ui("历史版本")) {
            ForEach(s.versions, id: \.self) { url in
              Button(url.deletingPathExtension().lastPathComponent) { showDraft = nil; revision = ""; s.load(url) }
            }
          }.frame(width: 112)
        }.padding(22).disabled(locked)
        Divider()
        ScrollViewReader { reader in
          ScrollView {
            VStack(alignment: .leading, spacing: 17) {
              Text(String(format: "%02d   /   10      •      ", position + 1) + ui(engines[i])).font(
                .system(size: 12, weight: .bold, design: .monospaced)
              ).foregroundStyle(lime)
              Text(ui(steps[i])).font(.system(size: 34, weight: .bold))
              page
              if !p.ready && i > 1 { hint(i == 2 ? ui("请先写好歌词。") : (englishUI ? "Finish " + ui(steps[i-1]) + " first." : "需要先完成「" + steps[i - 1] + "」。")) }
            }.frame(maxWidth: 800, alignment: .leading).padding(32).disabled(s.busy).id("lyricsTop")
          }.id(i)
          .onChange(of: lyricTool) { _, tool in
            if let tool { reader.scrollTo(tool, anchor: .top) }
            else if i == 1 { reader.scrollTo("lyricsTop", anchor: .top) }
          }
        }
        if i != 1 && i != 7 { workflowActions }
        Divider()
        HStack {
          if s.busy { ProgressView().controlSize(.small) }
          Text(
            s.info.isEmpty
              ? "VerseDeck    /    " + ui(p.style) + "    ·    \(p.bpm) BPM    ·    " + clock(p.seconds)
              : ui(s.info))
          Spacer()
          Button(ui("项目文件")) { NSWorkspace.shared.open(home) }.buttonStyle(.plain)
        }.foregroundStyle(.secondary).padding(16)
      }
    }.environment(\.locale, Locale(identifier: english ? "en" : "zh-Hans")).frame(minWidth: 960, minHeight: 760).background(ink).preferredColorScheme(.dark).tint(lime)
      .sheet(isPresented: $setup) { SetupView() }
      .sheet(isPresented: $keys) { preferences }
      .onChange(of: p.candidates.count) { old, new in
        if i == 2 { compare = new > old }
      }
      .onChange(of: s.busy) { _, busy in
        if !busy && generating {
          generating = false
          if s.error.isEmpty {
            showDraft = true
            revision = ""
          }
        }
      }
      .onChange(of: i == 1 && viewingDraft) { _, _ in lyricTool = nil }
      .onChange(of: p.stage) { old, n in
        lyricTool = nil
        showDraft = nil
        revision = ""
        if n == 2 { compare = old != 9 && !p.candidates.isEmpty }
      }
      .alert(
        "请检查", isPresented: Binding(get: { !s.error.isEmpty }, set: { if !$0 { s.error = "" } })
      ) {
        Button(ui("好")) { s.error = "" }
      } message: {
        Text(s.error)
      }
  }
}
@main struct VerseDeck: App {
  var body: some Scene {
    Window("VerseDeck   ·   AI Music Studio", id: "deck") { Deck() }
      .defaultSize(width: 1100, height: 810)
  }
}
