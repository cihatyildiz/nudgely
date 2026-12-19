import Testing
@testable import NudgelyCore

@Test func agendaArrowsStayInsideTheRowList() {
    let ids = ["a", "b", "c"]
    #expect(AgendaNavigation.entry(after: nil, in: [], step: 1) == nil)
    #expect(AgendaNavigation.entry(after: nil, in: ids, step: 1) == "a")
    #expect(AgendaNavigation.entry(after: nil, in: ids, step: -1) == "c")
    #expect(AgendaNavigation.entry(after: "b", in: ids, step: 1) == "c")
    #expect(AgendaNavigation.entry(after: "b", in: ids, step: -1) == "a")
    #expect(AgendaNavigation.entry(after: "c", in: ids, step: 1) == "c")
    #expect(AgendaNavigation.entry(after: "a", in: ids, step: -1) == "a")
    #expect(AgendaNavigation.entry(after: "missing", in: ids, step: 1) == "a")
}
