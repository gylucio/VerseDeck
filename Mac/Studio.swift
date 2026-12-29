import AVFoundation
import ImageIO
import CryptoKit
import SwiftUI
import UniformTypeIdentifiers

let fm = FileManager.default
let root = Bundle.main.resourceURL!.appendingPathComponent("Engine")
let home = fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/VerseDeck Community")
let runtime = home.appendingPathComponent("Runtime")
let toolPath = fm.homeDirectoryForCurrentUser.path + "/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
private func paletteColor(_ rap: NSColor, _ pop: NSColor) -> Color {
  Color(nsColor: NSColor(name: nil) { appearance in
    appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? rap : pop
  })
}
let lime = paletteColor(NSColor(srgbRed: 0.78, green: 1, blue: 0.16, alpha: 1),
                        NSColor(srgbRed: 0.69, green: 0.16, blue: 0.29, alpha: 1))
let ink = paletteColor(NSColor(srgbRed: 0.056, green: 0.06, blue: 0.07, alpha: 1),
                       NSColor(srgbRed: 1, green: 0.966, blue: 0.932, alpha: 1))
let onAccent = paletteColor(.black, .white)
let order = [0, 8, 1, 9, 2, 3, 4, 5, 6, 7]  // Keep saved audio stage indices stable.
let steps = ["创作素材", "歌词编辑", "生成与选曲", "人声分轨", "音色录制", "混音母带", "歌词与导出", "下载成品", "艺术方向", "编曲制作人"]
let icons = [
  "text.bubble", "pencil.line", "music.note.list", "waveform", "mic", "slider.horizontal.3",
  "rectangle.stack", "arrow.down.circle", "slider.horizontal.3", "pianokeys",
]
let actions = ["", "本地 AI 写词", "ACE-Step 生成一版", "分离人声和伴奏", "转换主唱音色", "渲染混音", "生成成品包", ""]
let engines = ["本机项目", "歌词创作", "原唱试听", "人声分离", "声音录制", "音频混合", "歌词校准", "本机导出", "风格参考", "编曲设计"]
func file(_ path: String) -> URL { URL(fileURLWithPath: path) }
func clock(_ n: Int) -> String { String(format: "%02d:%02d", n / 60, n % 60) }
struct AlbumTrack: Codable, Identifiable {
  let folder, title, artist: String
  var id: String { folder }
}

struct LyricPreferences: Codable {
  static let levels = ["忠于原作", "艺术改编", "主题升华", "自由联想"]
  static let guidance = [
    "保留人物关系、关键经过和结局，用新的歌词语言讲述。",
    "保留核心情节，允许调换顺序、改变视角、压缩对白。",
    "从故事里提炼一个矛盾或愿望，舍去无关情节，让听众想到自己。",
    "只取一个意象或情绪，自由发展新的表达，无需还原原故事。"
  ]
  static let styles = ["克制留白", "文学隐喻", "口语走心", "哲理思辨", "电影画面感", "细腻生活化", "虐心遗憾", "诗意浪漫", "反讽与反差"]
  static let writers = ["林夕", "黄伟文", "方文山", "李宗盛", "姚若龙", "葛大为", "易家扬"]
  static let techniques = ["借物写内心矛盾", "用反话揭开真心", "用画面串联隐喻", "用口语写人生转折", "用小动作写关系变化", "把关键的话留在句外", "用时空错位写思念"]
  var level = "主题升华"
  var styles: Set<String> = []
  var writers: Set<String> = []
  var guidance: String { Self.guidance[Self.levels.firstIndex(of: level) ?? 2] }
  var prompt: String {
    var result = "改编程度为" + level + "。" + guidance
    let tones = Self.styles.filter(styles.contains)
    let methods = Self.writers.indices.filter { writers.contains(Self.writers[$0]) }.map { Self.techniques[$0] }
    if !tones.isEmpty { result += "表达风格为" + tones.joined(separator: "、") + "。" }
    if !methods.isEmpty { result += "融合作词技法：" + methods.joined(separator: "、") + "。" }
    return result
  }
}

