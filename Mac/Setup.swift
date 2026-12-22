import SwiftUI

func ready(_ name: String) -> Bool {
  let files = ["music": [".ace/build/ace-lm", ".ace/build/ace-synth"],
               "audio": [".voice/bin/python"], "voice": [".voice/bin/python", ".seed-vc/openrap_metal.py"]]
  return ([".venv/bin/python", "." + name + "-ready"] + (files[name] ?? [])).allSatisfy {
    fm.fileExists(atPath: runtime.appendingPathComponent($0).path)
  }
}

struct SetupView: View {
  var configure: () -> Void = {}
  @State private var route = 0
  @Environment(\.dismiss) private var dismiss
  @State private var running = false
  @State private var output = ""
  @State private var state = ""
  private let modules = [
    ("core", "基础环境", "Core", "Python 3.11 · uv · FFmpeg"),
    ("lyrics", "本地写词", "Lyrics", "Qwen3 · MLX"),
    ("music", "作曲与局部重做", "Music & repair", "ACE-Step · Metal"),
    ("audio", "分轨与歌词对齐", "Stems & timing", "HTDemucs · Whisper"),
    ("voice", "换声（含分轨）", "Voice & stems", "Seed-VC · RMVPE")
  ]

  func run(_ name: String) {
    running = true
    output = ""
    state = name
    Task {
      do {
        let status = try await Task.detached {
          try fm.createDirectory(at: runtime, withIntermediateDirectories: true)
          let task = Process(), pipe = Pipe()
          task.executableURL = file("/bin/bash")
          task.arguments = [root.appendingPathComponent("setup.sh").path, name]
          task.environment = ["HOME": fm.homeDirectoryForCurrentUser.path, "PATH": toolPath,
                              "VERSEDECK_RUNTIME": runtime.path, "LANG": "en_US.UTF-8"]
          task.standardOutput = pipe
          task.standardError = pipe
          try task.run()
          while true {
            let data = pipe.fileHandleForReading.availableData
            if data.isEmpty { break }
            let line = String(decoding: data, as: UTF8.self)
              .replacingOccurrences(of: fm.homeDirectoryForCurrentUser.path, with: "~")
            await MainActor.run { output = String((output + line).suffix(1800)) }
          }
          task.waitUntilExit()
          return task.terminationStatus
        }.value
        state = status == 0 ? ui("完成") : ui("未完成，请检查下方输出并重试")
      } catch { state = error.localizedDescription }
      running = false
    }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        Text(ui("环境与模型")).font(.title.bold())
        Spacer()
        }
      Picker(ui("使用方式"), selection: $route) {
        Text(ui("云端作曲")).tag(0)
        Text(ui("全本地制作")).tag(1)
        Text(ui("仅浏览")).tag(2)
      }.pickerStyle(.segmented)
      if route == 0 {
        Text(ui("安装分轨与歌词对齐（已含基础环境），再配置写词和作曲密钥。"))
        HStack {
          Button(ui("安装云端制作环境")) { run("audio") }
          Button(ui("配置密钥")) { configure() }
        }
      } else {
        Text(ui(route == 1 ? "依次安装本地写词、作曲和分轨。需要本人音色时再安装换声。" : "点击进入工作室即可浏览和编辑，无需密钥。"))
      }
      Text(ui("安装将联网下载依赖和模型，缺少 uv 或 FFmpeg 时使用 Homebrew。每项包含基础环境。仅检查不会下载。"))
        .fixedSize(horizontal: false, vertical: true)
      ForEach(modules, id: \.0) { item in
        HStack {
          Image(systemName: ready(item.0) ? "checkmark.circle.fill" : "circle").foregroundStyle(lime)
          Text(englishUI ? item.2 : item.1).frame(width: 150, alignment: .leading)
          Text(item.3).foregroundStyle(.secondary)
          Spacer()
          Button(ui(ready(item.0) ? "检查并修复" : "安装")) { run(item.0) }
        }
      }
      HStack {
        if running { ProgressView().controlSize(.small) }
        Text(state)
        Spacer()
        Link("Homebrew", destination: URL(string: "https://brew.sh/")!)
      }
      ScrollView {
        Text(String(output.suffix(680))).font(.caption.monospaced()).textSelection(.enabled)
          .frame(maxWidth: .infinity, alignment: .leading)
      }.frame(height: 84).padding(10).background(Color.primary.opacity(0.08))
      HStack {
        Button(ui("重新检测")) { run("check") }
        Spacer()
        Button(ui("进入工作室")) { dismiss() }.keyboardShortcut(.defaultAction)
      }
    }.disabled(running).padding(26).frame(width: 600)
      .interactiveDismissDisabled(running).tint(lime)
      .onAppear { run("check") }
  }
}

var englishUI: Bool { UserDefaults.standard.bool(forKey: "englishUI") }
private let translations: [String: String] = {
  guard let url = Bundle.main.url(forResource: "English", withExtension: "json"),
    let data = try? Data(contentsOf: url) else { return [:] }
  return (try? JSONDecoder().decode([String: String].self, from: data)) ?? [:]
}()
func ui(_ key: String) -> String {
  englishUI ? translations[key] ?? key : key
}
struct LanguageSwitch: View {
  @AppStorage("englishUI") var english: Bool = false
  var body: some View {
    Picker("Language", selection: $english) {
      Text("中文").tag(false)
      Text("English").tag(true)
    }.labelsHidden().pickerStyle(.segmented).frame(width: 154)
  }
}
