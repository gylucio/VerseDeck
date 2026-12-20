import AVFoundation
import SwiftUI
import UniformTypeIdentifiers

let fm = FileManager.default
let root = Bundle.main.resourceURL!.appendingPathComponent("Engine")
let home = fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/VerseDeck Community")
let runtime = home.appendingPathComponent("Runtime")
let toolPath = fm.homeDirectoryForCurrentUser.path + "/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
let lime = Color(red: 0.78, green: 1, blue: 0.16)
let ink = Color(red: 0.056, green: 0.06, blue: 0.07)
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

struct Song: Codable {
  var albumTracks: [AlbumTrack]?
  var detailed: Bool?, polish: Bool?
  var theme: String?, signature: String?

  func template(album: Bool = false) -> Song {
    var q = Song()
    q.delivery = delivery
    q.direction = direction
    q.requests = requests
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
      q.includeCover = includeCover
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
  static var preferred: Song {
    guard let data = UserDefaults.standard.data(forKey: "artistProfile"),
          let profile = try? JSONDecoder().decode(Song.self, from: data) else { return Song() }
    return profile.template()
  }

  static var defaultArtist: String {
    let name = UserDefaults.standard.string(forKey: "defaultArtist")?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    return name.isEmpty ? "Independent" : name
  }
  static let requests = ["事件锐评", "黑色幽默", "玩梗反转", "双押和内押", "第一人称", "故事叙述", "走心抒情", "犀利反讽", "旋律副歌"]
  var title = "未命名作品", artist = Song.defaultArtist, story = "", brief = "", lyrics = ""
  var chat: String?, requests: Set<String>?
  var material: String {
    [story, (chat ?? "").isEmpty ? "" : "聊天记录（仅作素材）\n" + (chat ?? "")]
      .filter { !$0.isEmpty }.joined(separator: "\n")
  }
  var chosen: [String] {
    Self.requests.filter { $0 == "事件锐评" ? commentary == true : requests?.contains($0) == true }
  }
  var requirements: String {
    let items = chosen + [brief, signature ?? "", theme ?? ""].filter { !$0.isEmpty }
    return items.isEmpty ? "按题材自行选择合适的表达风格，尊重手动指定的曲风和参考" : items.joined(separator: "、")
  }
  var captionForEditing: String { caption }
  var genre: String { style == "AI 自选" ? "lyric-driven, freely styled" : style }

  var commentary: Bool?, comments: String?
  var reactions: [String] {
    guard commentary == true else { return [] }
    return (comments ?? "").split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
      .filter { !$0.isEmpty }
  }
  var outline: String?, review: String?
  var ratings: [String: [Int]]?
  var direction: Direction?
  var delivery: Delivery? = Delivery(Delivery.names.count - 1)
  var original: Bool?
  var doubling: Double?
  var blend: Double?, space: Double?, compression: Double?
  var choices: [Take]?
  var albumTitle: String?
  var includeCover: Bool?
  var hasCover: Bool { albumTitle != nil && includeCover == true }
  var legacy: Bool { !takes[6].isEmpty && fm.fileExists(atPath: path(6, "专辑/01.mp4")) }
  var timing: String?
  var palette = "lime"
  var style = "AI 自选", caption = ""
  var bpm = 93, seconds = 155, stage = 0
  var takes = Array(repeating: "", count: 8)
  var recording = "", personal = false, gain = 1.0
  mutating func clear(_ start: Int) {
    if start <= 2 {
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
  @Published var p = Song() { didSet { save() } }
  @Published var busy = false
  @Published var recording = false
  @Published var error = ""
  @Published var info = ""
  @Published var versions = [URL]()
  var recorder: AVAudioRecorder?
  var process: Process?
  let current = home.appendingPathComponent("current.json")
  let history = home.appendingPathComponent("Versions")
  init() {
    do {
      try fm.createDirectory(at: history, withIntermediateDirectories: true)
      refresh()
      if fm.fileExists(atPath: current.path) {
        p = try JSONDecoder().decode(Song.self, from: Data(contentsOf: current))
      }
    } catch { self.error = error.localizedDescription }
  }
  func save() {
    do { try JSONEncoder().encode(p).write(to: current, options: .atomic) } catch {
      self.error = error.localizedDescription
    }
  }
  func refresh() {
    versions = ((try? fm.contentsOfDirectory(at: history, includingPropertiesForKeys: nil)) ?? [])
      .filter { $0.pathExtension == "json" }.sorted { $0.lastPathComponent > $1.lastPathComponent }
  }
  func snapshot() {
    let fmt = DateFormatter()
    fmt.dateFormat = "yyMMdd HHmmss.SSS"
    let name =
      fmt.string(from: Date()) + " · " + p.title.prefix(30).replacingOccurrences(of: "/", with: "-")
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
      let q = try JSONDecoder().decode(Song.self, from: Data(contentsOf: url))
      snapshot()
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
  func run(_ batch: [Delivery] = [], revision: String = "", repair: (Double, Double, String)? = nil) {
    let i = p.stage
    guard (1...6).contains(i), !busy, !recording, p.ready else { return }
    let module = [1: "lyrics", 2: "music", 3: "audio", 4: p.original == true ? "core" : "voice"][i] ?? "core"
    guard ready(module), i != 4 || p.original == true || p.personal || ready("music") else {
      error = ui("请先在环境与模型中安装对应模块。测试音色还需要本地作曲。")
      return
    }
    snapshot()
    let dir = home.appendingPathComponent("Takes/" + UUID().uuidString)
    let log = dir.appendingPathComponent("engine.log")
    let task = Process()
    do {
      try fm.createDirectory(at: dir, withIntermediateDirectories: true)
      let settings = batch.first ?? p.delivery ?? Delivery()
      var input = try JSONSerialization.jsonObject(with: JSONEncoder().encode(p)) as! [String: Any]
      input["vocalPrompt"] = p.instructions(settings) + "; " + p.arrangement
      input["language"] = p.language
      input["englishPercent"] = p.english
      if i == 1 {
        input["story"] = revision.isEmpty ? p.material : p.material + "\n" + p.lyrics
        if !revision.isEmpty { input["revision"] = true }
        input["draftPrompt"] = Writing.draft.prompt(p, revision: revision)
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
          var q = self.p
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
            q.add(
              Take(
                id: dir.path, source: label, seconds: seconds, caption: q.caption,
                delivery: settings, direction: q.direction))
          } else {
            q.clear(i)
            q.takes[i] = dir.path
          }
          if i == 1 {
            q.review = nil
            q.lyrics =
              (try? String(contentsOf: dir.appendingPathComponent("draft.txt"), encoding: .utf8))
              ?? ""
          }
          self.p = q
          self.snapshot()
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
      info =
        i == 2
        ? "生成 " + settings.name + " · 含本版还剩 " + String(max(1, batch.count)) + " 版"
        : actions[i] + "中，请保持窗口开启"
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
  func download(_ name: String) {
    let src = file(p.path(6, name))
    let panel = NSSavePanel()
    panel.nameFieldStringValue =
      p.title.replacingOccurrences(of: "/", with: "-") + " · " + src.lastPathComponent
    panel.directoryURL = fm.urls(for: .downloadsDirectory, in: .userDomainMask).first
    if panel.runModal() == .OK, let dest = panel.url {
      do {
        try Data(contentsOf: src, options: .mappedIfSafe).write(to: dest, options: .atomic)
        NSWorkspace.shared.activateFileViewerSelecting([dest])
      } catch { self.error = error.localizedDescription }
    }
  }
}
