import Foundation

// Xcode 없이 돌리는 자체 테스트. `./build.sh test`로 실행한다.
// 패드나 손쉬운 사용 권한 없이 확인할 수 있는 설정 로직만 다룬다.

var passed = 0, failed = 0

func check(_ condition: Bool, _ message: @autoclosure () -> String, line: Int = #line) {
    if condition { passed += 1 } else { failed += 1; print("  ✗ \(message()) (main.swift:\(line))") }
}

func test(_ name: String, _ body: () throws -> Void) {
    print("• \(name)")
    do { try body() } catch { failed += 1; print("  ✗ 예외: \(error)") }
}

let encoder: JSONEncoder = {
    let e = JSONEncoder()
    e.outputFormatting = [.sortedKeys]
    return e
}()

// MARK: - 기본 매핑

test("모든 버튼에 기본 동작이 있음") {
    for b in PadButton.allCases {
        check(PadConfig.defaultBindings[b] != nil, "\(b.rawValue) 기본값 없음")
    }
}

test("README의 기본 매핑과 같음") {
    let c = PadConfig.defaults
    check(c.binding(.r1).base == .leftClick, "R1 = 좌클릭")
    check(c.binding(.l1).base == .rightClick, "L1 = 우클릭")
    check(c.binding(.cross).base == .key(combo: KeyCombo(keyCode: 36)), "✕ = Return")
    check(c.binding(.circle).base == .key(combo: KeyCombo(keyCode: 53)), "○ = Esc")
    check(c.binding(.cross).layer == .key(combo: KeyCombo(keyCode: 8, command: true)), "L2+✕ = ⌘C")
    check(c.binding(.triangle).layer == .key(combo: KeyCombo(keyCode: 6, command: true, shift: true)), "L2+△ = ⌘⇧Z")
    check(c.binding(.ps).base == .missionControl, "PS = Mission Control")
    check(c.binding(.touchpad).base == .appSwitcher, "터치패드 = 앱 전환")
}

test("L2는 레이어 버튼이라 레이어 동작이 없음") {
    check(!PadButton.l2.hasLayer, "L2.hasLayer == false")
    check(PadButton.allCases.filter { !$0.hasLayer } == [.l2], "L2만 예외")
    check(PadConfig.defaults.binding(.l2).layer == PadAction.none, "L2 레이어 = 없음")
}

// MARK: - 저장·불러오기

test("설정 JSON 왕복") {
    var c = PadConfig.defaults
    c.cursorSpeed = 999
    c.invertScroll = true
    c.bindings[.square] = ButtonBinding(base: .key(combo: KeyCombo(keyCode: 122, option: true)), layer: .leftClick)
    let data = try encoder.encode(c)
    let back = try JSONDecoder().decode(PadConfig.self, from: data)
    check(back == c, "왕복 후 같음")
}

test("파일에 빠진 항목은 기본값으로 채움") {
    let partial = #"{"cursorSpeed": 500}"#.data(using: .utf8)!
    let c = try JSONDecoder().decode(PadConfig.self, from: partial)
    check(c.cursorSpeed == 500, "있는 값은 유지")
    check(c.scrollSpeed == PadConfig.defaults.scrollSpeed, "scrollSpeed 기본값")
    check(c.invertScroll == false, "invertScroll 기본값")
    check(c.bindings == PadConfig.defaultBindings, "bindings 기본값")
    let empty = try JSONDecoder().decode(PadConfig.self, from: Data("{}".utf8))
    check(empty == PadConfig.defaults, "빈 파일 = 기본 설정")
}

test("일부 버튼만 저장돼 있어도 나머지는 기본 동작") {
    var c = PadConfig.defaults
    c.bindings = [.cross: ButtonBinding(base: .none, layer: .none)]
    check(c.binding(.cross).base == PadAction.none, "저장된 버튼은 그 값")
    check(c.binding(.r1).base == .leftClick, "없는 버튼은 기본값")
}

test("버튼 이름이 JSON 키로 저장됨 (사람이 고칠 수 있게)") {
    let json = String(data: try encoder.encode(PadConfig.defaults), encoding: .utf8) ?? ""
    check(json.contains(#""cross""#) && json.contains(#""dpadLeft""#), "버튼 이름 키")
}

// MARK: - 키 조합

test("수정 키가 없을 때만 키 반복") {
    check(KeyCombo(keyCode: 125).repeats, "↓ 반복")
    check(KeyCombo(keyCode: 125, shift: true).repeats, "⇧↓ 반복 (선택 늘리기)")
    check(!KeyCombo(keyCode: 17, command: true).repeats, "⌘T 반복 안 함")
    check(!KeyCombo(keyCode: 48, control: true).repeats, "⌃Tab 반복 안 함")
    check(!KeyCombo(keyCode: 1, option: true).repeats, "⌥S 반복 안 함")
}

test("키 조합 표시는 macOS 순서(⌃⌥⇧⌘)") {
    check(KeyCombo(keyCode: 6, command: true, shift: true).display == "⇧⌘Z", "⇧⌘Z")
    check(KeyCombo(keyCode: 0, command: true, shift: true, option: true, control: true).display == "⌃⌥⇧⌘A", "전부")
    check(KeyCombo(keyCode: 200).display == "키 200", "모르는 키 코드")
}

test("동작 표시: 목록에 있으면 이름, 없으면 키 조합") {
    check(PadAction.leftClick.display == "좌클릭", "좌클릭")
    check(PadAction.key(combo: KeyCombo(keyCode: 8, command: true)).display == "복사 (⌘C)", "목록에 있는 단축키")
    check(PadAction.key(combo: KeyCombo(keyCode: 14, command: true, option: true)).display == "⌥⌘E", "직접 입력한 단축키")
}

test("목록의 이름은 겹치지 않음 (SwiftUI 목록 id)") {
    let names = PadAction.presetGroups.joined().map(\.name)
    check(Set(names).count == names.count, "중복 이름: \(names.count - Set(names).count)개")
}

print(failed == 0 ? "\n\(passed)개 통과, 0개 실패" : "\n\(passed)개 통과, \(failed)개 실패")
exit(failed == 0 ? 0 : 1)
