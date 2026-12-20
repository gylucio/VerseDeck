import SwiftUI

struct Artist: Decodable, Identifiable {
  struct Track: Decodable, Identifiable {
    let title, credit, url: String
    let id: Int
    let net: Int?
    func link(_ name: String) -> URL {
      if let net { return URL(string: "https://music.163.com/song?id=\(net)")! }
      let term =
        (name + " " + (title.components(separatedBy: " (").first ?? title)).addingPercentEncoding(
          withAllowedCharacters: .alphanumerics) ?? ""
      return URL(string: "https://music.163.com/#/search/m/?s=\(term)&type=1")!
    }
  }
  let name, words, rhyme, flow, hook, rhythm, chorus, beat: String
  let beatChinese: String?
  let songs: [Track]
  var id: String { name }
  static let catalog: [Artist] = {
    guard let data = try? Data(contentsOf: root.appendingPathComponent("Artists.json")) else {
      return []
    }
    return (try? JSONDecoder().decode([Artist].self, from: data)) ?? []
  }()
}

struct Direction: Codable, Equatable {
  static let parts = ["写词", "押韵", "Flow", "副歌", "编曲"]
  static let forms = ["自由设计", "经典主副歌", "无副歌", "中途换拍", "层层推进", "极简", "电影叙事", "实验拼贴", "即兴现场", "双篇章"]
  static let descriptions = [
    "按内容调整段落长短，避免重复同一套循环。", "主歌推进故事，副歌重复时稍作变化。",
    "连续主歌，靠节奏和叙事推进，不设固定副歌。", "唱到中段切换节奏和鼓点。",
    "乐器一层层加入，最后达到高潮。", "鼓点稀疏，给人声留空间。",
    "用环境音串起不同场景，像电影转场。", "打散节拍，穿插突然停顿和切换。",
    "保持一段现场伴奏，唱法松弛自由。", "前后两段形成对比，结尾呼应开头。"
  ]
  static let schemes = [
    "vary section lengths, avoid stock loops", "verse and evolving refrain",
    "continuous verses, no chorus", "beat switch halfway, change drum pattern",
    "build layers to a final peak", "negative space and sparse drums",
    "scene changes, ambient transitions", "broken meter, sudden cuts",
    "one live loop, loose phrasing", "two contrasting movements and a reprise",
  ]
  static let modes = ["自然表达", "商业流行", "技术流", "自由创作", "实验性", "即兴感"]
  static let methods = [
    "口语长短句，允许插话", "清晰起伏，保留易记短句", "内押、跨行多押和变速", "让素材决定段落，允许不押韵", "切换人物和视角，尝试独白", "允许重复、自我打断和临场反问",
  ]
  static let switches = ["中英互押", "跨语双押", "英文金句", "英文副声", "英文句尾", "英文主歌", "英文副歌", "句内切换"]
  static let levels = ["保守", "平衡", "大胆", "实验"]
  static let beats = ["tight pocket, clean recurring motif", "signature riff with drum variations",
    "genre crossover, beat switch and call-response", "found sounds, broken beats and abrupt cuts"]
  static let pens = ["押韵密度", "玩梗程度", "攻击性", "抽象程度"]
  static let tricks = ["双押", "多押", "内押"]
  var pen: [String: Int]?, rhymes: Set<String>?
  var creativity: Int?, samples: String?, fusion: String?
  var level: Int {
    if let creativity, Self.levels.indices.contains(creativity) { return creativity }
    return weights["SASIOVERLORD"] == nil ? 1 : 2
  }
  var weights: [String: Int] = [:], overrides: [String: String] = [:]
  var freedom = 65, mode = 0, form = 0, english: Int?
  var switches: Set<String> = ["中英互押"]
  var register = "日常口语", instruments = "", arc = "", sections: [String: String] = [:]
  var languages: [String: Int] = [:]
  var selected: [Artist] {
    Artist.catalog.filter { weights[$0.name] != nil }.sorted {
      (weights[$0.name] ?? 0) > (weights[$1.name] ?? 0)
    }
  }
  var shares: [String: Int] {
    let total = max(1, weights.values.reduce(0, +))
    var sum = 0
    var last = 0
    var result = [String: Int]()
    for a in selected {
      sum += weights[a.name] ?? 0
      let next = Int((Double(100 * sum) / Double(total)).rounded())
      result[a.name] = next - last
      last = next
    }
    return result
  }
  var summary: String {
    let percents = shares
    return selected.map { "\($0.name) \(percents[$0.name] ?? 0)%" }.joined(separator: "  /  ")
  }
  mutating func remove(_ name: String) {
    weights[name] = nil
    overrides = overrides.filter { $0.value != name }
  }
  func mix(_ role: String, _ key: KeyPath<Artist, String>) -> String {
    if let artist = selected.first(where: { $0.name == overrides[role] }) {
      return artist[keyPath: key]
    }
    let percents = shares
    return selected.map { "\(percents[$0.name] ?? 0)% \($0[keyPath:key])" }.joined(separator: ", ")
  }
  var writing: String {
    var parts = [
      Self.methods[mode], "自由度\(freedom)/100，越高越允许断句、转场和结构突变", "结构采用" + Self.forms[form],
    ]
    for (role, key) in zip(Self.parts, [\Artist.words, \.rhyme, \.flow, \.hook, \.beat])
    where !selected.isEmpty && !(form == 2 && role == "副歌") {
      parts.append(role + " " + mix(role, key))
    }
    parts.append("按发音自然落韵，避免套话、机械排比、硬凑韵脚和强行升华")
    for key in Self.pens {
      if let n = pen?[key] { parts.append(key + " " + String(n) + "/100，0 为关闭") }
    }
    let techniques = Self.tricks.filter { rhymes?.contains($0) == true }
    if pen?["押韵密度"] != 0 && !techniques.isEmpty { parts.append("优先使用" + techniques.joined(separator: "、")) }
    if !arc.isEmpty { parts.append(arc) }
    return parts.joined(separator: "。")
  }
  static let ideas = [
    ("错位放克", "swung funk breaks, muted horn answers, bass alone at the turn"),
    ("倒放八音盒", "reversed music box, stuttering hats, half-time reprise"),
    ("街头现场", "footstep percussion, handclaps, a cappella pause before last verse"),
    ("弦乐碎拍", "pizzicato ostinato, chopped breaks, final motif in low strings"),
    ("车库跳拍", "two-step garage, rubber bass, pitched voice chops answering the lead"),
    ("极简留白", "syncopated rim clicks, isolated low keys, sudden one-bar silence")
  ]
  var idea: Int?
  var production: String {
    var parts = [Self.schemes[form], Self.beats[level]]
    if let idea, Self.ideas.indices.contains(idea) { parts.append(Self.ideas[idea].1) }
    if let fusion, !fusion.isEmpty { parts.append("fusion: " + fusion) }
    if let samples, !samples.isEmpty { parts.append("sample texture: " + samples) }
    if !selected.isEmpty {
      parts += ["flow " + mix("Flow", \.rhythm), "beat " + mix("编曲", \.beat)]
      if form != 2 { parts.append("hook " + mix("副歌", \.chorus)) }
    }
    if level >= 2 && freedom > 75 { parts.append("unexpected rests and transitions") }
    if level <= 1 && freedom < 30 { parts.append("regular phrasing, steady arrangement") }
    return (parts + [instruments, arc]).filter { !$0.isEmpty }.joined(separator: "; ")
  }
}

