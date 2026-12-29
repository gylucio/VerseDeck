import AVFoundation
import ImageIO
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
                .foregroundStyle(active ? lime : Color.primary.opacity(0.65))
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
  var autoplay = false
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
          .background(lime, in: Circle()).foregroundColor(onAccent).contentShape(Rectangle())
          .accessibilityLabel(playing ? "暂停" : "播放")
      }.buttonStyle(.plain)
      if failed || !title.isEmpty { Text(ui(failed ? "播放失败" : title)).bold().frame(width: 105, alignment: .leading) }
      Slider(
        value: $position, in: 0...max(player?.duration ?? 0, 1),
        onEditingChanged: { dragging in
          seeking = dragging
          if !dragging { player?.currentTime = position }
        }
      ).disabled(player == nil)
      Text(clock(Int(position)) + " / " + clock(Int(player?.duration ?? 0))).monospacedDigit()
        .foregroundStyle(.secondary)
    }.padding(14).background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 13))
      .onAppear {
        player = try? AVAudioPlayer(contentsOf: file(path))
        if let lyricPath { lines = LyricLine.load(lyricPath) }
        if autoplay { play(from: 0) }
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
private struct LyricPreferencePanel: View {
  @Binding var value: LyricPreferences

  func options(_ names: [String], selection: Binding<Set<String>>, techniques: Bool = false) -> some View {
    LazyVGrid(columns: [GridItem(.adaptive(minimum: techniques ? 285 : 165), alignment: .leading)], spacing: 9) {
      ForEach(names.indices, id: \.self) { i in
        let key = names[i]
        Toggle(ui(key) + (techniques ? " · " + ui(LyricPreferences.techniques[i]) : ""),
          isOn: Binding(get: { selection.wrappedValue.contains(key) }, set: { on in
            if on { selection.wrappedValue.insert(key) } else { selection.wrappedValue.remove(key) }
          }))
      }
    }
  }

  var body: some View {
    DisclosureGroup {
      VStack(alignment: .leading, spacing: 12) {
        HStack {
          Picker(ui("故事改编程度"), selection: $value.level) {
            ForEach(LyricPreferences.levels, id: \.self) { Text(ui($0)).tag($0) }
          }.fixedSize()
          Spacer()
          Button(ui("恢复默认偏好")) { value = LyricPreferences() }
        }
        Text(ui(value.guidance)).foregroundStyle(.secondary)
        Text(ui("表达风格 · 可多选")).bold()
        options(LyricPreferences.styles, selection: $value.styles)
        Text(ui("作词技法参考 · 可多选")).bold()
        options(LyricPreferences.writers, selection: $value.writers, techniques: true)
        Text(ui("不选由 AI 决定。只参考技法，写词时不发送参考词人姓名。调整后在下次写词时生效。"))
          .font(.callout).foregroundStyle(.secondary)
      }.padding(.vertical, 10)
    } label: {
      Text(ui("创作偏好")).bold()
      Text(ui(value.level)).foregroundStyle(lime)
      if !value.styles.isEmpty || !value.writers.isEmpty {
        Text(ui("已选") + " " + String(value.styles.count + value.writers.count)).foregroundStyle(.secondary)
      }
    }
  }
}

struct CoverButton: View {
  @ObservedObject var studio: Studio
  let song: Song
  @State private var presenting = false
  @State private var data: Data?
  @State private var failure = ""

  static func importPNG(_ url: URL) throws -> Data {
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
      throw CloudError(ui("无法读取图片，请换一张。"))
    }
    for size in [3000, 2000, 1400] {
      let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: size]
      guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
        let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { break }
      if png.count < 15_000_000 { return png }
    }
    throw CloudError(ui("无法读取图片，请换一张。"))
  }
  func choose() {
    let panel = NSOpenPanel()
    panel.allowedContentTypes = [.png, .jpeg, .heic, .webP]
    guard panel.runModal() == .OK, let url = panel.url else { return }
    do {
      data = try Self.importPNG(url)
      failure = ""
    } catch { failure = error.localizedDescription }
  }
  var body: some View {
    let label = ui(song.hasCover ? "替换封面" : "添加封面")
    Button {
      data = nil
      failure = ""
      presenting = true
    } label: { Label(label, systemImage: "photo") }
      .disabled(studio.busy || studio.recording)
      .sheet(isPresented: $presenting) {
        VStack(spacing: 16) {
          Text(label).font(.title2.bold())
          if let image = data.flatMap({ NSImage(data: $0) }) ?? NSImage(contentsOfFile: song.coverImage) {
            Image(nsImage: image).resizable().scaledToFit().frame(width: 260, height: 260)
          } else {
            Image(systemName: "photo").font(.largeTitle).foregroundStyle(.secondary)
              .frame(width: 260, height: 200).background(.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
          }
          Button(ui("选择本地图片")) { choose() }
          Text(ui("建议正方形 · PNG / JPG / HEIC / WebP")).foregroundStyle(.secondary)
          if !song.takes[6].isEmpty {
            Text(ui("更新整份成品包的封面，保留历史版本。")).foregroundStyle(.secondary)
          }
          if !failure.isEmpty { Text(failure).foregroundStyle(.red) }
          HStack {
            if song.hasCover {
              Button(ui("移除封面"), role: .destructive) {
                presenting = false
                studio.applyCover(nil, to: song)
              }
            }
            Spacer()
            Button(ui("取消")) { presenting = false }.keyboardShortcut(.cancelAction)
            Button(ui("保存")) {
              guard let data else { return }
              presenting = false
              studio.applyCover(data, to: song)
            }.disabled(data == nil).keyboardShortcut(.defaultAction)
          }
        }.padding(24).frame(width: 420).preferredColorScheme(studio.p.isPop ? .light : .dark)
      }
  }
}

struct WorksView: View {
  @ObservedObject var studio: Studio
  let works: [Work]
  let loading: Bool
  let open: (Work) -> Void
  let close: () -> Void
  @State private var query = ""
  @State private var genre = 0
  @State private var filter = 0
  @State private var listening: Work?
  @State private var selected: Work?
  @State private var name = ""
  @State private var rename = false
  @State private var remove = false