enum QuickMode: String, Codable, CaseIterable {
  case local, cloud, hybrid

  var label: String {
    switch self {
    case .local: return ui("本地")
    case .cloud: return ui("云端")
    case .hybrid: return ui("混合")
    }
  }
  var detail: String {
    switch self {
    case .local: return ui("本地 Qwen 写词，ACE-Step 作曲。素材留在本机，免费。")
    case .cloud: return ui("生成方案会把素材发送给 DeepSeek Pro，按用量计费。确认后才调用 Mureka 9.5 作曲，约 ¥1/首。")
    case .hybrid: return ui("素材发送给 DeepSeek Pro 写词，按用量计费。ACE-Step 在本机免费作曲。")
    }
  }
}

struct Song: Codable {
  var workID: String? = UUID().uuidString
  var createdAt: Date? = Date()
  var removed: Bool?
  var identity: String {
    if let workID { return workID }
    let name = needsTitle ? material + "\n" + lyrics : title
    let key = Data((artist + "\u{0}" + name).utf8)
    return "legacy|" + Data(SHA256.hash(data: key)).base64EncodedString()
  }
  mutating func inheritIdentity(_ source: Song) {
    workID = source.identity
    createdAt = source.createdAt
  }
  var lyricPreferences: LyricPreferences?
  var preferences: LyricPreferences { lyricPreferences ?? LyricPreferences() }
  var albumTracks: [AlbumTrack]?
  var detailed: Bool?, polish: Bool?
  var theme: String?, signature: String?

  func template(album: Bool = false) -> Song {
    var q = Song()
    q.delivery = delivery
    q.direction = direction
    q.requests = requests
    q.lyricPreferences = lyricPreferences
    q.signature = signature
    q.style = style
    q.bpm = bpm
    q.detailed = detailed
    q.polish = polish
    q.space = space
    q.gain = gain
    q.doubling = doubling
    q.compression = compression
    q.palette = palette
    if album {
      q.artist = artist
      q.theme = theme
      q.albumTitle = albumTitle
      q.coverPath = coverPath
      q.original = original
      q.personal = personal
      q.recording = recording
      q.blend = blend
      q.albumTracks = albumTracks
      if !takes[6].isEmpty {
        q.albumTracks = [AlbumTrack(folder: takes[6], title: title, artist: artist)] + (albumTracks ?? [])
      }
    }
    return q
  }
  static func preferred(pop: Bool) -> Song {
    if pop {
      if let data = UserDefaults.standard.data(forKey: "popProfile"),
         let profile = try? JSONDecoder().decode(Song.self, from: data), profile.isPop {
        return profile.template()
      }
      var q = Song()
      var d = Direction()
      d.pop = [:]
      d.form = 1
      q.direction = d
      q.bpm = 82
      q.detailed = true
      q.polish = true
      q.space = 26
      q.compression = 25
      return q
    }
    guard let data = UserDefaults.standard.data(forKey: "artistProfile"),
          let profile = try? JSONDecoder().decode(Song.self, from: data) else { return Song() }
    return profile.template()
  }