extension Song {
  static func sectionLabel(_ key: String) -> String {
    let labels = ["Verse":"主歌", "Chorus":"副歌", "Hook":"记忆段", "Intro":"前奏",
                  "Outro":"尾奏", "Break":"间奏", "Bridge":"过渡段", "Pre-Chorus":"副歌前段"]
    let fields = key.split(separator: " ", maxSplits: 1)
    guard let first = fields.first, let label = labels[String(first)] else { return key }
    return label + " " + fields.dropFirst().joined()
  }
  static let styles = ["AI 自选", "Boom Bap", "Trap", "Jazz Rap", "Drill", "Lo-Fi"]
  static func styleLabel(_ key: String) -> String {
    let names = ["根据歌词选曲风", "复古鼓点，适合叙事", "重低音，节奏有弹性", "爵士律动，松弛摇摆", "暗冷滑音，紧张有冲劲", "柔和旧唱片感，适合独白"]
    guard let i = styles.firstIndex(of: key) else { return key }
    if englishUI { return ui(key) }
    return key + " · " + names[i]
  }
  var design: Direction { direction ?? Direction() }
  var english: Int { design.english ?? delivery?.values[7] ?? 0 }
  var language: String {
    if sections.contains(where: { (design.languages[$0] ?? english) != english }) {
      return "Mandarin and English"
    }
    return english == 0 ? "Mandarin Chinese" : english == 100 ? "English" : "Mandarin and English"
  }
  var languageGuide: String {
    let d = design
    var lines = [english == 100 ? "纯英文" : english == 0 ? "纯中文" : "英文约\(english)%，其余中文"]
    if sections.contains(where: { d.languages[$0] != nil }) {
      lines[0] = "未指定段落" + lines[0] + "，分段优先"
    }
    if language == "Mandarin and English" {
      let choices = Direction.switches.filter {
        d.switches.contains($0) && !(d.form == 2 && $0 == "英文副歌")
      }
      lines += [d.register, choices.joined(separator: "、"), "按读音押韵，语言切换服务语义，不用无意义英文凑数"]
    } else if english == 100 {
      lines.append(d.register)
    }
    for k in sections { if let n = d.languages[k] { lines.append("\(k) 英文\(n)%") } }
    return lines.joined(separator: "，")
  }
  var arrangement: String {
    let d = design
    var lines = [d.production]
    if let theme, !theme.isEmpty { lines.append("album motif " + theme) }
    for k in sections {
      if let s = d.sections[k], !s.isEmpty { lines.append(k + " " + s) }
      if let n = d.languages[k] { lines.append(k + " English \(n)%") }
    }
    return lines.joined(separator: "; ")
  }
  var languageConflict: Bool {
    let incompatible =
      language == "Mandarin Chinese"
      ? ["english only", "纯英文"] : ["no english", "mandarin only", "纯中文"]
    return incompatible.contains { caption.localizedCaseInsensitiveContains($0) }
  }
  var musicPrompt: String {
    let main = "\(language) \(genre) rap, \(bpm) BPM, \(seconds) seconds"
    return [main, instructions(delivery ?? Delivery()), arrangement, caption].filter { !$0.isEmpty }
      .joined(separator: "; ")
  }
}