  var matches: [Work] {
    let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
    return works.filter { w in
      guard w.deleted == (filter == 4), genre == 0 || w.song.isPop == (genre == 2) else { return false }
      if filter == 1 && w.finished || filter == 2 && !w.finished || filter == 3 && !w.album { return false }
      return term.isEmpty || [w.title, w.song.artist, w.song.albumTitle ?? "", w.song.blendText()]
        .contains { $0.localizedCaseInsensitiveContains(term) }
    }
  }
  @ViewBuilder func artwork(_ w: Work) -> some View {
    if w.song.hasCover, let image = NSImage(contentsOfFile: w.cover) {
      Image(nsImage: image).resizable().scaledToFill()
    } else {
      let colors: [Color] = w.song.isPop ? [.pink, .purple] : [.indigo, .teal]
      ZStack {
        LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
        Circle().fill(.black.opacity(0.65)).padding(7)
        ForEach(0..<4) { n in
          Circle().stroke(.white.opacity(0.16), lineWidth: 0.6).padding(CGFloat(10 + n * 4))
        }
        Image(systemName: w.album ? "square.stack.fill" : w.song.isPop ? "music.note" : "waveform")
          .font(.headline).foregroundStyle(.white)
      }
    }
  }
  func card(_ w: Work) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 12) {
        artwork(w).frame(width: 76, height: 76).clipShape(RoundedRectangle(cornerRadius: 11))
        VStack(alignment: .leading, spacing: 5) {
          Text(w.title).font(.title3.bold()).lineLimit(1).help(w.title)
          Text(w.song.artist).lineLimit(1)
          Text(ui(w.song.isPop ? "流行" : "说唱") + " · " + w.song.blendText() + " · " + clock(w.song.seconds))
            .lineLimit(1).font(.callout).foregroundStyle(.secondary).help(w.song.blendText())
        }
        Spacer(minLength: 0)
      }
      HStack {
        Text(englishUI ? (w.finished ? "Finished" : "Draft") : (w.finished ? "已完成" : "草稿")).bold().foregroundStyle(w.finished ? lime : Color.secondary)
        if w.album { Text((englishUI ? "Album" : "专辑") + " · " + (w.song.albumTitle ?? "")).lineLimit(1) }
        Spacer(minLength: 0)
        if !w.deleted { CoverButton(studio: studio, song: w.song).buttonStyle(.plain).foregroundStyle(lime) }
        Text(w.created, format: .dateTime.year().month().day()).foregroundStyle(.secondary)
      }.font(.caption)
      Divider()
      HStack {
        if w.deleted {
          Button(ui("恢复作品")) { studio.updateWork(w) }
        } else {
          Button { listening = w } label: {
            Label(ui("播放"), systemImage: "play.fill")
          }.buttonStyle(.borderedProminent).foregroundStyle(onAccent).disabled(w.audio == nil)
          Button(ui("继续编辑")) { open(w) }
          Spacer()
          if let audio = w.audio {
            Menu {
              if w.song.taggedExport {
                Button(ui("无损 FLAC · 推荐上传")) { studio.download("专辑/01.flac", song: w.song) }
                Button("MP3") { studio.download("专辑/01.mp3", song: w.song) }
                Button("WAV") { studio.download("专辑/01.wav", song: w.song) }
              } else {
                Button(ui("下载音频")) { studio.download("", song: w.song, audio: audio) }
                if w.finished { Button(ui("补齐歌曲信息与封面")) { open(w) } }
              }
              if w.finished && !w.song.legacy && fm.fileExists(atPath: w.song.path(6, "VerseDeck.zip")) {
                Button(ui("下载完整分享包 ZIP")) { studio.download("VerseDeck.zip", song: w.song) }
              }
            } label: { Image(systemName: "arrow.down.to.line") }.help(ui("下载音频")).frame(width: 46)
          }
          Menu {
            Button(ui("重命名")) { selected = w; name = w.song.needsTitle ? "" : w.song.title; rename = true }
            Button(ui("删除作品"), role: .destructive) { selected = w; remove = true }
          } label: { Image(systemName: "ellipsis") }.frame(width: 46)
        }
      }.controlSize(.regular)
    }.padding(16).background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 16))
  }
  var body: some View {
    let list = matches
    VStack(alignment: .leading, spacing: 18) {
      HStack {
        Text(ui("我的作品")).font(.largeTitle.bold())
        Text(String(list.count)).font(.title2.monospacedDigit()).foregroundStyle(.secondary)
        Spacer()
        Button(ui("返回创作")) { close() }
      }
      HStack(spacing: 14) {
        HStack {
          Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
          TextField(ui("搜索歌名、艺名、专辑或曲风"), text: $query).textFieldStyle(.plain)
          if !query.isEmpty { Button { query = "" } label: { Image(systemName: "xmark.circle.fill") }.buttonStyle(.plain) }
        }.padding(10).background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 9))
        Picker("", selection: $genre) {
          Text(ui("全部曲风")).tag(0)
          Text(ui("说唱")).tag(1)
          Text(ui("流行")).tag(2)
        }.labelsHidden().frame(width: 130)
      }
      Picker("", selection: $filter) {
        ForEach(Array(["全部","草稿","已完成","专辑","最近删除"].enumerated()), id: \.offset) { n, status in
          Text(ui(status)).tag(n)
        }
      }.pickerStyle(.segmented).labelsHidden().controlSize(.large)
      if studio.busy {
        ProgressView(ui("正在更新封面…")).frame(maxWidth: .infinity, maxHeight: .infinity)
      } else if loading {
        ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
      } else if list.isEmpty {
        ContentUnavailableView(ui(works.isEmpty ? "还没有作品" : "没有符合条件的作品"), systemImage: "music.note.list")
      } else {
        ScrollView {
          LazyVGrid(columns: [GridItem(.adaptive(minimum: 310), spacing: 16)], spacing: 16) {
            ForEach(list) { work in card(work) }
          }
        }
      }
    }.padding(28).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .sheet(item: $listening) { w in
        WorkPlayer(work: w).preferredColorScheme(studio.p.isPop ? .light : .dark)
      }
      .alert(ui("重命名"), isPresented: $rename) {
        TextField(ui("歌名"), text: $name)
        Button(ui("取消"), role: .cancel) {}
        Button(ui("保存")) {
          if let selected { studio.updateWork(selected, name: name.trimmingCharacters(in: .whitespacesAndNewlines)) }
        }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || name.count > 80)
      } message: { Text(ui("已导出的文件保留原名，重新打包后更新。")) }
      .alert(ui("删除作品"), isPresented: $remove) {
        Button(ui("取消"), role: .cancel) {}
        Button(ui("移到最近删除"), role: .destructive) {
          if let selected { studio.updateWork(selected, removed: true) }
        }
      } message: { Text((selected?.title ?? "") + "\n" + ui("保留历史版本和本地音频，可在最近删除中恢复。")) }
  }
}

struct WorkPlayer: View {
  let work: Work
  @Environment(\.dismiss) var dismiss
  @State private var track = 0
  var body: some View {
    let q = work.song
    let key = String(format: "%02d", track + 1)
    let mp3 = q.path(6, "专辑/" + key + ".mp3")
    let path = track == 0 ? work.audio ?? "" : (fm.fileExists(atPath: mp3) ? mp3 : q.path(6, "专辑/" + key + ".wav"))
    VStack(alignment: .leading, spacing: 16) {
      HStack {
        Text(work.title).font(.title.bold())
        Spacer()
        Button(ui("完成")) { dismiss() }.keyboardShortcut(.cancelAction)
      }
      if work.finished, work.album, let tracks = q.albumTracks, !tracks.isEmpty {
        Picker(ui("专辑"), selection: $track) {
          Text(work.title).tag(0)
          ForEach(Array(tracks.enumerated()), id: \.offset) { i, song in Text(song.title).tag(i + 1) }
        }
      }
      if !work.finished || (track == 0 && !fm.fileExists(atPath: q.path(6, "专辑/01.lrc"))) {
        ScrollView { Text(q.lyrics).lineSpacing(7).frame(maxWidth: .infinity).textSelection(.enabled) }.frame(height: 240)
      }
      Transport(path: path, title: ui("试听"), lyricPath: work.finished && fm.fileExists(atPath: q.path(6, "专辑/" + key + ".lrc")) ? q.path(6, "专辑/" + key + ".lrc") : nil, autoplay: true).id(path)
    }.padding(26).frame(width: 610)
  }
}