  static var defaultArtist: String {
    let name = UserDefaults.standard.string(forKey: "defaultArtist")?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    return name.isEmpty ? "Independent" : name
  }
  var requestOptions: [String] {
    isPop ? ["第一人称", "故事叙述", "走心抒情", "画面感", "对白入词", "回环意象", "留白收尾"] : Self.requests
  }
  static let requests = ["事件锐评", "黑色幽默", "玩梗反转", "双押和内押", "第一人称", "故事叙述", "走心抒情", "犀利反讽", "旋律副歌"]
  var title = "未命名作品", artist = Song.defaultArtist, story = "", brief = "", lyrics = ""
  var titleEdited: Bool?
  var needsTitle: Bool {
    title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || (title == "未命名作品" && titleEdited != true)
  }
  var titleGuide: String {
    needsTitle ? "根据核心意象或副歌原创一个简短、有辨识度的歌名。" : "固定歌名《\(title)》，请围绕这个歌名创作，不要改名。"
  }
  mutating func resolveTitle(_ suggestion: String = "") {
    guard needsTitle else { return }
    let name = suggestion.trimmingCharacters(in: .whitespacesAndNewlines)
    if !name.isEmpty && name.count <= 80 && !name.contains(where: \.isNewline) && name != "未命名作品" {
      title = name
      return
    }
    let hook = lyrics.range(of: #"(?im)^\s*\[(chorus|hook|副歌)[^\]]*\]"#, options: .regularExpression)
    let line = hook.flatMap { LineReview.lines(String(lyrics[$0.upperBound...])).first } ?? LineReview.lines(lyrics).first
    if let line { title = String(line.prefix(24)) }
  }
  mutating func applyDraft(_ text: String) {
    lyrics = text.trimmingCharacters(in: .whitespacesAndNewlines)
    var name = ""
    if let first = lyrics.split(whereSeparator: \.isNewline).first.map(String.init),
       let marker = first.range(of: #"(?i)^(?:\[(?:title|歌名|标题)\s*[:：]?\]?|(?:歌名|标题|title)\s*[:：]|(?=《.*》$))"#, options: .regularExpression) {
      name = String(first[marker.upperBound...]).trimmingCharacters(in: CharacterSet(charactersIn: " ：:《》]"))
      lyrics = String(lyrics.dropFirst(first.count)).trimmingCharacters(in: .whitespacesAndNewlines)
    }
    resolveTitle(name)
    review = nil
  }
  var chat: String?, requests: Set<String>?
  var material: String {
    [story, (chat ?? "").isEmpty ? "" : "聊天记录（仅作素材）\n" + (chat ?? "")]
      .filter { !$0.isEmpty }.joined(separator: "\n")
  }
  var chosen: [String] {
    requestOptions.filter { $0 == "事件锐评" ? commentary == true : requests?.contains($0) == true }
  }
  var requirements: String {
    let items = chosen + [brief, signature ?? "", theme ?? ""].filter { !$0.isEmpty }
    return items.isEmpty ? "按创作偏好写作，未指定的部分根据题材自选，尊重手动指定的曲风和参考" : items.joined(separator: "、")
  }
  var captionForEditing: String { caption }
  var genre: String { blendText(model: true) }

  var commentary: Bool?, comments: String?
  var reactions: [String] {
    guard commentary == true else { return [] }
    return (comments ?? "").split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
      .filter { !$0.isEmpty }
  }
  var inspiration: String?, quickTake: String?
  var quickMode: QuickMode?
  // Plans saved before mode selection used DeepSeek and Mureka.
  var planMode: QuickMode { quickMode ?? (inspiration == nil ? .local : .cloud) }
  var canResumeQuick: Bool { quickTake != nil && quickTake == takes[2] }
  var outline: String?, review: String?
  var ratings: [String: [Int]]?
  var direction: Direction?
  var delivery: Delivery? = Delivery(Delivery.names.count - 1)
  var original: Bool?
  var doubling: Double?
  var blend: Double?, space: Double?, compression: Double?
  var choices: [Take]?
  var albumTitle: String?
  var coverPath: String?
  var coverImage: String { coverPath ?? path(6, "专辑/cover.png") }
  var hasCover: Bool { fm.fileExists(atPath: coverImage) }
  var taggedExport: Bool { fm.fileExists(atPath: path(6, "专辑/01.flac")) }
  var legacy: Bool { !takes[6].isEmpty && fm.fileExists(atPath: path(6, "专辑/01.mp4")) }
  var timing: String?
  var palette = "lime"
  var style = "AI 自选", caption = ""
  var bpm = 93, seconds = 155, stage = 0
  var takes = Array(repeating: "", count: 8)
  var recording = "", personal = false, gain = 1.0
  mutating func clear(_ start: Int) {
    if start <= 2 {
      quickTake = nil
      choices = nil
      ratings = nil
    }
    if start <= 3 { timing = nil }
    for i in start...7 { takes[i] = "" }
  }
  func path(_ i: Int, _ name: String) -> String { takes[i].isEmpty ? "" : takes[i] + "/" + name }
  var ready: Bool {
    switch stage {
    case 0, 1, 7, 8, 9: return true
    case 2: return lyrics.split(separator: "\n").filter { !$0.hasPrefix("[") }.count >= 2
    default: return !takes[stage - 1].isEmpty
    }
  }
}
final class Studio: ObservableObject {
  private var deferredSave: DispatchWorkItem?
  private var editing = false
  @Published var p = Song() {
    didSet {
      if editing {
        deferredSave?.cancel()
        let task = DispatchWorkItem { [weak self] in self?.save() }
        deferredSave = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: task)
      } else { save() }
    }
  }
  func editText(_ song: Song) {
    editing = true
    p = song
    editing = false
  }
  func flush() {
    if deferredSave != nil { save() }
  }
  @Published var busy = false
  @Published var recording = false
  @Published var error = ""
  @Published var info = ""
  @Published var versions = [URL]()
  @Published var library = [LibraryItem]()
  let libraryIndex = home.appendingPathComponent("Library.json")
  var recorder: AVAudioRecorder?
  var process: Process?
  let current = home.appendingPathComponent("current.json")
  let history = home.appendingPathComponent("Versions")
  init() {
    do {
      try fm.createDirectory(at: history, withIntermediateDirectories: true)
      refresh()
      if fm.fileExists(atPath: current.path) {
        var saved = try JSONDecoder().decode(Song.self, from: Data(contentsOf: current))
        saved.workID = saved.identity
        p = saved
      }
      if fm.fileExists(atPath: libraryIndex.path) {
        library = try JSONDecoder().decode([LibraryItem].self, from: Data(contentsOf: libraryIndex))
      }
    } catch { self.error = error.localizedDescription }
  }
  func save() {
    deferredSave?.cancel()
    deferredSave = nil
    do { try JSONEncoder().encode(p).write(to: current, options: .atomic) } catch {
      self.error = error.localizedDescription
    }
  }
  func refresh() {
    versions = ((try? fm.contentsOfDirectory(at: history, includingPropertiesForKeys: nil)) ?? [])
      .filter { $0.pathExtension == "json" }.sorted { $0.lastPathComponent > $1.lastPathComponent }
  }
  func snapshot(_ version: Song? = nil) {
    flush()
    let p = version ?? self.p
    let fmt = DateFormatter()
    fmt.locale = Locale(identifier: "en_US_POSIX")
    fmt.dateFormat = "yyMMdd HHmmss.SSS"
    var now = Date()
    if let latest = versions.first.flatMap({ fmt.date(from: String($0.lastPathComponent.prefix(17))) }) {
      now = max(now, latest.addingTimeInterval(0.001))
    }
    let name =
      fmt.string(from: now) + " · " + (p.needsTitle ? "未命名作品" : p.title).prefix(30).replacingOccurrences(of: "/", with: "-")
      + " · " + steps[p.stage]
    do {
      try JSONEncoder().encode(p).write(
        to: history.appendingPathComponent(name + ".json"), options: .atomic)
      refresh()
      info = "版本已保留"
    } catch { self.error = error.localizedDescription }
  }
  func load(_ url: URL) {
    do {
      var q = try JSONDecoder().decode(Song.self, from: Data(contentsOf: url))
      q.workID = q.identity
      q.removed = nil
      snapshot()
      guard error.isEmpty else { return }
      p = q
      info = "已恢复版本"
    } catch { self.error = error.localizedDescription }
  }
  func importChat(_ url: URL) throws {
    var encoding = String.Encoding.utf8
    let text = try String(contentsOf: url, usedEncoding: &encoding)
      .trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty, !text.contains("\0") else {
      throw NSError(domain: "VerseDeck", code: 1, userInfo: [NSLocalizedDescriptionKey: "文件为空或无法读取，请导入文本聊天记录。"])
    }
    p.chat = [p.chat ?? "", text].filter { !$0.isEmpty }.joined(separator: "\n\n")
    info = "已导入 \(url.lastPathComponent) · \(text.count) 字"
  }
  func switchMode(pop: Bool) {
    guard p.isPop != pop, !busy, !recording else { return }
    snapshot()
    guard error.isEmpty else { return }
    var q = Song.preferred(pop: pop)
    q.inheritIdentity(p)
    q.coverPath = p.coverPath
    q.title = p.title
    q.titleEdited = p.titleEdited
    q.artist = p.artist
    q.story = p.story
    q.lyricPreferences = p.lyricPreferences ?? q.lyricPreferences
    q.chat = p.chat
    q.lyrics = p.lyrics
    if p.inspiration != nil {
      q.quickMode = p.planMode
      q.inspiration = ui("已切换音乐类型，原歌词和配器已保留，请确认新的曲风与唱法。")
      q.caption = p.caption
      var d = q.design
      d.lead = p.design.lead
      d.arc = p.design.arc
      d.instruments = p.design.instruments
      d.english = p.design.english
      q.direction = d
    }
    q.seconds = p.seconds
    q.recording = p.recording
    q.theme = p.theme
    q.stage = 8
    p = q
    info = englishUI ? "Original saved in History. Review the new style." : "原版已存入历史版本，素材和歌词已带入，请重新选曲。"
  }
  func run(_ batch: [Delivery] = [], revision: String = "", automatic: Bool = false, localPlan: Song? = nil,
           repair: (Double, Double, String)? = nil, coverUpdate: Song? = nil) {
    let i = coverUpdate == nil ? (localPlan ?? p).stage : 6
    guard (1...6).contains(i), !busy, !recording, coverUpdate != nil || p.ready else { return }
    if coverUpdate == nil && i > 1 && p.needsTitle { p.resolveTitle() }
    let p = coverUpdate ?? localPlan ?? self.p
    let module = [1: "lyrics", 2: "music", 3: "audio", 4: p.original == true ? "core" : "voice"][i] ?? "core"
    guard ready(module), i != 4 || p.original == true || p.personal || ready("music") else {
      error = ui("请先在环境与模型中安装对应模块。测试音色还需要本地作曲。")
      return
    }
    if coverUpdate == nil { snapshot() }
    let dir = home.appendingPathComponent("Takes/" + UUID().uuidString)
    let log = dir.appendingPathComponent("engine.log")
    let task = Process()
    do {
      try fm.createDirectory(at: dir, withIntermediateDirectories: true)
      let settings = batch.first ?? p.delivery ?? Delivery()
      var input = try JSONSerialization.jsonObject(with: JSONEncoder().encode(p)) as! [String: Any]
      if coverUpdate != nil {
        input["stage"] = 6
        input["replaceCover"] = true
      }
      input["vocalPrompt"] = p.instructions(settings) + "; " + p.arrangement
      input["language"] = p.language
      input["isPop"] = p.isPop
      input["englishPercent"] = p.english
      if i == 1 {
        input["story"] = revision.isEmpty ? p.material : p.material + "\n" + p.lyrics
        if !revision.isEmpty { input["revision"] = true }
        if localPlan != nil && p.isPop && p.seconds <= 45 && p.design.form == 1 {
          let n = p.popLineBudget
          input["draftPrompt"] = """
            写一段能在 \(p.seconds) 秒内唱完的原创流行歌词。\(p.titleGuide)\(p.languageGuide)
            \(p.genre)，\(p.bpm) BPM。\(p.preferences.prompt)
            素材和写作要求如下，聊天只用作素材。
            \(p.material)
            用具体动作写出人物的心思。尊重素材指定的结尾原句，不提前揭晓。每句尽量六到十个字。
            严格按以下结构只写 \(n) 行歌词，不要解释、编号或重复段落。
            \(p.needsTitle ? "首行 [Title] 加歌名。" : "")
            [Verse] 下写 \(n/2) 行，[Chorus] 下写 \(n-n/2) 行，然后结束。标签单独占行。
            """
        } else {
          input["draftPrompt"] = Writing.draft.prompt(p, revision: revision)
        }
      }
      if i == 2 {
        input["style"] = p.genre
        if let (start, end, note) = repair {
          input["repair"] = [start, end, note] as [Any]
        }
      }
      try JSONSerialization.data(withJSONObject: input).write(
        to: dir.appendingPathComponent("request.json"))
      fm.createFile(atPath: log.path, contents: nil)
      let handle = try FileHandle(forWritingTo: log)
      task.executableURL = runtime.appendingPathComponent(".venv/bin/python")
      task.currentDirectoryURL = root
      task.arguments = ["deck.py", dir.path]
      var env = ProcessInfo.processInfo.environment
      env["PATH"] = toolPath
      env["VERSEDECK_RUNTIME"] = runtime.path
      env["PYTHONDONTWRITEBYTECODE"] = "1"
      env["HF_HUB_OFFLINE"] = "1"
      task.environment = env
      task.standardOutput = handle
      task.standardError = handle
      task.terminationHandler = { proc in
        DispatchQueue.main.async {
          self.busy = false
          self.process = nil
          if proc.terminationStatus != 0 {
            let detail = (try? String(decoding: Data(contentsOf: log), as: UTF8.self)) ?? ""
            self.error = String(detail.suffix(400)) + "\n" + log.path
            self.info = "未完成，保留上次结果"
            return
          }
          if var updated = coverUpdate {
            updated.takes[6] = dir.path
            self.snapshot(updated)
            guard self.error.isEmpty else { return }
            if self.p.identity == updated.identity { self.p = updated }
            self.info = ui("封面已更新，原版保留在历史版本中。")
            return
          }
          var q = localPlan ?? self.p
          if i == 2 {
            let song = dir.appendingPathComponent("01/song.wav")
            guard let duration = try? AVAudioPlayer(contentsOf: song).duration else {
              self.error = "本地音频解码失败，已保留文件 " + song.path
              return
            }
            let seconds =
              abs(duration - Double(q.seconds)) <= Double(q.seconds) * 0.04
              ? q.seconds : Int(duration.rounded())
            let label = repair.map { String(format: "局部重做 %.1f–%.1f 秒", $0.0, $0.1) } ?? "ACE-Step"
            let take = Take(id: dir.path, source: label, seconds: seconds, caption: q.caption,
                            delivery: settings, direction: q.direction)
            q.add(take, automatic: automatic)
          } else {
            q.clear(i)
            q.takes[i] = dir.path
          }
          if i == 1 {
            guard let draft = try? String(contentsOf: dir.appendingPathComponent("draft.txt"), encoding: .utf8) else {
              self.error = ui("未读取到歌词，已保留原稿。")
              return
            }
            q.applyDraft(draft)
            if localPlan != nil {
              guard q.validQuickLyrics else {
                self.error = ui("方案格式或歌词不完整，已保留原作品。")
                return
              }
              q.stage = 2
              q.inspiration = ui("歌词由本地 Qwen 生成，可直接修改。确认后自动作曲、分轨、混音并导出。")
            }
          }
          self.p = q
          self.snapshot()
          if automatic { self.continueProduction(); return }
          if localPlan != nil { self.info = ui("请确认方案和歌词"); return }
          if i == 2 && batch.count > 1 {
            self.run(Array(batch.dropFirst()))
            return
          }
          self.info = i == 1 ? "歌词已生成，可直接编辑" : "已完成 · 可以试听或继续修改"
        }
      }
      try task.run()
      process = task
      busy = true
      info = localPlan != nil ? ui("本地 Qwen 正在写词…") :
        automatic && i == 2 ? ui("ACE-Step 正在本机作曲…") :
        coverUpdate != nil ? ui("正在更新封面…") :
        i == 2
        ? "生成 " + settings.name + " · 含本版还剩 " + String(max(1, batch.count)) + " 版"
        : actions[i] + "中，请保持窗口开启"
    } catch { self.error = error.localizedDescription }
  }
  func applyCover(_ data: Data?, to song: Song) {
    guard !busy, !recording else { return }
    var q = song
    q.workID = song.identity
    snapshot(song)
    guard error.isEmpty else { return }
    do {
      if let data {
        let folder = home.appendingPathComponent("Covers")
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(UUID().uuidString + ".png")
        try data.write(to: url, options: .atomic)
        q.coverPath = url.path
      } else {
        q.coverPath = nil
      }
      if !q.takes[6].isEmpty {
        run(coverUpdate: q)
      } else {
        snapshot(q)
        if error.isEmpty && p.identity == q.identity { p = q }
      }
    } catch { self.error = error.localizedDescription }
  }
  func mic() {
    if recording {
      recorder?.stop()
      recording = false
      if let r = recorder {
        p.recording = r.url.path
        p.clear(4)
      }
      recorder = nil
      info = "录音已存到本机"
      return
    }
    busy = true
    NotificationCenter.default.post(name: Notification.Name("VerseDeckPlayback"), object: nil)
    AVCaptureDevice.requestAccess(for: .audio) { ok in
      DispatchQueue.main.async {
        self.busy = false
        guard ok else {
          self.error = "请在系统设置的隐私与安全性中允许 VerseDeck 使用麦克风"
          return
        }
        do {
          let url = home.appendingPathComponent(UUID().uuidString + ".wav")
          let r = try AVAudioRecorder(
            url: url,
            settings: [
              AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 44100,
              AVNumberOfChannelsKey: 1, AVLinearPCMBitDepthKey: 16,
            ])
          guard r.record() else {
            self.error = "麦克风未能启动"
            return
          }
          self.recorder = r
          self.recording = true
          self.info = "正在录音"
        } catch { self.error = error.localizedDescription }
      }
    }
  }
  func download(_ name: String, song: Song? = nil, audio: String? = nil) {
    let p = song ?? self.p
    let src = file(audio ?? p.path(6, name))
    let panel = NSSavePanel()
    let credit = (p.artist + " - " + p.title).replacingOccurrences(of: "/", with: "-")
      .replacingOccurrences(of: ":", with: "-")
    let suffix = ["01.mp3", "01.wav", "01.flac", "01.lrc"].contains(src.lastPathComponent)
      ? "." + src.pathExtension : " · " + src.lastPathComponent
    panel.nameFieldStringValue = String(credit.prefix(60)) + suffix
    panel.directoryURL = fm.urls(for: .downloadsDirectory, in: .userDomainMask).first
    if panel.runModal() == .OK, let dest = panel.url {
      do {
        try Data(contentsOf: src, options: .mappedIfSafe).write(to: dest, options: .atomic)
        NSWorkspace.shared.activateFileViewerSelecting([dest])
      } catch { self.error = error.localizedDescription }
    }
  }
}

