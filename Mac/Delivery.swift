import SwiftUI

struct Delivery: Codable, Equatable {
  static let names = [
    "Technical", "Storytelling", "Diss Rap", "Boom Bap", "Trap", "Melodic Rap", "Mumble Rap",
    "Emo Rap", "Drill", "Rage", "R&B", "AI 自选",
  ]
  static let labels = ["咬字", "旋律", "Flow 密度", "情绪", "修音感", "拖腔", "副声", "英文占比"]
  static let defaults = [
    [95, 20, 90, 70, 5, 10, 10, 0], [95, 30, 50, 55, 5, 20, 5, 0], [90, 25, 85, 95, 10, 15, 35, 0],
    [85, 30, 65, 50, 5, 20, 20, 0], [65, 60, 60, 70, 60, 45, 60, 0],
    [65, 90, 40, 65, 65, 75, 35, 0],
    [35, 85, 40, 45, 80, 80, 60, 0], [55, 90, 35, 85, 70, 75, 30, 0],
    [75, 30, 85, 85, 25, 25, 55, 0],
    [40, 75, 65, 100, 85, 60, 85, 0], [70, 95, 30, 60, 30, 85, 20, 0],
    [65, 50, 50, 50, 35, 45, 35, 0],
  ]
  static let translations = ["技巧流", "故事叙述", "犀利质问", "复古说唱", "弹跳律动", "旋律说唱", "含混拖腔", "情绪说唱", "冷硬切分", "高能爆发", "节奏蓝调", "自动匹配歌词"]
  static func label(_ key: String) -> String {
    guard let i = names.firstIndex(of: key) else { return key }
    if englishUI { return ui(key) }
    return key + " · " + translations[i]
  }
  static let moves = ["拖拍", "抢拍", "三连音", "突然加速", "旋律化", "停拍低语", "Mumble", "反拍转腔"]
  static let cues = ["behind the beat", "push ahead", "triplets", "double time", "sing-song", "stop and whisper", "mumble", "offbeat pitch flips"]
  static let effects = ["叠唱", "高低变调", "情绪反差"]
  static let fx = ["doubled hooks", "pitched replies", "deadpan to explosive"]
  var flows: [String: Int]?, accents: Set<String>?
  var emphasis: String {
    Self.effects.indices.filter { accents?.contains(Self.effects[$0]) == true }
      .map { Self.fx[$0] }.joined(separator: ", ")
  }
  var name: String
  var values: [Int]
  var sections: [String: String] = [:]
  init(_ index: Int = 3) {
    name = Self.names[index]
    values = Self.defaults[index]
  }
  var direction: String {
    let cues = [
      ["slurred", "relaxed articulation", "crisp consonants"],
      ["spoken", "half-sung", "melodic singing"],
      ["sparse flow", "steady flow", "dense fast flow"], ["restrained", "expressive", "intense"],
      ["natural pitch", "light pitch tuning", "audible Auto-Tune"],
      ["short syllables", "legato", "stretched vowels"],
      ["no ad libs", "occasional ad libs", "frequent ad libs"],
    ]
    if name == "AI 自选" && values == Self.defaults.last { return "choose vocal delivery to suit the lyrics" }
    return (name == "AI 自选" ? "adaptive delivery" : name) + ", "
      + cues.enumerated().map { i, c in c[values[i] < 40 ? 0 : values[i] < 70 ? 1 : 2] }.joined(
        separator: ", ")
  }
  var writing: String {
    if name == "AI 自选" && values == Self.defaults.last { return "根据歌词和题材自选唱法" }
    return name + "。"
      + zip(Self.labels, values).prefix(7).map { "\($0.0)\($0.1)/100" }.joined(separator: "，")
      + "。旋律段留出拖腔和换气，Mumble 可吞音和重复，保留关键字，审核时不要把刻意的松弛发音当成错误。"
  }
  var focus: String {
    switch name {
    case "Mumble Rap", "Rage": return "先听律动、声线和氛围，再核对关键句。吞音可以保留，漏句、失真仍需处理。"
    case "Melodic Rap", "Emo Rap", "R&B": return "先听旋律、长音和副歌记忆点。换声前后比较音高、尾音和情绪。"
    default: return "先听重音、押韵和叙事。逐句核对人名、数字、否定词和口齿。"
    }
  }
}
extension Song {
  var sections: [String] {
    var seen = [String: Int]()
    return lyrics.split(separator: "\n").compactMap { line in
      let t = line.trimmingCharacters(in: .whitespaces)
      guard t.hasPrefix("["), t.hasSuffix("]"), t.count > 2 else { return nil }
      let key = String(t.dropFirst().dropLast())
      seen[key, default: 0] += 1
      return key + " " + String(seen[key]!)
    }
  }
  func instructions(_ voice: Delivery, writing: Bool = false) -> String {
    if isPop {
      let lead = writing ? languageGuide + "。" + design.writing
        : "fully sung lead, tuneful legato, clear diction, natural breaths, sustained vowels"
      return [lead, design.popCues(writing)].filter { !$0.isEmpty }.joined(separator: "; ")
    }
    var parts = [String]()
    for k in sections {
      var cues = [String]()
      if let name = voice.sections[k] { cues.append(name) }
      if let n = voice.flows?[k], Delivery.moves.indices.contains(n) { cues.append(writing ? Delivery.moves[n] : Delivery.cues[n]) }
      if !cues.isEmpty { parts.append(k + " " + cues.joined(separator: ", ")) }
    }
    if !voice.emphasis.isEmpty { parts.append(voice.emphasis) }
    let text =
      writing ? languageGuide + "。" + design.writing + "。" + voice.writing : voice.direction
    return parts.isEmpty ? text : text + "; accents: " + parts.joined(separator: ", ")
  }
  var selectedDelivery: Delivery { candidates.first { $0.id == takes[2] }?.delivery ?? Delivery() }
  var variants: [Delivery] {
    let current = delivery ?? Delivery()
    if isPop { return Array(repeating: current, count: 4) }
    return [current] + [0, 5, 6, 1].map { Delivery($0) }.filter { $0.name != current.name }
  }
}