struct ArtistPanel: View {
  @Binding var d: Direction
  @State private var region = 0
  @State private var query = ""
  @State private var preset = ""
  @AppStorage("artistMixes") private var saved = Data()
  private var presets: [String: Direction] {
    (try? JSONDecoder().decode([String: Direction].self, from: saved)) ?? [:]
  }
  private var filtered: [Artist] {
    let q = query.trimmingCharacters(in: .whitespaces)
    return Artist.catalog.enumerated().filter { i, a in
      if !q.isEmpty {
        return
          ([a.name, a.words, a.flow, a.rhyme, a.beat] + a.songs.flatMap { [$0.title, $0.credit] })
          .joined(separator: " ").localizedCaseInsensitiveContains(q)
      }
      return region == 0 ? i < 9 : region == 1 ? i >= 9 : d.weights[a.name] != nil
    }.map(\.element)
  }
  private func save(_ name: String, _ value: Direction?) {
    var list = presets
    list[name] = value
    if let data = try? JSONEncoder().encode(list) { saved = data }
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Label((englishUI ? "Blend" : "风格混合") + "  ·  \(d.selected.count) / 4", systemImage: "slider.horizontal.3").bold()
        Spacer()
        Button(ui("随机组合")) {
          d.weights = Dictionary(
            uniqueKeysWithValues: Artist.catalog.shuffled().prefix(3).map {
              ($0.name, Int.random(in: 15...80))
            })
          d.overrides = [:]
        }
        Button(ui("清空参考")) {
          d.weights = [:]
          d.overrides = [:]
        }.disabled(d.weights.isEmpty)
      }
      if d.selected.isEmpty {
        Text(ui("选择 1 到 4 位艺人，组合写法、节奏和编曲。音色仍在录音页选择。")).foregroundStyle(.secondary)
      }
      ForEach(Artist.catalog.filter { d.weights[$0.name] != nil }) { a in
        HStack {
          Text(a.name).bold().lineLimit(1).minimumScaleFactor(0.78).frame(
            width: 156, alignment: .leading)
          Slider(
            value: Binding(
              get: { Double(d.weights[a.name] ?? 1) }, set: { d.weights[a.name] = Int($0) }),
            in: 1...100, step: 1)
          Text("\(d.shares[a.name] ?? 0)%").monospacedDigit().foregroundStyle(lime).frame(width: 52)
          Button {
            d.remove(a.name)
          } label: {
            Image(systemName: "xmark.circle")
          }.buttonStyle(.plain)
        }
      }
      if !d.weights.isEmpty {
        DisclosureGroup(ui("分项指定 · 选中的艺人可单独负责某一项")) {
          ForEach(Direction.parts, id: \.self) { role in
            Picker(
              role,
              selection: Binding(
                get: { d.overrides[role] ?? "" }, set: { d.overrides[role] = $0.isEmpty ? nil : $0 }
              )
            ) {
              Text(ui("按比例混合")).tag("")
              ForEach(d.selected) { a in Text(a.name).tag(a.name) }
            }.padding(.top, 5)
          }
        }
      }
      HStack {
        Picker(ui("表达"), selection: $d.mode) {
          ForEach(Direction.modes.indices, id: \.self) { j in Text(ui(Direction.modes[j])).tag(j) }
        }.frame(width: 176)
        Text(ui("自由度"))
        Slider(
          value: Binding(get: { Double(d.freedom) }, set: { d.freedom = Int($0) }), in: 0...100,
          step: 5)
        Text("\(d.freedom)").monospacedDigit().frame(width: 32)
      }
      Text(englishUI ? "Left keeps timing and phrasing regular. Right allows pauses, syncopation and scene changes." : d.freedom < 30 ? "低自由度 · 句子和节拍更规整，适合清楚讲故事。" :
        d.freedom > 75 ? "高自由度 · 允许突然停顿、跳拍和场景切换，适合实验创作。" :
        "中等自由度 · 保持主线清楚，偶尔变化句长和节奏。往左更规整，往右更跳脱。")
        .font(.callout).foregroundStyle(.secondary)
      HStack {
        TextField(ui("给组合取名"), text: $preset)
        Button(ui("存为预设")) {
          save(preset, d)
          preset = ""
        }.disabled(preset.trimmingCharacters(in: .whitespaces).isEmpty || presets[preset] != nil)
        Menu(ui("我的预设")) {
          ForEach(presets.keys.sorted(), id: \.self) { n in
            Button(n) { if let v = presets[n] { d = v } }
          }
          Divider()
          Menu(ui("删除预设")) {
            ForEach(presets.keys.sorted(), id: \.self) { n in Button(n) { save(n, nil) } }
          }
        }.disabled(presets.isEmpty).frame(width: 125)
      }
      Text(ui("预设保存风格、双语和编曲设置。比例表示相对偏好，分项指定优先。")).font(.caption).foregroundStyle(.secondary)
    }.padding(16).background(lime.opacity(0.06), in: RoundedRectangle(cornerRadius: 14))
    HStack {
      Picker("", selection: $region) {
        Text(ui("中文 9")).tag(0)
        Text(ui("英文 10")).tag(1)
        Text(ui("已选")).tag(2)
      }.labelsHidden().pickerStyle(.segmented).frame(width: 260)
      TextField(ui("跨区搜索艺人、歌名或技法"), text: $query).textFieldStyle(.roundedBorder)
    }
    Text(ui("57 首参考曲 · 点击曲名打开网易云，版本和可播放范围以平台为准。")).foregroundStyle(.secondary)
    if filtered.isEmpty {
      Text(Artist.catalog.isEmpty ? "未找到 Artists.json，请检查项目目录。" : "暂无匹配，试试其他歌名或艺人。")
    }
    LazyVGrid(
      columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 12
    ) {
      ForEach(filtered) { a in card(a) }
    }
  }
  func card(_ a: Artist) -> some View {
    let on = d.weights[a.name] != nil
    return VStack(alignment: .leading, spacing: 8) {
      HStack {
        Text(a.name).font(.headline).lineLimit(1).minimumScaleFactor(0.75)
        Spacer()
        Button(on ? "已加入" : "＋ 加入") {
          if on { d.remove(a.name) } else { d.weights[a.name] = 50 }
        }.disabled(!on && d.weights.count >= 4).foregroundStyle(on ? lime : .white)
      }
      Text(a.words).foregroundStyle(lime)
      Text(a.rhyme + " · " + a.flow).foregroundStyle(.secondary).font(.caption).frame(
        height: 32, alignment: .topLeading)
      Divider()
      ForEach(a.songs) { track in
        HStack {
          Link(track.title, destination: track.link(a.name)).lineLimit(1).help(
            track.credit + " · " + track.title
          ).foregroundStyle(.primary)
          Spacer()
          if track.net == nil { Text(ui("搜索")).font(.caption2).foregroundStyle(.secondary) }
          if let u = URL(string: track.url) {
            Link(destination: u) { Image(systemName: "music.note") }.help(
              "Apple Music · " + track.credit)
          }
        }
      }
      DisclosureGroup(ui("副歌与编曲")) {
        Text(a.hook + " · " + (a.beatChinese ?? a.beat)).frame(maxWidth: .infinity, alignment: .leading)
      }
      .font(.caption)
    }.padding(14).background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 14))
      .overlay(RoundedRectangle(cornerRadius: 14).stroke(on ? lime : .clear))
  }
}