struct LibraryItem: Codable, Identifiable {
  var id = UUID()
  var name: String
  let kind: Int
  var text = ""
  var audio = ""
  var url: URL { home.appendingPathComponent("Library").appendingPathComponent(audio) }
}

extension Studio {
  func storeItems(_ items: [LibraryItem]) throws {
    try JSONEncoder().encode(items).write(to: libraryIndex, options: .atomic)
    library = items
  }
  func collect(_ kind: Int, name: String, text: String = "", audio: URL? = nil) throws {
    var item = LibraryItem(name: name, kind: kind, text: text)
    if let audio {
      let player = try AVAudioPlayer(contentsOf: audio)
      guard player.duration > 0 else { throw CloudError(ui("播放失败")) }
      item.audio = item.id.uuidString + "." + audio.pathExtension
      try fm.createDirectory(at: item.url.deletingLastPathComponent(), withIntermediateDirectories: true)
      try fm.copyItem(at: audio, to: item.url)
    }
    try storeItems([item] + library)
  }
}

struct Work: Identifiable {
  let song: Song
  let version: URL?
  var created: Date
  let audio: String?
  let finished: Bool
  var id: String { song.identity }
  var title: String { song.needsTitle ? ui("未命名作品") : song.title }
  var album: Bool { song.albumTitle != nil }
  var deleted: Bool { song.removed == true }
  var cover: String { song.coverImage }