struct Deck: View {
  @State private var showingWorks = false
  @State private var works = [Work]()
  @State private var loadingWorks = false
  func refreshWorks() async {
    loadingWorks = true
    let result = await Work.catalog(p, versions: s.versions)
    guard !Task.isCancelled else { return }
    works = result
    loadingWorks = false
  }
  func editWork(_ work: Work) {
    if let url = work.version { restore(url) }
    guard s.error.isEmpty else { return }
    quick = false
    reviseIdea = false
    showDraft = nil
    revision = ""
    compare = false
    if work.finished || p.stage == 7 { go(6) }
    if p.stage == 2 { compare = !p.candidates.isEmpty }
    showingWorks = false
  }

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
      }.padding(10).background(.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 9))
        .contentShape(Rectangle())
    }.buttonStyle(.plain).foregroundStyle(lyricTool == tool ? lime : .primary).id(tool)
  }
  @State private var showDraft: Bool?
  @State private var revision = ""
  @State private var generating = false
  @AppStorage("offlineLyrics") private var offlineLyrics = false
  @AppStorage("fastDeepSeek") var fastDeepSeek = false
  @AppStorage("planProvider") var planner = Provider.deep
  @AppStorage("draftProvider") var writer = Provider.deep
  @AppStorage("reviewProvider") var reviewer = Provider.deep
  @State private var openKeysAfterSetup = false
  @State private var setup = !ready("core")
  @State private var usage = ""
  @State private var showUsage = false
  @State var compare = false
  @State private var repairStart = 0.0
  @State private var repairEnd = 12.0
  @State private var repairNote = ""
  @State private var library: [AlbumTrack] = []
  @AppStorage("artistProfile") private var rapProfile = Data()
  @AppStorage("popProfile") private var popProfile = Data()
  private var artistProfile: Data {
    get { p.isPop ? popProfile : rapProfile }
    nonmutating set { if p.isPop { popProfile = newValue } else { rapProfile = newValue } }
  }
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
  var direction: Binding<Direction> { Binding(get: { s.p.design }, set: { value in
    var d = value
    if d.form == 2 && d.opening == "副歌前置" { d.opening = nil }
    if d.genres != s.p.design.genres || d.lead != s.p.design.lead || d.opening != s.p.design.opening {
      setSound { $0 = d }
    } else { s.p.direction = d }
  }) }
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
        if T.self == String.self { s.editText(q) } else { s.p = q }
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
      .background(.primary.opacity(0.065), in: RoundedRectangle(cornerRadius: 10))
  }
  func editor(_ value: Binding<String>, _ h: CGFloat) -> some View {
    TextEditor(text: value).font(.system(size: 16)).lineSpacing(6).scrollContentBackground(.hidden)
      .padding(14).frame(height: h).background(
        .primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 14))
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
    }.preferredColorScheme(p.isPop ? .light : .dark).tint(lime)
  }
  var sidebar: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack {
        Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 52, height: 52)
        VStack(alignment: .leading, spacing: 1) {
          Text("VerseDeck").font(.system(size: 22, weight: .bold, design: .rounded))
          Text("AI MUSIC STUDIO").font(.caption2.bold()).tracking(2).foregroundStyle(lime)
        }
      }.padding(.bottom, 4)
      Button {
        showingWorks.toggle()
      } label: {
        Label(ui("我的作品"), systemImage: "square.grid.2x2.fill").font(.headline)
          .frame(maxWidth: .infinity, alignment: .leading).padding(10)
          .foregroundStyle(showingWorks ? onAccent : lime)
          .background(showingWorks ? lime : lime.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
      }.buttonStyle(.plain)
      if !showingWorks { genreSwitch }
      Button {
        showingWorks = false
        quick.toggle()
        reviseIdea = false
        if quick { mode = p.planMode }
        if !quick && p.inspiration != nil && p.takes[2].isEmpty { go(1) }
        if !quick && !p.takes[6].isEmpty { go(7) }
        if quick && p.inspiration == nil && hasLyrics { s.snapshot() }
      } label: {
        if quick {
          Label(ui("返回专业模式"), systemImage: "slider.horizontal.3")
            .font(.headline).foregroundStyle(lime).frame(maxWidth: .infinity, minHeight: 42)
        } else {
          HStack(spacing: 9) {
            Image(systemName: "sparkles").font(.system(size: 21, weight: .semibold))
            VStack(alignment: .leading, spacing: 4) {
              Text(ui("一键生成")).font(.system(size: 18, weight: .bold, design: .rounded))
              Text(ui("本地免费 · 云端 · 混合")).font(.caption.weight(.medium))
            }.lineLimit(1).minimumScaleFactor(0.85)
            Spacer(minLength: 0)
            Image(systemName: "arrow.up.right").font(.caption.bold())
          }.padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 68)
            .foregroundStyle(onAccent)
            .background(LinearGradient(colors: [lime, p.isPop ? Color(red: 0.77, green: 0.17, blue: 0.41) : Color.mint],
              startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 15))
        }
      }.buttonStyle(.plain).padding(.vertical, 4)
        .help(ui(quick ? "返回专业模式" : "选择本地、云端或混合模式，先看歌词再作曲。"))
      Button {
        s.snapshot()
        guard s.error.isEmpty else { return }
        showingWorks = false
        showDraft = nil
        revision = ""
        s.p = Song.preferred(pop: p.isPop)
        reviseIdea = false
        mode = .local
        kind = "auto"
        duration = 0
        lead = "auto"
        s.info = "已新建作品"
      } label: {
        Label(ui("新建作品"), systemImage: "plus").frame(maxWidth: .infinity).padding(7)
      }.controlSize(.large)
      Button(ui("环境与模型")) { setup = true }.buttonStyle(.plain).foregroundStyle(lime).padding(8)
      Divider().padding(.vertical, 2)
      ScrollView {
      VStack(alignment: .leading, spacing: 3) {
      if quick {
        ForEach(0..<3, id: \.self) { index in
          let active = showingIdea ? 0 : (p.takes[6].isEmpty ? 1 : 2)
          HStack {
            Text("0" + String(index+1)).font(.caption.monospaced().bold())
            Text(ui(["描述想法","确认方案","试听成品"][index]))
          }.foregroundStyle(active == index ? lime : .secondary).padding(10)
        }
      } else {
        ForEach(order, id: \.self) { n in
          Button {
            showingWorks = false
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
            }.padding(.horizontal, 12).padding(.vertical, 7).foregroundStyle(
              !showingWorks && i == n ? onAccent : .primary.opacity(0.8)
            )
            .background(!showingWorks && i == n ? lime : .clear, in: RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
          }.buttonStyle(.plain)
        }
      }
      }
      }
      Button {
        keys = true
      } label: {
        Label(ui("设置 · 艺名与模型"), systemImage: "gearshape")
      }.buttonStyle(.plain).foregroundStyle(lime)
      Label(ui("本机自动保存"), systemImage: "internaldrive").font(.caption).foregroundStyle(.secondary)
    }.padding(18).frame(width: 224).background(.primary.opacity(0.036)).disabled(locked)
  }
  @State private var quick = false
  @State private var mode = QuickMode.local
  @State private var reviseIdea = false
  @State private var kind = "auto"
  @State private var duration = 0
  @State private var lead = "auto"
  @Namespace private var switcher
  var showingIdea: Bool { reviseIdea || (p.inspiration == nil && p.takes[6].isEmpty) }
  func chooseGenre(_ pop: Bool) {
    kind = pop ? "pop" : "rap"
    guard p.isPop != pop else { return }
    s.switchMode(pop: pop)
    showDraft = nil
    compare = false
    revision = ""
    versionsCount = 1
  }

  var genreSwitch: some View {
    HStack(spacing: 3) {
      ForEach([false, true], id: \.self) { pop in
        let active = p.isPop == pop
        Button {
          withAnimation(.spring(duration: 0.35, bounce: 0.15)) { chooseGenre(pop) }
        } label: {
          Label(ui(pop ? "流行" : "说唱"), systemImage: pop ? "music.note" : "waveform")
            .font(.system(size: 14, weight: .bold, design: .rounded))
            .frame(maxWidth: .infinity).frame(height: 36)
            .foregroundStyle(active ? onAccent : Color.secondary)
            .background {
              if active { Capsule().fill(lime).matchedGeometryEffect(id: "genre", in: switcher) }
            }.contentShape(Capsule())
        }.buttonStyle(.plain)
      }
    }.padding(4).background(Color.primary.opacity(0.07), in: Capsule())
      .help(ui("切换时保留素材和歌词，原版存入历史版本"))
  }

  var sparkHeader: some View {
    HStack {
      VStack(alignment: .leading, spacing: 10) {
        Text(p.isPop ? "POP   /   MELODY" : "RAP   /   RHYTHM").tracking(2)
          .font(.caption.monospaced().bold()).foregroundStyle(lime)
        Text(ui("把故事写成歌")).font(.system(size: 34, weight: .bold, design: .rounded))
        Text(ui("先看方案和歌词，满意再生成音乐。")).foregroundStyle(.secondary)
      }
      Spacer()
      Canvas { context, size in
        let w = size.width, h = size.height
        if p.isPop {
          for j in 0..<16 {
            var path = Path()
            let t = CGFloat(j) / 15
            path.move(to: CGPoint(x: 0, y: h * (0.3 + t * 0.5)))
            path.addCurve(to: CGPoint(x: w, y: h * (0.2 + t * 0.6)),
                          control1: CGPoint(x: w * 0.42, y: h * (-0.5 + t * 2)),
                          control2: CGPoint(x: w * 0.62, y: h * (1.6 - t * 2)))
            context.stroke(path, with: .linearGradient(Gradient(colors: [.orange, .pink, .purple]),
              startPoint: .zero, endPoint: CGPoint(x: w, y: 0)), lineWidth: 1.5)
          }
        } else {
          for j in 0..<40 {
            let t = CGFloat(j) / 40
            let bar = h * (0.08 + 0.84 * abs(sin(t * 15) * cos(t * 22)))
            let box = CGRect(x: w*t, y: (h-bar)/2, width: w/60, height: bar)
            context.fill(Path(roundedRect: box, cornerRadius: 2), with: .color(lime.opacity(0.4 + 0.6 * t)))
          }
        }
      }.frame(width: 214, height: 104).accessibilityHidden(true)
    }.padding(22).background(lime.opacity(0.07), in: RoundedRectangle(cornerRadius: 22))
  }

  var recentSongs: [URL] {
    Array(works.filter { !$0.deleted }.compactMap(\.version).prefix(3))
  }

  var songTitleField: some View {
    field(ui("歌名（选填，留空由 AI 写词时生成）"), Binding(
      get: { p.needsTitle && p.titleEdited != true ? "" : p.title },
      set: { value in
        var q = p
        q.title = value
        q.titleEdited = true
        q.clear(6)
        s.p = q
      }))
  }
  @ViewBuilder var quickInput: some View {
    sparkHeader.task(id: s.versions.first) { await refreshWorks() }
    Picker(ui("生成模式"), selection: $mode) {
      ForEach(QuickMode.allCases, id: \.self) { choice in
        Text(choice.label).tag(choice)
      }
    }.pickerStyle(.segmented)
    hint(mode.detail)
    songTitleField
    if hasLyrics && p.inspiration == nil {
      hint(ui("当前作品已有歌词。生成新方案会保存原版，继续编辑原稿请进入专业模式。"))
    }
    editor(edit(\.story), 142).overlay(alignment: .topLeading) {
      if p.story.isEmpty {
        Text(ui(p.isPop ? "例如，写一首关于暗恋的歌，旋律轻快一点，听完却有点心酸。" : "例如，把毕业那天的群聊写成轻松的说唱，副歌让大家一起唱。"))
          .foregroundStyle(.secondary).padding(18).allowsHitTesting(false)
      }
    }
    importMaterial
    HStack(spacing: 14) {
      Picker(ui("类型"), selection: Binding(get: { mode == .local ? (p.isPop ? "pop" : "rap") : kind }, set: { value in
        if value == "auto" { kind = value } else { chooseGenre(value == "pop") }
      })) {
        if mode != .local { Text(ui("AI 自选")).tag("auto") }
        Text(ui("说唱")).tag("rap")
        Text(ui("流行")).tag("pop")
      }
      Picker(ui("时长"), selection: Binding(get: { mode == .local && duration == 0 ? 30 : duration }, set: { duration = $0 })) {
        if mode != .local { Text(ui("AI 自选")).tag(0) }
        ForEach(Set([30,60,90,120,155,180,210,240,duration]).filter { $0 > 0 }.sorted(), id: \.self) { Text(clock($0)).tag($0) }
      }
      Picker(ui("主唱"), selection: $lead) {
        Text(ui("AI 自选")).tag("auto")
        Text(ui("男声")).tag("男声")
        Text(ui("女声")).tag("女声")
      }
    }
    HStack {
      Button {
        Task {
          await s.propose(mode: mode, kind: kind, seconds: duration, voice: lead)
          if s.error.isEmpty { reviseIdea = false; kind = p.isPop ? "pop" : "rap" }
        }
      } label: {
        Label(ui("生成创作方案"), systemImage: "sparkles").bold().padding(.vertical, 12).padding(.horizontal, 20)
          .foregroundStyle(onAccent).background(lime, in: Capsule())
      }.buttonStyle(.plain).disabled(p.material.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
      if reviseIdea { Button(ui("返回方案")) { reviseIdea = false } }
      Spacer()
      if mode != .local { Button(ui("模型与密钥")) { keys = true } }
    }
    if mode != .local { hint(Provider.deep.forecast(p.material.count)) }
    let recent = recentSongs
    if !recent.isEmpty {
      Divider()
      Text(ui("最近创作")).bold()
      ForEach(recent, id: \.self) { url in
        Button { restore(url) } label: {
          Label(url.deletingPathExtension().lastPathComponent, systemImage: "clock.arrow.circlepath")
            .lineLimit(1).foregroundStyle(.secondary)
        }.buttonStyle(.plain)
      }
    }
  }

  @ViewBuilder var quickPlan: some View {
    HStack {
      Text(ui("创作方案")).font(.largeTitle.bold())
      Spacer()
      Button(ui("调整想法")) {
        mode = p.planMode
        kind = p.isPop ? "pop" : "rap"
        duration = p.seconds
        lead = p.design.lead ?? "auto"
        reviseIdea = true
      }
    }
    if p.planMode != .local && !p.canResumeQuick {
      Picker(ui("作曲方式"), selection: Binding(get: { p.planMode }, set: { s.p.quickMode = $0 })) {
        Text(ui("混合 · 本地 ACE-Step")).tag(QuickMode.hybrid)
        Text(ui("云端 · Mureka 9.5")).tag(QuickMode.cloud)
      }.pickerStyle(.segmented)
    }
    if let reason = p.inspiration { hint(reason) }
    songTitleField
    popLengthHint
    HStack {
      Text(ui("歌词 · 可直接编辑")).bold()
      Text(String(LineReview.lines(p.lyrics).count) + (englishUI ? " lines" : " 行")).foregroundStyle(.secondary)
    }
    editor(edit(\.lyrics, 2), 210)
    settings
    Text(ui("演唱与副歌")).bold()
    field(ui("演唱与副歌"), edit(\.caption, 2))
    HStack {
      Text(ui("编曲")).bold()
      field(ui("乐器与音色"), editDirection(\.instruments))
    }
    HStack {
      Text(ui("情绪")).bold()
      field(ui("情绪与转场"), editDirection(\.arc))
    }
    HStack {
      Text(ui(p.isPop ? p.design.pop?["唱法"] ?? "流行" : Delivery.label(p.delivery?.name ?? "AI 自选")))
      Text(ui("歌词语言 · ") + ui(p.english == 0 ? "纯中文" : p.english == 100 ? "纯英文" : "中英混合"))
      Text(ui("保留原唱"))
    }.foregroundStyle(.secondary)
    Text(([p.preferences.level] + p.preferences.styles.sorted() + p.preferences.writers.sorted()).map(ui).joined(separator: " · ")).foregroundStyle(lime)
    DisclosureGroup(ui("调整创作偏好与唱法")) {
      LyricPreferencePanel(value: Binding(get: { s.p.preferences }, set: { s.p.lyricPreferences = $0 }))
      languages
      deliveryPanel
    }
  }

  var quickConfirm: some View {
    let resume = p.canResumeQuick
    let local = p.planMode != .cloud
    let recover = !resume && !local && MusicEngine.mureka.canResume(p)
    return HStack {
      Button { Task { await s.produce() } } label: {
        Label(ui(resume ? "继续本地制作" : recover ? "恢复上次作曲" : "确认并生成歌曲"), systemImage: "waveform")
          .bold().padding(12).foregroundStyle(onAccent).background(lime, in: Capsule())
      }.buttonStyle(.plain).disabled(!hasLyrics)
      Spacer()
      Text(ui(resume ? "复用已有原唱，不再调用音乐模型。" : local ? "ACE-Step 在本机免费作曲，保留原唱。" : recover ? "已保存云端响应，优先恢复下载与本地处理。" : "歌词和编曲将发送至 Mureka 9.5，作曲约 ¥1/首，写词费另计。"))
        .font(.callout).foregroundStyle(.secondary)
    }
  }
  func editDirection(_ key: WritableKeyPath<Direction, String>) -> Binding<String> {
    Binding(get: { s.p.design[keyPath: key] }, set: { text in
      var d = s.p.design
      d[keyPath: key] = text
      edit(\.direction, 2).wrappedValue = d
    })
  }
  func restore(_ url: URL) {
    showDraft = nil
    revision = ""
    reviseIdea = false
    s.load(url)
    mode = p.planMode
    kind = p.isPop ? "pop" : "rap"
    duration = 0
    lead = "auto"
    if p.inspiration == nil && p.takes[6].isEmpty && !p.lyrics.isEmpty { quick = false }
  }
  @ViewBuilder var quickPage: some View {
    if s.busy {
      ProgressView().controlSize(.large)
      Text(ui(s.info)).font(.title2.bold())
      if !showingIdea {
        ForEach(2...6, id: \.self) { n in
          Label(ui(n == 4 ? "保留原唱" : steps[n]), systemImage: i > n ? "checkmark.circle.fill" : i == n ? "waveform" : "circle")
            .foregroundStyle(n <= i ? lime : .secondary)
        }
      }
    } else if showingIdea {
      quickInput
    } else if !p.takes[6].isEmpty {
      HStack {
        Button(ui("修改歌词")) { quick = false; go(1); showDraft = true }
        Button(ui("换一种曲风")) { quick = false; go(9) }
        Button(ui("换成我的声音")) {
          quick = false
          go(4)
        }
      }
      downloads
    } else {
      quickPlan
    }
  }
  @ViewBuilder var importMaterial: some View {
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
  }
  @ViewBuilder var source: some View {
    importMaterial
    Text(ui("作品名称")).bold()
    songTitleField
    Text(ui("想写一首什么歌？")).bold()
    if p.isPop { hint(ui("例如，写一首关于搬家的歌。拿最后一箱下楼时，钥匙碰响了空房间。")) } else { hint(ui("例如，把屋顶种花的聊天写成轻松说唱，让向日葵在副歌里抢拍。")) }
    editor(edit(\.story), 126)
    requestChoices
    extraMaterial
    if p.isPop { hint(ui("不选时由 AI 根据素材设计旋律和表达。")) } else { hint(ui("不选时由 AI 根据素材决定写法。选「事件锐评」可粘贴评论。请提供事件细节并去掉隐私信息，不会自动联网搜集。")) }
  }
  @ViewBuilder var requestChoices: some View {
    LyricPreferencePanel(value: Binding(get: { s.p.preferences }, set: { s.p.lyricPreferences = $0 }))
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
          ForEach(p.requestOptions, id: \.self) { key in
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
    if !p.chosen.isEmpty { Text(p.chosen.map(ui).joined(separator: " · ")).foregroundStyle(lime) }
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
    hint(service.wrappedValue.forecast(p.material.count + p.lyrics.count))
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
        VStack(alignment: .leading) {
          Text(ui("发送素材和当前改稿内容，按 API 计费"))
          Text(writer.forecast(p.material.count + revision.count + (revision.isEmpty ? 0 : p.lyrics.count)))
        }.font(.caption).foregroundStyle(.orange)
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
      if !p.isPop { PenPanel(d: direction) }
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
          .foregroundStyle(onAccent).background(lime, in: Capsule())
      }.buttonStyle(.plain)
        .disabled(p.material.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }
    HStack {
      Button(ui(hasLyrics ? "返回当前歌词" : "直接粘贴歌词")) { showDraft = true }
      Spacer()
      if !p.design.summary.isEmpty { Text(p.design.summary).foregroundStyle(.secondary) }
    }
  }
  @ViewBuilder var popLengthHint: some View {
    if p.isPop {
      let lines = LineReview.lines(p.lyrics)
      if lines.count > p.popLineBudget + 1 || (p.english == 0 && lines.joined().count > p.popLineBudget * 12) {
        Text(englishUI ? "Dense lyrics for this duration. Try about \(p.popLineBudget) lines or extend the track before generating." :
          "歌词偏密，可能唱不完。当前时长建议约 \(p.popLineBudget) 行，可精简歌词或延长时长。")
          .foregroundStyle(.orange).font(.callout)
      }
    }
  }
  @ViewBuilder var lyricOutput: some View {
    popLengthHint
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
      songTitleField
      if viewingDraft { lyricOutput } else { lyricInput }
      toolButton(.cloud)
      if lyricTool == .cloud { writingTools }
    }
  }
  @State private var expandGenres = false
  @State private var confirmStyle = false
  @State private var bench = false
  @State private var shelf = 0
  func setSound(_ change: (inout Direction) -> Void) {
    var q = p, d = q.design
    change(&d)
    if !q.candidates.isEmpty { s.snapshot(); guard s.error.isEmpty else { return } }
    q.configure(d)
    q.clear(2)
    s.p = q
  }
  func setGenres(_ values: [String: Int]) {
    setSound { $0.genres = values }
  }
  var genreGrid: some View {
    let mix = p.blendWeights
    return VStack(alignment: .leading, spacing: 10) {
      LazyVGrid(columns: [GridItem(.adaptive(minimum: 112))], spacing: 8) {
        ForEach(p.library, id: \.self) { key in
          let auto = key == "AI 自选"
          let selected = auto ? mix.isEmpty : mix[key] != nil
          Button {
            var next = mix
            next[key] = selected ? nil : 50
            setGenres(auto ? [:] : next)
          } label: {
            Text(ui(key)).lineLimit(1).frame(maxWidth: .infinity).padding(.vertical, 8)
              .foregroundStyle(selected ? onAccent : Color.primary)
              .background(selected ? lime : Color.primary.opacity(0.06), in: Capsule())
          }.buttonStyle(.plain).help(Song.styleLabel(key))
            .disabled(!auto && !selected && mix.count >= 4)
        }
      }
      Text(ui("最多选四种。滑块调整相对比重，实际效果由音乐模型演绎。")).foregroundStyle(.secondary)
      if mix.count > 1 {
        ForEach(p.library.filter { mix[$0] != nil }, id: \.self) { key in
          HStack {
            Text(ui(key)).frame(width: 115, alignment: .leading)
            Slider(value: Binding(get: { Double(mix[key] ?? 50) }, set: { v in
              var next = s.p.blendWeights
              next[key] = Int(v)
              setGenres(next)
            }), in: 5...100, step: 5)
          }
        }
      } else if !p.isPop { Text(Song.styleLabel(p.style)).foregroundStyle(.secondary) }
    }.padding(.vertical, 8)
  }
  var settings: some View {
    VStack(alignment: .leading, spacing: 10) {
      DisclosureGroup(isExpanded: $expandGenres) {
        genreGrid
      } label: {
        Text(ui("曲风融合") + "   ·   " + p.blendText()).bold().foregroundStyle(lime)
      }
      HStack {
        Picker(ui("主唱"), selection: Binding(get: { p.design.lead ?? "AI 自选" }, set: { value in
          setSound { $0.lead = value == "AI 自选" ? nil : value }
        })) {
          ForEach(["AI 自选", "男声", "女声"], id: \.self) { Text(ui($0)).tag($0) }
        }.frame(width: 175)
        Picker(ui("开场"), selection: Binding(get: { p.design.opening ?? "AI 自选" }, set: { value in
          setSound {
            $0.opening = value == "AI 自选" ? nil : value
            if value == "副歌前置" && $0.form == 2 { $0.form = 0 }
          }
        })) {
          ForEach(Direction.openings, id: \.self) { Text(ui($0)).tag($0) }
        }.frame(width: 230)
      }
      if p.design.opening == "副歌前置" && hasLyrics && !p.lyrics.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().hasPrefix("[chorus") {
        if let text = p.chorusFirst {
          Button(ui("将已有副歌移到开头并备份原稿")) {
            s.snapshot()
            guard s.error.isEmpty else { return }
            edit(\.lyrics, 1).wrappedValue = text
          }
        } else { hint(ui("请确认歌词以 [Chorus] 或 [Hook] 开头。")) }
      }
      HStack(spacing: 15) {
        Stepper("\(p.bpm) BPM", value: edit(\.bpm, 2), in: (p.isPop ? 55 : 70)...155).fixedSize()
        Stepper(clock(p.seconds), value: edit(\.seconds, 2), in: 15...240).fixedSize()
        Menu(ui("时长")) {
          ForEach([22, 30, 60, 90, 120, 155, 180, 240], id: \.self) { v in
            Button(clock(v)) { edit(\.seconds, 2).wrappedValue = v }
          }
        }.frame(width: 102)
      }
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
      let catalog = await Work.catalog(p, versions: s.versions)
      let found = catalog.compactMap { w -> AlbumTrack? in
        let q = w.song
        guard w.finished, !w.deleted, fm.fileExists(atPath: q.path(6, "专辑/01.lrc")) else { return nil }
        return AlbumTrack(folder: q.takes[6], title: q.title, artist: q.artist)
      }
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
    Button(ui("我的音色库")) { shelf = 3; bench = true }.disabled(s.recording)
    if p.original == true {
      hint(ui("跳过 Seed-VC，直接使用分轨主唱混音。"))
    } else if p.personal {
      VStack(alignment: .leading, spacing: 9) {
        Text(ui("01   像聊天一样说")).foregroundStyle(lime).bold()
        Text(ui("刚才下楼买了瓶水，老板问我，今天怎么这么高兴？\n我说，耳机里这首歌，唱的人是我。"))
        if p.isPop {
          Text(ui("02   用舒适音高轻唱，最后一个字延长两拍")).foregroundStyle(lime).bold()
          Text(ui("窗台留着一束光，等风吹过来。你慢慢唱，我慢慢听，唱到天亮。"))
        } else {
        Text(ui("02   跟着心里的拍子念")).foregroundStyle(lime).bold().padding(.top, 4)
        Text(ui("红灯停，绿灯走，鼓点一响我点头。\n街角的风吹过衣袖，我把这句留在最后。"))
        }
      }.font(.system(size: 17)).lineSpacing(5).textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading).padding(16)
        .background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 14))
      if p.isPop { hint(ui("先说后唱，录制 20 至 25 秒干声。只取前 25 秒，录音保存在本机。")) } else { hint(ui("两段连着念，读完点停止。用平常的声音，不用放伴奏。建议录 20 到 25 秒，换声只取前 25 秒，录音保存在本机。")) }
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
      songTitleField
      Text(p.artist).foregroundStyle(.secondary)
      Button(ui("艺名设置")) { keys = true }
    }
    Picker(
      ui("作品类型"),
      selection: Binding(
        get: { p.albumTitle != nil },
        set: { album in
          s.p.albumTitle = album ? p.title : nil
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
    } else {
      hint(ui("单曲的专辑名默认使用歌名。要另填专辑名，请选「专辑曲目」。"))
    }
    HStack(spacing: 12) {
      if p.hasCover, let image = NSImage(contentsOfFile: p.coverImage) {
        Image(nsImage: image).resizable().scaledToFit().frame(width: 68, height: 68)
      }
      CoverButton(studio: s, song: p)
      hint(ui("封面可选，使用你自己的图片。"))
    }
    hint(ui("FLAC、MP3、WAV 会写入歌名、艺名和专辑名。重新打包无需重新混音。"))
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
      if p.hasCover, let art = NSImage(contentsOfFile: p.coverImage) {
        Image(nsImage: art).resizable().scaledToFit().frame(width: i == 7 ? 86 : 171, height: i == 7 ? 86 : 171).cornerRadius(12)
      }
      VStack(alignment: .leading, spacing: 14) {
        Text(p.title).font(.title.bold())
        Text(p.artist + "   /   " + ui(p.style) + "   /   " + clock(p.seconds)).foregroundStyle(
          .secondary)
        if i == 7 || quick { CoverButton(studio: s, song: p) }
        Button(ui("在 Finder 中查看歌词文件")) {
          NSWorkspace.shared.activateFileViewerSelecting([file(p.path(6, "专辑/01.lrc"))])
        }
      }
      if i == 7 {
        Spacer()
        Link(destination: URL(string: "https://music.163.com/musician/artist/home")!) {
          Label(ui("去网易云发布"), systemImage: "arrow.up.right.square")
            .font(.headline).padding(.horizontal, 15).padding(.vertical, 10)
            .foregroundStyle(onAccent).background(lime, in: Capsule())
        }.buttonStyle(.plain)
          .help("在浏览器打开网易云音乐人主页，手动上传作品")
      }
    }
  }
  var downloadFiles: [String] {
    var files = p.taggedExport ? [] : ["01.wav", "01.mp3"]
    files += ["01-before.wav", "01-backing.wav", "01-lyrics.txt", "01.lrc"]
    if fm.fileExists(atPath: p.path(6, "专辑/cover.png")) { files.append("cover.png") }
    if !p.legacy { files.append("index.html") }
    return files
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
      if p.taggedExport {
        HStack {
          Button(ui("无损 FLAC · 推荐上传")) { s.download("专辑/01.flac") }
            .buttonStyle(.borderedProminent).foregroundStyle(onAccent).controlSize(.large)
          Button("MP3") { s.download("专辑/01.mp3") }
          Button("WAV") { s.download("专辑/01.wav") }
        }
        hint(ui("建议上传 FLAC 或 MP3。部分播放器可能忽略 WAV 的歌曲信息。"))
      } else {
        Button(ui("补齐歌曲信息与封面")) { go(6) }
        hint(ui("旧版成品请先检查歌名、艺名与封面，再重新打包。"))
      }
      LazyVGrid(columns: [GridItem(.adaptive(minimum: 156))], spacing: 12) {
        ForEach(downloadFiles, id: \.self) { f in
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
            .foregroundStyle(onAccent).controlSize(.large)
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
        if let d = t.direction, d.pop != nil { Text(d.popCues(!englishUI)).foregroundStyle(lime) } else { Text(t.delivery.map { Delivery.label($0.name) } ?? "历史版本 · 未设唱法").foregroundStyle(lime).bold() }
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
          style: voice, pop: p.isPop,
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
  @ViewBuilder var deliveryPanel: some View {
    if p.isPop {
      VStack(alignment: .leading, spacing: 10) {
        Text(ui("旋律与人声")).font(.headline)
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 218))], spacing: 12) {
          ForEach(Direction.popOptions, id: \.0) { key, names, prompts in
            if key != "副歌" || p.design.form != 2 {
              Picker(key == "情绪" && englishUI ? "Mood" : ui(key), selection: Binding(get: { p.design.pop?[key] ?? "" }, set: { value in
                var d = p.design
                d.pop?[key] = value.isEmpty ? nil : value
                s.p.direction = d
              })) {
                Text(ui("AI 自选")).tag("")
                ForEach(names.indices, id: \.self) { n in Text(englishUI ? prompts[n] : names[n]).tag(names[n]) }
              }
            }
          }
        }
        hint(ui("音域和和声用于指导新歌演唱，实际音高以试听为准。"))
      }.padding(14).background(lime.opacity(0.06), in: RoundedRectangle(cornerRadius: 14))
    } else { rapPanel }
  }
  var rapPanel: some View {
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
  @ViewBuilder var pitchReport: some View {
    if let data = try? Data(contentsOf: file(p.path(4, "pitch.json"))),
       let report = try? JSONDecoder().decode([String: [Double]].self, from: data),
       let times = report["review"] {
      DisclosureGroup(ui("换声音高对照") + " · " + String(times.count)) {
        hint(ui("对比原唱与换声的旋律偏差，仅作回听提示，无法判断原唱是否跑调。"))
        ForEach(times, id: \.self) { time in
          HStack {
            Text(clock(Int(time)))
            ForEach([3,4], id: \.self) { stage in
              Button(stage == 3 ? ui("原唱干轨") : ui("换声干轨")) {
                NotificationCenter.default.post(name: Notification.Name("VerseDeckPlayback"),
                  object: p.path(stage, stage == 3 ? "01-guide.wav" : "01-lead.wav"), userInfo: ["start": time])
              }
            }
          }
        }
      }
    } else { hint(ui("暂无可靠音高对照，请手动回听。")) }
  }
  var productionNotes: some View {
    VStack(alignment: .leading) {
      HStack {
        Text(ui("风格描述 · 可直接写中文")).bold()
        Spacer()
        Button(ui("AI 润色 · 付费")) { confirmStyle = true }
          .disabled(p.caption.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || locked)
          .confirmationDialog(ui("仅发送风格描述和音乐偏好给 DeepSeek Pro，按量计费，保留原版。"), isPresented: $confirmStyle, titleVisibility: .visible) {
            Button(ui("确认润色")) { Task { await s.refineStyle() } }
          }
      }
      hint(ui("例如，像隔着雨听见一把木吉他，第二段鼓点才进来，尾声只剩呼吸。"))
      editor(Binding(get: { p.captionForEditing }, set: { s.p.caption = $0 }), 78)
    }
  }
  @ViewBuilder var page: some View {
    switch i {
    case 8:
      profilePanel
      field(ui("专辑主题（可选）· 例如每首歌写一次和过去的自己相遇"), Binding(
        get: { p.theme ?? "" }, set: { s.p.theme = $0 }))
      if p.isPop { settings; deliveryPanel }
      ArtistPanel(d: direction).id(p.isPop)
    case 9:
      settings
      if p.isPop { deliveryPanel }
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
        popLengthHint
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
          Button(ui(musicEngine.canResume(p) ? "恢复上次作曲" : "云端生成一版")) { confirmMusic = true }.disabled(!p.ready)
            .confirmationDialog(
              musicEngine.canResume(p) ? ui("已保存云端响应，优先恢复下载与本地处理。") : englishUI ? "Send lyrics, genre and prompt to " + musicEngine.rawValue + "? Charges apply." : "发送歌词、曲风和提示至 " + musicEngine.rawValue + "，按平台计费。", isPresented: $confirmMusic,
              titleVisibility: .visible
            ) {
              Button(ui(musicEngine.canResume(p) ? "恢复上次作曲" : "确认生成 1 首")) {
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
        if musicEngine.provider == .tencent { hint(ui("预算约 ¥1 / 首，实际以账单为准。")) }
        hint(
          musicEngine.provider == .tencent
            ? "使用腾讯云 TokenHub 密钥并开通对应语音模型。Mureka 9.5 可指定秒数。下方 ACE-Step 为本机生成。"
            : "仅适用于已有 MiniMax 国际站音乐权限的账户。")
        }
      }
      if !compare {
        DisclosureGroup(ui("更多本地候选 · 默认一版")) {
        Stepper(ui("本地生成 ") + String(versionsCount) + " 版", value: $versionsCount, in: 1...4)
        if p.isPop { hint(ui("保留同一演唱设计，随机生成不同版本。")) } else { hint(
          p.variants.prefix(versionsCount).map { $0.name }.joined(separator: "  /  ")
            + "。第一版保留分段，其他版本使用全曲预设。") }
        }
      }
    case 3:
      hint(p.isPop ? ui("留意旋律是否顺口、换气是否自然，回听高音和副歌长音。") : p.selectedDelivery.focus)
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
        if p.original != true, p.isPop || p.detailed == true, !p.takes[4].isEmpty { pitchReport }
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
        .controlSize(.large).buttonStyle(.borderedProminent).foregroundStyle(onAccent)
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
  @State private var clip = ""
  @State private var itemName = ""
  @State private var auditionPath = ""
  @State private var renameItem: LibraryItem?
  @State private var renaming = false
  @State private var newName = ""
  @AppStorage("artistMixes") private var rapMixes = Data()
  @AppStorage("popMixes") private var popMixes = Data()
  var shelfName: String { itemName.trimmingCharacters(in: .whitespacesAndNewlines) }
  func collectItem(_ url: URL? = nil) {
    do {
      let name = shelfName.isEmpty ? (url?.deletingPathExtension().lastPathComponent ?? p.title) : shelfName
      try s.collect(shelf, name: name, text: shelf == 1 ? clip : "", audio: url)
      itemName = ""
      if shelf == 1 { clip = "" }
    } catch { s.error = error.localizedDescription }
  }
  func applyLyrics(_ text: String) {
    s.snapshot()
    guard s.error.isEmpty else { return }
    var q = p
    q.clear(1)
    q.lyrics = text
    q.review = nil
    q.stage = 1
    s.p = q
    revision = ""
    showDraft = true
    quick = false
    bench = false
  }
  @ViewBuilder var savedSounds: some View {
    let data = p.isPop ? popMixes : rapMixes
    let list = (try? JSONDecoder().decode([String: Direction].self, from: data)) ?? [:]
    field(ui("给组合取名"), $itemName)
    Button(ui("收藏当前风格")) {
      var next = list, d = p.design
      d.genres = p.blendWeights
      next[shelfName] = d
      if let value = try? JSONEncoder().encode(next) {
        if p.isPop { popMixes = value } else { rapMixes = value }
        itemName = ""
      }
    }.disabled(shelfName.isEmpty || list[shelfName] != nil)
    hint(ui("与艺术方向的预设同步，按说唱和流行分别保存。"))
    ForEach(list.keys.sorted(), id: \.self) { name in
      HStack {
        Text(name).bold()
        Spacer()
        Button(ui("应用")) {
          if let d = list[name] { setSound { $0 = d }; bench = false }
        }.disabled(i > 2 && i < 8)
      }
    }
    if i > 2 && i < 8 { hint(ui("请回到编曲页应用风格。")) }
  }
  @ViewBuilder func itemCard(_ item: LibraryItem) -> some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        Text(item.name).bold().lineLimit(1)
        Spacer()
        Menu {
          Button(ui("重命名")) { newName = item.name; renameItem = item; renaming = true }
          if item.kind != 1 {
            Button(ui("在访达中显示")) { NSWorkspace.shared.activateFileViewerSelecting([item.url]) }
          }
          Button(ui("移出收藏"), role: .destructive) {
            do {
              try s.storeItems(s.library.filter { $0.id != item.id })
              if auditionPath == item.url.path { auditionPath = "" }
            } catch { s.error = error.localizedDescription }
          }
        } label: { Image(systemName: "ellipsis") }.frame(width: 48)
      }
      if item.kind == 1 {
        Text(item.text).lineLimit(4).foregroundStyle(.secondary).textSelection(.enabled)
        HStack {
          Button(ui("追加")) { applyLyrics([p.lyrics, item.text].filter { !$0.isEmpty }.joined(separator: "\n\n")) }
          Button(ui("备份并替换")) { applyLyrics(item.text) }
          Button(ui("载入草稿")) { clip = item.text; itemName = item.name }
        }
      } else {
        HStack {
          Button(ui("试听")) { auditionPath = item.url.path }
          if item.kind == 3 {
            Button(ui("用于本地换声")) {
              guard fm.fileExists(atPath: item.url.path) else { s.error = ui("播放失败"); return }
              s.snapshot()
              guard s.error.isEmpty else { return }
              var q = p
              q.recording = item.url.path
              q.personal = true
              q.original = false
              if q.blend == 0 { q.blend = nil }
              q.clear(4)
              if (4...7).contains(i) { q.stage = 4 }
              s.p = q
              quick = false
              bench = false
            }
          }
        }
      }
    }.padding(12).background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 12))
  }
  @ViewBuilder var collection: some View {
    field(ui("收藏名称（可选）"), $itemName)
    if shelf == 1 {
      Button(ui("导入歌词文件")) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.plainText, UTType(filenameExtension: "lrc") ?? .text]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
          var encoding = String.Encoding.utf8
          let text = url.pathExtension.lowercased() == "lrc"
            ? LyricLine.load(url.path).map(\.text).joined(separator: "\n")
            : try String(contentsOf: url, usedEncoding: &encoding)
          guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw CloudError(ui("未读到歌词，请检查 TXT 或 LRC 文件。"))
          }
          clip = text
          itemName = url.deletingPathExtension().lastPathComponent
        } catch { s.error = error.localizedDescription }
      }
      editor($clip, 138)
      HStack {
        Button(ui("载入当前歌词")) { clip = p.lyrics }.disabled(!hasLyrics)
        Button(ui("保存歌词或片段")) { collectItem() }.disabled(clip.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
      }
    } else {
      hint(ui(shelf == 3 ? "请使用本人或已获授权的干声。可在换声页现场录制。" : "仅供本机对照试听，不上传或分析音频。"))
      HStack {
        Button(ui("导入音频")) {
          let panel = NSOpenPanel()
          panel.allowedContentTypes = [.audio]
          if panel.runModal() == .OK, let url = panel.url { collectItem(url) }
        }
        if shelf == 3 {
          Button(ui("收藏当前录音")) { collectItem(file(p.recording)) }.disabled(p.recording.isEmpty)
        }
      }
      hint(ui("移出收藏会保留音频副本，避免影响旧作品。"))
    }
    ForEach(s.library.filter { $0.kind == shelf }) { item in itemCard(item) }
  }
  var recentAudio: [(String, String)] {
    Array(works.filter { !$0.deleted }.compactMap { w in w.audio.map { (w.title, $0) } }.prefix(6))
  }
  var workbench: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack {
        Text(ui("工作台")).font(.title2.bold())
        Spacer()
        Button { bench = false } label: { Image(systemName: "xmark.circle.fill") }.buttonStyle(.plain)
      }
      Picker("", selection: $shelf) {
        ForEach(Array(["作品", "歌词", "参考曲", "音色", "风格"].enumerated()), id: \.offset) { index, name in
          Text(ui(name)).tag(index)
        }
      }.labelsHidden().pickerStyle(.segmented).onChange(of: shelf) { _, _ in
        auditionPath = ""
        itemName = ""
      }
      if !auditionPath.isEmpty { audio(auditionPath, "") }
      ScrollView {
        LazyVStack(alignment: .leading, spacing: 12) {
          if shelf == 0 {
            Button(ui("我的作品")) { bench = false; showingWorks = true }
            Text(ui("当前作品")).bold()
            Text(p.title).font(.title3)
            if !p.takes[6].isEmpty {
              Button(ui("最终混音")) { auditionPath = p.path(6, "专辑/01.mp3") }
            }
            ForEach(Array(p.candidates.enumerated().reversed()), id: \.element.id) { index, t in
              Button(ui("试听") + "  #\(index + 1)  ·  " + t.source) { auditionPath = t.id + "/01/song.wav" }
            }
            Divider()
            Text(ui("最近生成")).bold().task(id: s.versions.first) { await refreshWorks() }
            ForEach(recentAudio, id: \.1) { entry in
              Button { auditionPath = entry.1 } label: {
                Label(entry.0, systemImage: "play.circle").lineLimit(1)
              }.buttonStyle(.plain)
            }
            Text(ui("最近作品")).bold()
            ForEach(recentSongs, id: \.self) { url in
              Button(url.deletingPathExtension().lastPathComponent) { restore(url); bench = false }
                .buttonStyle(.plain).lineLimit(2)
            }
            DisclosureGroup(ui("历史版本")) {
              ForEach(s.versions, id: \.self) { url in
                Button(url.deletingPathExtension().lastPathComponent) { restore(url); bench = false }
                  .buttonStyle(.plain).lineLimit(2)
              }
            }
          } else if shelf == 4 { savedSounds } else { collection }
        }.disabled(locked)
      }
    }.padding(20).frame(width: 390).background(ink).shadow(color: .black.opacity(0.3), radius: 18)
      .alert(ui("重命名"), isPresented: $renaming) {
        TextField(ui("收藏名称（可选）"), text: $newName)
        Button(ui("取消"), role: .cancel) {}
        Button(ui("保存")) {
          var items = s.library
          if let index = items.firstIndex(where: { $0.id == renameItem?.id }) {
            items[index].name = newName
            do { try s.storeItems(items) } catch { s.error = error.localizedDescription }
          }
        }.disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
      }
  }
  var body: some View {
    HStack(spacing: 0) {
      sidebar
      Divider()
      if showingWorks {
        WorksView(studio: s, works: works, loading: loadingWorks, open: editWork) { showingWorks = false }
          .task(id: s.versions.first) { await refreshWorks() }
      } else {
      VStack(spacing: 0) {
        HStack {
          Text(quick ? ui("灵感模式") : (p.needsTitle ? ui("未命名作品") : p.title)).font(quick ? .title2.bold() : .headline).lineLimit(1)
          Spacer()
          Button { bench.toggle() } label: { Label(ui("工作台"), systemImage: "sidebar.right") }
          Button(ui("保存版本")) { s.snapshot() }.keyboardShortcut("s")
          Menu(ui("历史版本")) {
            ForEach(s.versions, id: \.self) { url in
              Button(url.deletingPathExtension().lastPathComponent) { restore(url) }
            }
          }.frame(width: 112)
        }.padding(22).disabled(locked)
        Divider()
        ScrollViewReader { reader in
          ScrollView {
            VStack(alignment: .leading, spacing: 17) {
              if quick { quickPage } else {
                Text(String(format: "%02d   /   10      •      ", position + 1) + ui(engines[i])).font(
                  .system(size: 12, weight: .bold, design: .monospaced)
                ).foregroundStyle(lime)
                Text(ui(steps[i])).font(.system(size: 34, weight: .bold))
                page
                if !p.ready && i > 1 { hint(i == 2 ? ui("请先写好歌词。") : (englishUI ? "Finish " + ui(steps[i-1]) + " first." : "需要先完成「" + steps[i - 1] + "」。")) }
              }
            }.frame(maxWidth: 800, alignment: .leading).padding(32).disabled(s.busy).id("lyricsTop")
          }.id(quick ? (showingIdea ? -1 : s.busy ? -2 : -3) : i)
          .onChange(of: lyricTool) { _, tool in
            if let tool { reader.scrollTo(tool, anchor: .top) }
            else if i == 1 { reader.scrollTo("lyricsTop", anchor: .top) }
          }
        }
        if quick && !showingIdea && p.takes[6].isEmpty && !locked {
          Divider()
          quickConfirm.frame(maxWidth: 800).padding(.horizontal, 32).padding(.vertical, 10)
        } else if !quick && i != 1 && i != 7 { workflowActions }
        Divider()
        HStack {
          if s.busy { ProgressView().controlSize(.small) }
          Text(
            s.info.isEmpty
              ? (quick && showingIdea ? ui("灵感模式") : "VerseDeck    /    " + ui(p.style) + "    ·    \(p.bpm) BPM    ·    " + clock(p.seconds))
              : ui(s.info))
          Spacer()
          Button(usage.isEmpty ? ui("用量与费用") : usage) { showUsage = true }
            .lineLimit(1).help(usage).popover(isPresented: $showUsage) { UsagePanel() }
          Button(ui("项目文件")) { NSWorkspace.shared.open(home) }.buttonStyle(.plain)
        }.foregroundStyle(.secondary).padding(16)
      }
      }
    }.overlay(alignment: .trailing) {
      if bench {
        ZStack(alignment: .trailing) {
          Color.black.opacity(0.14).onTapGesture { bench = false }
          workbench
        }
      }
    }.environment(\.locale, Locale(identifier: english ? "en" : "zh-Hans")).frame(minWidth: 960, minHeight: 760).background(ink).preferredColorScheme(p.isPop ? .light : .dark).tint(lime)
      .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in s.flush() }
      .onReceive(NotificationCenter.default.publisher(for: NSApplication.willResignActiveNotification)) { _ in s.flush() }
      .onDisappear { s.flush() }
      .onReceive(NotificationCenter.default.publisher(for: Notification.Name("VerseDeckUsage")).receive(on: RunLoop.main)) {
        usage = $0.object as? String ?? ""
      }
      .sheet(isPresented: $setup, onDismiss: {
        if openKeysAfterSetup { openKeysAfterSetup = false; keys = true }
      }) { SetupView { openKeysAfterSetup = true; setup = false }.preferredColorScheme(p.isPop ? .light : .dark) }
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