struct LanguagePanel: View {
  @Binding var d: Direction
  let english: Int
  let sections: [String]
  var body: some View {
    DisclosureGroup(ui("歌词语言 · ") + (english == 0 ? ui("纯中文") : english == 100 ? ui("纯英文") : ui("纯英文") + " \(english)%"))
    {
      VStack(alignment: .leading, spacing: 10) {
        HStack {
          ForEach([0, 10, 20, 40, 75, 100], id: \.self) { n in
            Button("\(n)%") { d.english = n }.foregroundStyle(n == english ? lime : .primary)
          }
          Slider(
            value: Binding(get: { Double(english) }, set: { d.english = Int($0) }), in: 0...100,
            step: 5)
        }
        if english > 0 || !d.languages.isEmpty {
          Picker(ui("英文表达"), selection: $d.register) {
            ForEach(["日常口语", "美式俚语", "文学隐喻", "街头表达", "简洁易懂", "自由发挥"], id: \.self) { Text($0) }
          }
          LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .leading), count: 4))
          {
            ForEach(Direction.switches, id: \.self) { x in
              Toggle(
                x,
                isOn: Binding(
                  get: { d.switches.contains(x) },
                  set: { if $0 { d.switches.insert(x) } else { d.switches.remove(x) } }))
            }
          }
        }
        ForEach(sections, id: \.self) { k in
          Picker(
            k,
            selection: Binding(
              get: { d.languages[k] ?? -1 }, set: { d.languages[k] = $0 < 0 ? nil : $0 })
          ) {
            Text(ui("跟随全曲")).tag(-1)
            ForEach([0, 10, 20, 30, 50, 75, 100], id: \.self) { n in Text("英文 \(n)%").tag(n) }
          }
        }
        Text(ui("比例用于新写词。已有分段可单独设置，调整后需重新写词或手动编辑。")).font(.caption).foregroundStyle(.secondary)
      }.padding(.vertical, 10)
    }
  }
}