  private static let cache: NSCache<NSURL, AnyObject> = {
    let c = NSCache<NSURL, AnyObject>()
    c.totalCostLimit = 16 * 1024 * 1024
    return c
  }()
  static func catalog(_ current: Song, versions: [URL]) async -> [Work] {
    await Task.detached(priority: .utility) {
      var result = [Work](), index = [String: Int]()
      let decoder = JSONDecoder()
      let fmt = DateFormatter()
      fmt.locale = Locale(identifier: "en_US_POSIX")
      fmt.dateFormat = "yyMMdd HHmmss.SSS"
      func append(_ q: Song, _ url: URL?) {
        guard q.takes.count >= 8, steps.indices.contains(q.stage), Direction.forms.indices.contains(q.design.form) else { return }
        let key = q.identity
        if let i = index[key], result[i].song.createdAt != nil { return }
        let date = q.createdAt ?? url.flatMap { fmt.date(from: String($0.lastPathComponent.prefix(17))) } ?? Date()
        if let i = index[key] {
          result[i].created = min(result[i].created, date)
          return
        }
        guard !q.needsTitle || !q.material.isEmpty || !q.lyrics.isEmpty || !q.candidates.isEmpty || q.albumTitle != nil || !q.takes[6].isEmpty else { return }
        let final = q.path(6, "专辑/01.mp3")
        var files = [final, q.path(6, "专辑/01.wav"), q.path(5, "专辑/01.wav"), q.path(2, "01/song.wav")]
        files += q.candidates.reversed().map { $0.id + "/01/song.wav" }
        let path = files.first { !$0.isEmpty && fm.fileExists(atPath: $0) }
        index[key] = result.count
        result.append(Work(song: q, version: url, created: date, audio: path,
                           finished: path != nil && (path == final || path == files[1])))
      }
      append(current, nil)
      for url in versions {
        if let cached = cache.object(forKey: url as NSURL) as? Song {
          append(cached, url)
          continue
        }
        guard let data = try? Data(contentsOf: url), let q = try? decoder.decode(Song.self, from: data) else { continue }
        cache.setObject(q as AnyObject, forKey: url as NSURL, cost: data.count)
        append(q, url)
      }
      return result
    }.value
  }
}

extension Studio {
  func updateWork(_ work: Work, name: String? = nil, removed: Bool = false) {
    var q = work.song
    q.workID = work.id
    q.createdAt = work.created
    q.removed = removed
    if let name {
      q.title = name
      q.titleEdited = true
    }
    if p.identity == work.id {
      snapshot()
      guard error.isEmpty else { return }
    }
    snapshot(q)
    guard error.isEmpty else { return }
    if p.identity == work.id { p = removed ? Song.preferred(pop: q.isPop) : q }
  }
}