struct MixCheck: Decodable {
  let peak: Double
  let gap: Double
  var lufs: Double?, truePeak: Double?
}
struct PerformancePanel: View {
  @Binding var mode: Delivery
  let sections: [String]
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Picker(
          ui("演唱风格"),
          selection: Binding(
            get: { mode.name },
            set: { name in
              var updated = Delivery(Delivery.names.firstIndex(of: name) ?? 3)
              updated.sections = mode.sections
              updated.flows = mode.flows
              updated.accents = mode.accents
              mode = updated
            })
        ) {
          ForEach(Delivery.names, id: \.self) { Text(Delivery.label($0)).tag($0) }
        }.frame(width: 305)
        Spacer()
        Button(ui("重置")) { mode = Delivery(Delivery.names.firstIndex(of: mode.name) ?? 3) }
      }
      Text(mode.focus).foregroundStyle(.secondary)
      DisclosureGroup(ui("高级创作设置 · Flow 与人声")) {
        HStack {
          ForEach(Delivery.effects, id: \.self) { key in
            Toggle(ui(key), isOn: Binding(get: { mode.accents?.contains(key) == true }, set: { on in
              var values = mode.accents ?? []
              if on { values.insert(key) } else { values.remove(key) }
              mode.accents = values
            }))
          }
        }
        Text(ui("Ad-libs 和 Auto-Tune 强度在下方细调。演唱效果由模型演绎。")).font(.caption)
        if sections.isEmpty { Text(ui("歌词分段后可指定各段 Flow，未指定时由模型决定。")) }
        ForEach(sections, id: \.self) { key in
          Picker(Song.sectionLabel(key), selection: Binding(get: { mode.flows?[key] ?? -1 }, set: { n in
            var values = mode.flows ?? [:]
            values[key] = n < 0 ? nil : n
            mode.flows = values
          })) {
            Text(ui("自动 Flow")).tag(-1)
            ForEach(Delivery.moves.indices, id: \.self) { n in Text(englishUI ? Delivery.cues[n] : Delivery.moves[n]).tag(n) }
          }
        }
      }
      DisclosureGroup(ui("分段演唱 · ") + String(sections.count) + " 段") {
        if sections.isEmpty { Text(ui("请先在歌词中独占一行添加 [Verse]、[Chorus] 或 [Bridge]。")) }
        ForEach(sections, id: \.self) { key in
          Picker(
            Song.sectionLabel(key),
            selection: Binding(
              get: { mode.sections[key] ?? "" }, set: { mode.sections[key] = $0.isEmpty ? nil : $0 }
            )
          ) {
            Text(ui("跟随全曲")).tag("")
            ForEach(Delivery.names, id: \.self) { Text(Delivery.label($0)).tag($0) }
          }.padding(.vertical, 3)
        }
      }
      DisclosureGroup(ui("细调唱法 · 7 项")) {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
          ForEach(0..<7, id: \.self) { n in
            HStack {
              Text(n == 4 ? "Auto-Tune" : n == 6 ? "Ad-libs" : ui(Delivery.labels[n])).frame(width: 86, alignment: .leading)
              Slider(
                value: Binding(get: { Double(mode.values[n]) }, set: { mode.values[n] = Int($0) }),
                in: 0...100, step: 5)
              Text(String(mode.values[n])).monospacedDigit().frame(width: 30)
            }
          }
        }.padding(.vertical, 8)
        Text(ui("生成提示按低、中、高三档传达，英文占比在歌词页设置。修音感描述唱腔，不会校正已录制的音高。")).font(.caption).foregroundStyle(
          .secondary)
      }
    }.padding(15).background(.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
  }
}
extension Delivery {
  var weights: [Int] {
    switch name {
    case "Mumble Rap", "Rage": return [5, 5, 20, 25, 20, 15, 10]
    case "Melodic Rap", "Emo Rap", "R&B": return [10, 10, 20, 30, 15, 5, 10]
    default: return [25, 20, 20, 5, 15, 5, 10]
    }
  }
}
struct ListeningNotes: View {
  let style: Delivery
  var pop = false
  @Binding var scores: [Int]
  var weights: [Int] { pop ? [10,10,15,25,20,10,10] : style.weights }
  var labels: [String] { pop ? ["歌词准确","咬字","音准","旋律","情绪","长音","混音"] : ["歌词准确", "咬字", "律动", "旋律", "情绪", "声线", "混音"] }
  var body: some View {
    let total = zip(scores, weights).reduce(0) { $0 + $1.0 * $1.1 }
    DisclosureGroup(
      scores.count == 7 && !scores.contains(-1)
        ? "我的试听评分 · " + String(format: "%.1f / 100", Double(total) / 5) : "试听打分 · 按唱法加权"
    ) {
      Text(pop ? "回听长音、换气、旋律走向和高音稳定性。" : style.focus).foregroundStyle(.secondary)
      ForEach(0..<7, id: \.self) { j in
        Picker(
          labels[j] + " · " + String(weights[j]) + "%",
          selection: Binding(get: { scores[j] }, set: { scores[j] = $0 })
        ) {
          Text(ui("未评")).tag(-1)
          ForEach(0...5, id: \.self) { Text(String($0)) }
        }.pickerStyle(.segmented)
      }
    }
  }
}