struct PenPanel: View {
  @Binding var d: Direction
  var body: some View {
    DisclosureGroup(ui("高级创作设置 · 歌词")) {
      ForEach(Direction.pens, id: \.self) { key in
        HStack {
          Text(ui(key)).frame(width: 76)
          Slider(value: Binding(get: { Double(d.pen?[key] ?? 50) }, set: { value in
            var values = d.pen ?? [:]
            values[key] = Int(value)
            d.pen = values
          }), in: 0...100, step: 5)
          Text(d.pen?[key].map(String.init) ?? "自动").frame(width: 44)
        }
      }
      HStack {
        ForEach(Direction.tricks, id: \.self) { key in
          Toggle(ui(key), isOn: Binding(get: { d.rhymes?.contains(key) == true }, set: { on in
            var values = d.rhymes ?? []
            if on { values.insert(key) } else { values.remove(key) }
            d.rhymes = values
          })).disabled(d.pen?["押韵密度"] == 0)
        }
        Spacer()
        Button(ui("恢复自动写词")) { d.pen = nil; d.rhymes = nil }
      }
      Text(ui("单轮生成，按需重写。中英互押在语言设置中选择。")).font(.caption)
    }
  }
}

struct ProducerPanel: View {
  @Binding var d: Direction
  let song: Song
  var body: some View {
    HStack {
      Picker(ui("结构"), selection: $d.form) {
        ForEach(Direction.forms.indices, id: \.self) { j in Text(ui(Direction.forms[j])).tag(j) }
      }
      Button(ui("随机结构")) {
        d.form = Direction.forms.indices.filter { $0 != d.form }.randomElement() ?? 0
      }
    }
    Text(englishUI ? Direction.schemes[d.form] : Direction.descriptions[d.form]).foregroundStyle(lime)
    HStack {
      Picker(ui("编曲灵感"), selection: Binding(get: { d.idea ?? -1 }, set: { d.idea = $0 < 0 ? nil : $0 })) {
        Text(ui("跟随当前设置")).tag(-1)
        ForEach(Direction.ideas.indices, id: \.self) { j in Text(ui(Direction.ideas[j].0)).tag(j) }
      }
      Button(ui("换个灵感")) { d.idea = Direction.ideas.indices.filter { $0 != d.idea }.randomElement() }
    }
    Text(ui("只改变新版本的配器与转场提示，不会自动生成。")).font(.caption).foregroundStyle(.secondary)
    if d.form == 2
      && song.sections.contains(where: {
        $0.lowercased().hasPrefix("chorus") || $0.lowercased().hasPrefix("hook")
      })
    {
      Text(ui("当前歌词仍含副歌。回歌词页移除相关段落，或重新写词。")).foregroundStyle(.orange)
    }
    DisclosureGroup(ui("高级创作设置 · 编曲 · ") + Direction.levels[d.level]) {
      Picker(ui("创意程度"), selection: Binding(get: { d.level }, set: { d.creativity = $0 })) {
        ForEach(Direction.levels.indices, id: \.self) { n in Text(ui(Direction.levels[n])).tag(n) }
      }.pickerStyle(.segmented)
      Text(["稳定节拍，保留主旋律", "特色动机，鼓组变奏", "跨流派换拍，乐器与人声对答", "环境音、碎拍、突然切断"][d.level])
      TextField(ui("融合曲风，如爵士放克"), text: Binding(get: { d.fusion ?? "" }, set: { d.fusion = $0 }))
      TextField(ui("采样音效提示，如电梯到站铃"), text: Binding(get: { d.samples ?? "" }, set: { d.samples = $0 }))
      Button(ui("恢复自动编曲")) { d.idea = nil; d.creativity = nil; d.samples = nil; d.fusion = nil }
    }
    TextField(ui("乐器与音色，例如低音提琴、干军鼓"), text: $d.instruments).textFieldStyle(.roundedBorder)
    TextField(ui("情绪与转场，例如冷开场，第二段加速，末尾只留人声"), text: $d.arc).textFieldStyle(.roundedBorder)
    DisclosureGroup((englishUI ? "Arrange sections · " : "分段编曲 · ") + String(song.sections.count)) {
      if song.sections.isEmpty { Text(ui("在歌词里单独一行标记 [Verse] 或 [Chorus] 即可分段。")) }
      ForEach(song.sections, id: \.self) { k in
        HStack {
          Text(Song.sectionLabel(k)).frame(width: 110, alignment: .leading)
          TextField(
            ui("此段的乐器、停顿或变化"),
            text: Binding(
              get: { d.sections[k] ?? "" }, set: { d.sections[k] = $0.isEmpty ? nil : $0 }))
        }.padding(.top, 6)
      }
    }
    if song.languageConflict { Text(ui("补充提示和语言设置可能冲突，请先编辑上方文字。")).foregroundStyle(.orange) }
    Text(ui("当前编曲方案")).bold().foregroundStyle(lime)
    Text([Song.styleLabel(song.style), ui(Direction.forms[d.form]), ui(Direction.levels[d.level]),
          englishUI ? song.language : song.languageGuide, Delivery.label((song.delivery ?? Delivery()).name), d.summary].filter { !$0.isEmpty }.joined(separator: " · "))
      .fixedSize(horizontal: false, vertical: true)
    DisclosureGroup((englishUI ? "Raw model prompt · " : "查看模型原始提示 · ") + "\(song.musicPrompt.count) / 1024") {
      Text(song.musicPrompt).textSelection(.enabled).lineSpacing(4).foregroundStyle(.secondary)
    }.foregroundStyle(song.musicPrompt.count > 1024 ? .orange : lime)
    Text(ui("音乐模型按提示演绎，换拍和转场位置可能有偏差。调整只影响新生成的版本。")).font(.caption).foregroundStyle(.secondary)
  }
}

