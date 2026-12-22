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
  private static func reference(_ name: String, _ title: String, _ words: String, _ rhyme: String,
    _ flow: String, _ hook: String, _ rhythm: String, _ chorus: String, _ beat: String, _ sound: String) -> Artist {
    Artist(name: name, words: words, rhyme: rhyme, flow: flow, hook: hook, rhythm: rhythm,
      chorus: chorus, beat: beat, beatChinese: sound,
      songs: [Track(title: title, credit: name, url: "", id: 1, net: nil)])
  }
  static let popCatalog = [
    reference("周杰伦", "晴天", "校园物件与时空跳接", "错落短句", "切分弱起", "尾句回环", "syncopated pickup", "looping refrain", "piano R&B", "钢琴与切分鼓"),
    reference("林俊杰", "江南", "用动作串起离别", "长短句递进", "连贯上行", "高点延音", "legato rise", "soaring vowels", "piano strings", "钢琴弦乐"),
    reference("陈奕迅", "十年", "用日常对白藏情绪", "口语近韵", "弱拍停顿", "克制回落", "conversational", "soft descent", "chamber pop", "室内乐"),
    reference("陶喆", "爱很简单", "用小事直接告白", "元音连缀", "松弛转音", "问答呼应", "soul phrasing", "call response", "soul guitar", "灵魂乐吉他"),
    reference("王力宏", "唯一", "用距离写关系", "句尾开口音", "大跨度旋律", "上行长音", "wide intervals", "rising hook", "orchestral pop", "管弦流行"),
    reference("薛之谦", "演员", "把情绪写进角色", "尾词变义", "低声铺陈", "末句反转", "low onset", "lyrical twist", "sparse piano", "稀疏钢琴"),
    reference("毛不易", "消愁", "用生活器物写心境", "短句叠韵", "平缓起伏", "重复句换意象", "gentle pulse", "varied refrain", "folk guitar", "木吉他"),
    reference("李荣浩", "年少有为", "用具体细节写遗憾", "自然断句", "留白弱起", "短句递进", "spaced phrases", "short rising hook", "dry guitar", "干净吉他"),
    reference("邓紫棋", "光年之外", "宏观景象与私人情绪对照", "强拍落韵", "强弱反差", "高音爆发", "wide dynamics", "belted climax", "synth strings", "合成器弦乐"),
    reference("孙燕姿", "遇见", "从一个偶然场景起笔", "清亮元音", "轻盈跳进", "清澈长线", "light leaps", "clear legato", "airy keys", "通透键盘"),
    reference("蔡健雅", "红色高跟鞋", "用触感比喻亲密关系", "错位近韵", "微微拖拍", "低声转折", "behind the beat", "intimate turn", "acoustic soul", "原声律动"),
    reference("五月天", "倔强", "用群体视角写成长", "重拍短句", "逐层推进", "齐唱回应", "driving pulse", "anthemic chant", "live band", "乐队现场")
  ]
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
  // Missing in earlier projects. An empty selection means automatic pop settings.
  var pop: [String: String]?
  var genres: [String: Int]?
  var lead: String?, opening: String?
  static let openings = ["AI 自选", "副歌前置", "开口即唱", "氛围前奏", "独白开场", "纯人声开场", "Beat Drop 开场"]
  var intro: String {
    guard let opening, let i = Self.openings.firstIndex(of: opening), !(i == 1 && form == 2) else { return "" }
    return ["", "chorus first, start with [Chorus]", "vocals from beat one, no intro",
      "atmospheric instrumental intro", "spoken monologue intro", "a cappella opening", "open on a hard beat drop"][i]
  }
  var vocal: String { lead == "男声" ? "male lead vocal" : lead == "女声" ? "female lead vocal" : "" }
  var catalog: [Artist] { pop == nil ? Artist.catalog : Artist.popCatalog }
  static let popOptions = [
    ("情绪", ["遗憾", "暗恋", "释怀", "治愈", "热恋", "孤独", "励志"],
     ["wistful", "secret crush", "acceptance", "healing", "in love", "lonely", "uplifting"]),
    ("唱法", ["轻声诉说", "气声", "深情", "爆发", "真假声切换"],
     ["soft intimate", "breathy", "emotive legato", "power belting", "mixed and head voice"]),
    ("音域", ["低音舒适", "中音自然", "高音挑战"], ["low register", "mid register", "high register"]),
    ("副歌", ["抓耳优先", "情绪优先", "适合合唱"], ["catchy motif", "emotional lift", "singalong hook"]),
    ("和声", ["无和声", "轻和声", "多层和声"], ["solo, no harmonies", "subtle harmonies", "layered harmonies"])
  ]
  func popCues(_ writing: Bool) -> String {
    Self.popOptions.compactMap { key, names, prompts -> String? in
      guard !(key == "副歌" && form == 2), let value = pop?[key], let i = names.firstIndex(of: value) else { return nil }
      return writing ? key + "：" + value : prompts[i]
    }.joined(separator: ", ")
  }
  var weights: [String: Int] = [:], overrides: [String: String] = [:]
  var freedom = 65, mode = 0, form = 0, english: Int?
  var switches: Set<String> = ["中英互押"]
  var register = "日常口语", instruments = "", arc = "", sections: [String: String] = [:]
  var languages: [String: Int] = [:]
  var selected: [Artist] {
    catalog.filter { weights[$0.name] != nil }.sorted {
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
    if pop != nil { return (parts + [arc]).joined(separator: "。") }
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
  var motifs: [(String, String)] {
    guard pop != nil else { return Self.ideas }
    return [
      ("钢琴留白", "felt piano with gaps for breath, intimate close vocal"),
      ("弦乐渐入", "cello counterline, strings swell under the last refrain"),
      ("木吉他指弹", "fingerpicked acoustic guitar, quiet brushed kit"),
      ("合成器潮汐", "shimmering synth pads, muted bass, sweeping filter"),
      ("乐队起伏", "clean guitar arpeggios, full band lift, stripped outro"),
      ("国风点染", "guzheng punctuates the rests, flute answers the vocal")
    ]
  }
  var idea: Int?
  var production: String {
    var parts = [Self.schemes[form], Self.beats[level]]
    if pop != nil {
      if form == 2 { parts[0] = "through-composed sung verses without chorus" }
      parts[1] = ["simple melodic accompaniment", "evolving melodic motif", "rich dynamic contrasts", "unexpected harmonic shifts"][level]
    }
    if let idea, motifs.indices.contains(idea) { parts.append(motifs[idea].1) }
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
  var isPop: Bool { direction?.pop != nil }
  var popLineBudget: Int { max(4, min(100, Int((Double(seconds * bpm) / 480).rounded()))) }
  static let popStyles = ["AI 自选", "华语抒情", "R&B", "民谣", "摇滚", "中国风", "电子流行", "City Pop", "爵士流行", "怀旧港风", "千禧华语", "国风 R&B", "校园民谣", "梦幻流行", "日系摇滚", "舞曲流行", "独立流行", "蒸汽波"]
  static let popGenres = ["pop", "pop ballad", "R&B pop", "acoustic folk pop", "pop rock",
    "pop with guzheng and erhu", "electropop", "city pop", "jazz pop", "vintage Hong Kong pop", "2000s Mandopop",
    "Chinese traditional R&B", "campus acoustic folk", "dream pop", "J-rock", "dance pop", "indie pop", "vaporwave"]
  static let styles = ["AI 自选", "Boom Bap", "Trap", "Jazz Rap", "Drill", "Lo-Fi", "Melodic Rap", "Memphis Rap", "Mumble Rap", "G-Funk", "Emo Rap", "Dark Trap", "Cloud Rap", "Rage", "UK Garage", "Phonk"]
  static func styleLabel(_ key: String) -> String {
    let names = ["根据歌词选曲风", "复古鼓点，适合叙事", "重低音，节奏有弹性", "爵士律动，松弛摇摆", "暗冷滑音，紧张有冲劲", "柔和旧唱片感，适合独白",
      "旋律说唱，半说半唱", "孟菲斯，阴暗采样", "模糊咬字，重律动", "西岸合成器，轻松摇摆",
      "情绪说唱，吉他旋律", "暗黑陷阱，低频压迫", "云雾说唱，空灵铺底", "失真合成器，高能量", "英式切分，跳跃轻快", "牛铃与失真贝斯"]
    guard let i = styles.firstIndex(of: key) else { return key }
    if englishUI { return ui(key) }
    return key + " · " + names[i]
  }
  var library: [String] { isPop ? Self.popStyles : Self.styles }
  var blendWeights: [String: Int] {
    if let mix = design.genres { return mix.filter { library.dropFirst().contains($0.key) && $0.value > 0 } }
    return style == "AI 自选" ? [:] : [style: 50]
  }
  var blendKeys: [String] {
    let weights = blendWeights
    return library.filter { weights[$0] != nil }.sorted { weights[$0]! > weights[$1]! }
  }
  func genreName(_ key: String) -> String {
    if isPop { return Self.popGenres[Self.popStyles.firstIndex(of: key) ?? 0] }
    return key == "AI 自选" ? "lyric-driven, freely styled" : key
  }
  func blendText(model: Bool = false) -> String {
    let keys = blendKeys, weights = blendWeights
    guard keys.count > 1 else { return model ? genreName(keys.first ?? style) : ui(keys.first ?? style) }
    let total = weights.values.reduce(0,+)
    var sum = 0, last = 0
    return keys.map { key in
      sum += weights[key]!
      let next = (sum * 100 + total / 2) / total
      defer { last = next }
      return (model ? genreName(key) : ui(key)) + " \(next-last)%"
    }.joined(separator: " + ")
  }
  mutating func configure(_ d: Direction) {
    direction = d
    if d.genres != nil { style = blendKeys.first ?? "AI 自选" }
  }
  var chorusFirst: String? {
    let lines = lyrics.components(separatedBy: "\n")
    let headers = lines.indices.filter { lines[$0].trimmingCharacters(in: .whitespaces).hasPrefix("[") }
    guard let start = headers.first(where: { lines[$0].range(of: #"^\s*\[(chorus|hook|副歌)(\s*\d+)?\]"#, options: [.regularExpression, .caseInsensitive]) != nil }),
      !lines[..<start].joined().trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
    let end = headers.first { $0 > start } ?? lines.count
    return (Array(lines[start..<end]) + lines[..<start] + lines[end...]).joined(separator: "\n")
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
  var transition: (String, String)? {
    let d = design
    guard d.intro.isEmpty, seconds > 45, d.arc.isEmpty, d.sections.values.allSatisfy({ $0.isEmpty }),
      d.freedom >= 30, d.idea == nil, d.form == 0 || d.form == 1 || d.form == 4 else { return nil }
    let choices = isPop ? [
      ("从独唱切入，尾段由低音乐器接过主旋律", "solo vocal pickup, low instrument echoes the tune at the end"),
      ("第二段抽去鼓组，尾段用对唱旋律回应", "drop drums in verse two, final instrumental countermelody"),
      ("让伴奏接完主唱的半句，结尾只留一个音", "instruments finish vocal phrases, resolve to a lone note"),
      ("先用切分和弦，后半段改为长音铺底", "syncopated chords open into sustained harmony halfway")
    ] : [
      ("底鼓错开人声重音，落梗前空半拍", "offset kicks against accents, half-beat gap before payoff"),
      ("第二段切半速鼓，尾段恢复原律动", "half-time second verse drums, return to original pocket"),
      ("人声空隙插入低音回应，结尾干切", "bass answers vocal gaps, hard stop ending"),
      ("开头只留打击乐，重音处突然抽掉伴奏", "percussion-only opening, beat cuts on vocal accents")
    ]
    let seed = (title + String(story.prefix(128)) + style).utf8.reduce(0) { ($0 * 31 + Int($1)) % 65521 }
    return choices[seed % choices.count]
  }
  var arrangement: String {
    let d = design
    var lines = [d.vocal, d.intro, d.production].filter { !$0.isEmpty }
    if let transition { lines.append(transition.1) }
    if language == "Mandarin and English" { lines.append("switch on phrase boundaries, stress English on beat") }
    if language != "English" && !isPop {
      let voice = delivery ?? Delivery()
      lines.append(voice.values[0] < 50 || voice.flows?.values.contains(6) == true || voice.sections.values.contains("Mumble Rap")
        ? "keep slurs, land key words clearly" : "separate Mandarin syllables, finish rhyme finals")
    }
    if d.form != 2 && seconds > 45 && sections.contains(where: { $0.lowercased().hasPrefix("chorus") || $0.lowercased().hasPrefix("hook") }) {
      lines.append(isPop ? "reprise chorus tune with a changed ending" : "memorable hook cadence, vary backing on returns")
    }
    if isPop && seconds <= 45 && d.intro.isEmpty { lines.insert("vocals from first bar, short ending", at: 0) }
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
    let main = "\(language) \(genre)\(isPop ? "" : " rap"), \(bpm) BPM, \(seconds) seconds"
    return [main, instructions(delivery ?? Delivery()), arrangement, caption].filter { !$0.isEmpty }
      .joined(separator: "; ")
  }
}

struct ArtistPanel: View {
  @Binding var d: Direction
  @State private var region = 0
  @State private var query = ""
  @State private var preset = ""
  @AppStorage("artistMixes") private var rapSaved = Data()
  @AppStorage("popMixes") private var popSaved = Data()
  private var saved: Data {
    get { d.pop == nil ? rapSaved : popSaved }
    nonmutating set { if d.pop == nil { rapSaved = newValue } else { popSaved = newValue } }
  }
  private var presets: [String: Direction] {
    (try? JSONDecoder().decode([String: Direction].self, from: saved)) ?? [:]
  }
  private var filtered: [Artist] {
    let q = query.trimmingCharacters(in: .whitespaces)
    return d.catalog.enumerated().filter { i, a in
      if !q.isEmpty {
        return
          ([a.name, a.words, a.flow, a.rhyme, a.beat] + a.songs.flatMap { [$0.title, $0.credit] })
          .joined(separator: " ").localizedCaseInsensitiveContains(q)
      }
      if d.pop != nil { return region == 0 || d.weights[a.name] != nil }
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
            uniqueKeysWithValues: d.catalog.shuffled().prefix(3).map {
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
      ForEach(d.catalog.filter { d.weights[$0.name] != nil }) { a in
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
        Picker(d.pop == nil ? ui("表达") : ui("作词"), selection: $d.mode) {
          ForEach(Direction.modes.indices, id: \.self) { j in Text(ui(Direction.modes[j])).tag(j) }
        }.frame(width: 176)
        Text(ui("自由度"))
        Slider(
          value: Binding(get: { Double(d.freedom) }, set: { d.freedom = Int($0) }), in: 0...100,
          step: 5)
        Text("\(d.freedom)").monospacedDigit().frame(width: 32)
      }
      Text(d.pop != nil ? ui("往左让歌词句长更规整，往右允许留白和旋律变化。") : englishUI ? "Left keeps timing and phrasing regular. Right allows pauses, syncopation and scene changes." : d.freedom < 30 ? "低自由度 · 句子和节拍更规整，适合清楚讲故事。" :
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
        if d.pop != nil { Text(englishUI ? "Mandopop 12" : "华语 12").tag(0) }
        else { Text(ui("中文 9")).tag(0); Text(ui("英文 10")).tag(1) }
        Text(ui("已选")).tag(2)
      }.labelsHidden().pickerStyle(.segmented).frame(width: 260)
      TextField(ui("跨区搜索艺人、歌名或技法"), text: $query).textFieldStyle(.roundedBorder)
    }
    Text(d.pop != nil ? (englishUI ? "12 references · Search NetEase by title" : "12 首代表作 · 点击歌名在网易云搜索，只参考创作技法") : ui("57 首参考曲 · 点击曲名打开网易云，版本和可播放范围以平台为准。")).foregroundStyle(.secondary)
    if filtered.isEmpty {
      Text(d.catalog.isEmpty ? "未找到 Artists.json，请检查项目目录。" : "暂无匹配，试试其他歌名或艺人。")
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
        }.disabled(!on && d.weights.count >= 4).foregroundStyle(on ? lime : .primary)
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
          if !track.url.isEmpty, let u = URL(string: track.url) {
            Link(destination: u) { Image(systemName: "music.note") }.help(
              "Apple Music · " + track.credit)
          }
        }
      }
      DisclosureGroup(ui("副歌与编曲")) {
        Text(a.hook + " · " + (a.beatChinese ?? a.beat)).frame(maxWidth: .infinity, alignment: .leading)
      }
      .font(.caption)
    }.padding(14).background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 14))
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
        ForEach(d.motifs.indices, id: \.self) { j in Text(ui(d.motifs[j].0)).tag(j) }
      }
      Button(ui("换个灵感")) { d.idea = d.motifs.indices.filter { $0 != d.idea }.randomElement() }
    }
    if let transition = song.transition {
      Text((englishUI ? "Auto · " + transition.1 : "自动转场 · " + transition.0)).foregroundStyle(lime)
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
    Text([song.blendText(), ui(d.lead ?? "AI 自选"), ui(d.intro.isEmpty ? "AI 自选" : d.opening ?? "AI 自选"), ui(Direction.forms[d.form]), ui(Direction.levels[d.level]),
          englishUI ? song.language : song.languageGuide, song.isPop ? d.popCues(!englishUI) : Delivery.label((song.delivery ?? Delivery()).name), d.summary].filter { !$0.isEmpty }.joined(separator: " · "))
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
    let repeated, rhymed, familiar, hook, crowded, switches: Bool
    let normalized: String
    let verbatim: Bool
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
  nonisolated static func normalize(_ line: String) -> String {
    line.lowercased().filter { $0.isLetter || $0.isNumber }
  }
  nonisolated private static func analyze(_ lyrics: String, pop: Bool, material: String) -> [Row] {
    let source = normalize(material)
    let lines = lines(lyrics)
    var hook = false, flags = [Bool]()
    for part in lyrics.split(separator: "\n") {
      let line = part.trimmingCharacters(in: .whitespaces).lowercased()
      if line.hasPrefix("[") {
        hook = ["[chorus", "[hook", "[副歌"].contains { line.hasPrefix($0) }
      } else if !line.isEmpty { flags.append(hook) }
    }
    let endings = lines.map(tail)
    let groups = Dictionary(grouping: endings, by: { $0 })
    let counts = Dictionary(grouping: lines.map(normalize), by: { $0 })
    return lines.indices.map { i in
      let line = lines[i], ending = endings[i], key = normalize(line)
      let scripts = key.filter(\.isLetter).map(\.isASCII)
      let changes = zip(scripts, scripts.dropFirst()).filter { $0 != $1 }.count
      let words = line.split { !$0.isASCII || !$0.isLetter }.count
      let dense = scripts.filter { !$0 }.count + words * 2 > (pop ? 14 : 22)
      return Row(text: line, ending: ending, repeated: (counts[key]?.count ?? 0) > 1,
          rhymed: (groups[ending]?.count ?? 0) > 1,
          familiar: ["霓虹闪烁", "城市的喧嚣", "命运的齿轮", "打破枷锁", "不曾停歇", "梦想的翅膀", "永不言败", "星辰大海", "穿越人海", "时间的沙漏", "岁月如梭", "不负韶华", "梦想起航"].contains(where: { key.contains($0) }),
          hook: flags[i], crowded: dense, switches: changes >= 3, normalized: key,
          verbatim: key.count >= 8 && source.contains(key))
    }
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text(ui(song.isPop ? "流行 · 留意长句换气、主歌铺垫和副歌记忆点" : "说唱 · 留意密集行的重音、韵脚和落梗位置")).bold()
      if song.design.form != 2 && rows.contains(where: { $0.hook }) {
        let short = rows.contains { $0.hook && !$0.crowded && $0.repeated }
        Text(ui(short ? "副歌有短句回扣，回听重复处是否有变化。" : "可试着让副歌保留一句短句，下次只改尾句。")).foregroundStyle(.secondary)
      }
      Text(ui("中文按单字拼音粗分韵尾，英文显示尾词。多音字和跨语言近押请结合演唱判断。")).font(.caption).foregroundStyle(.secondary)
      HStack {
        Button(checked ? "重新对照其他作品" : "对照最近 100 个历史版本") { checking = true }
          .disabled(checking)
        if checking { ProgressView().controlSize(.small) }
        else if checked {
          Text("其他歌名下有 \(Set(rows.map(\.normalized)).intersection(previous).count) 句相同。仅在本机比较。").font(.caption)
        }
      }
      if rows.isEmpty && !Self.lines(song.lyrics).isEmpty { ProgressView(ui("正在分析韵脚…")).controlSize(.small) }
      LazyVStack(spacing: 8) {
        ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
          HStack {
            Text(String(i + 1)).font(.caption.monospaced()).foregroundStyle(.secondary)
            Text(row.text)
            Spacer()
            if previous.contains(row.normalized) { Text(ui("旧作")).foregroundStyle(.orange) }
            if row.verbatim { Text(ui("照录素材")).foregroundStyle(.orange).help(ui("考虑留下潜台词，换一个细节来表达。")) }
            if row.familiar { Text(ui("常见套话")).foregroundStyle(.orange).help("试着换成具体动作、物件或对白") }
            if row.crowded { Text(ui("留意换气")).foregroundStyle(.orange) }
            if row.switches { Text(ui("切换频繁")).foregroundStyle(.orange) }
            if row.repeated && !row.hook { Text(ui("重复")).foregroundStyle(.secondary) }
            Text(row.ending).font(.body.monospaced()).foregroundStyle(row.rhymed ? lime : .secondary)
          }
        }
      }
    }
    .task(id: [song.lyrics, song.material, song.isPop ? "pop" : "rap"]) {
      if !rows.isEmpty {
        try? await Task.sleep(for: .milliseconds(200))
        guard !Task.isCancelled else { return }
      }
      let lyrics = song.lyrics, pop = song.isPop, material = song.material
      let result = await Task.detached(priority: .userInitiated) { Self.analyze(lyrics, pop: pop, material: material) }.value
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
          found.formUnion(Self.lines(other.lyrics).map(Self.normalize).filter { !$0.isEmpty })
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