struct LineReview: View {
  let song: Song
  let versions: [URL]
  private struct Row: Sendable {
    let text, ending: String
    let repeated, rhymed, familiar: Bool
  }
  @State private var rows: [Row] = []
  @State private var checking = false
  @State private var previous = Set<String>()
  @State private var checked = false
  nonisolated static func lines(_ s: String) -> [String] {
    s.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter {
      !$0.isEmpty && !$0.hasPrefix("[")
    }
  }
  nonisolated static func tail(_ line: String) -> String {
    let clean = line.trimmingCharacters(in: .punctuationCharacters.union(.whitespaces))
    guard let last = clean.last else { return "" }
    if last.isASCII {
      return String(clean.reversed().prefix { $0.isASCII && $0.isLetter }.reversed()).lowercased()
    }
    let py =
      String(last).applyingTransform(.mandarinToLatin, reverse: false)?.applyingTransform(
        .stripDiacritics, reverse: false) ?? ""
    return String(py.drop(while: { !"aeiouü".contains($0) }))
  }
  nonisolated private static func analyze(_ lyrics: String) -> [Row] {
    let lines = lines(lyrics)
    let endings = lines.map(tail)
    let groups = Dictionary(grouping: endings, by: { $0 })
    let counts = Dictionary(grouping: lines, by: { $0 })
    return zip(lines, endings).map { line, ending in
      Row(text: line, ending: ending, repeated: (counts[line]?.count ?? 0) > 1,
          rhymed: (groups[ending]?.count ?? 0) > 1,
          familiar: ["霓虹闪烁", "城市的喧嚣", "命运的齿轮", "打破枷锁", "不曾停歇", "梦想的翅膀", "永不言败"].contains(where: { line.contains($0) }))
    }
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text(ui("中文按单字拼音粗分韵尾，英文显示尾词。多音字和跨语言近押请结合演唱判断。")).font(.caption).foregroundStyle(.secondary)
      HStack {
        Button(checked ? "重新对照其他作品" : "对照最近 100 个历史版本") { checking = true }
          .disabled(checking)
        if checking { ProgressView().controlSize(.small) }
        else if checked {
          Text("其他歌名下有 \(Set(rows.map(\.text)).intersection(previous).count) 句相同。仅在本机比较。").font(.caption)
        }
      }
      if rows.isEmpty { ProgressView(ui("正在分析韵脚…")).controlSize(.small) }
      LazyVStack(spacing: 8) {
        ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
          HStack {
            Text(String(i + 1)).font(.caption.monospaced()).foregroundStyle(.secondary)
            Text(row.text)
            Spacer()
            if previous.contains(row.text) { Text(ui("旧作")).foregroundStyle(.orange) }
            if row.familiar { Text(ui("常见套话")).foregroundStyle(.orange).help("试着换成具体动作、物件或对白") }
            if row.repeated { Text(ui("重复")).foregroundStyle(.secondary) }
            Text(row.ending).font(.body.monospaced()).foregroundStyle(row.rhymed ? lime : .secondary)
          }
        }
      }
    }
    .task(id: song.lyrics) {
      if !rows.isEmpty {
        try? await Task.sleep(for: .milliseconds(200))
        guard !Task.isCancelled else { return }
      }
      let lyrics = song.lyrics
      let result = await Task.detached(priority: .userInitiated) { Self.analyze(lyrics) }.value
      guard !Task.isCancelled else { return }
      rows = result
    }
    .task(id: checking) {
      guard checking else { return }
      let title = song.title, files = versions.prefix(100)
      let result = await Task.detached(priority: .utility) {
        var found = Set<String>()
        for url in files {
          guard let data = try? Data(contentsOf: url),
            let other = try? JSONDecoder().decode(Song.self, from: data), other.title != title
          else { continue }
          found.formUnion(Self.lines(other.lyrics))
        }
        return found
      }.value
      guard !Task.isCancelled else { return }
      previous = result
      checked = true
      checking = false
    }
    .onChange(of: song.title) { _, _ in
      checking = false
      previous = []
      checked = false
    }
  }
}
