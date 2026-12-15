import XCTest
@testable import LearnCore

final class DuplicateTests: XCTestCase {
    private func word(_ german: String, _ article: Article? = nil, answers: Int = 0,
                      created: TimeInterval = 0) -> DuplicateCandidate {
        DuplicateCandidate(id: UUID(), german: german, article: article, answers: answers,
                           createdAt: Date(timeIntervalSince1970: created))
    }

    func testSpellingAndTypedArticleDoNotMatter() {
        XCTAssertEqual(DuplicateFinder.wordKey("der Tisch"), DuplicateFinder.wordKey("tisch"))
        XCTAssertEqual(DuplicateFinder.wordKey("Straße"), DuplicateFinder.wordKey("Strasse"))
        XCTAssertEqual(DuplicateFinder.wordKey("Tisch!"), DuplicateFinder.wordKey("Tisch"))
        XCTAssertEqual(DuplicateFinder.strippingArticle("die"), "die")
        XCTAssertEqual(DuplicateFinder.strippingArticle("Das Haus"), "Haus")
    }

    func testKeepsTheCopyWithMostHistory() {
        let fresh = word("Tisch", .der, answers: 0, created: 0)
        let practised = word("tisch", .der, answers: 7, created: 100)
        let other = word("Stuhl", .der)
        let groups = DuplicateFinder.groups(in: [fresh, practised, other])
        XCTAssertEqual(groups.count, 1)
        XCTAssertEqual(groups[0].keep, practised.id)
        XCTAssertEqual(groups[0].remove, [fresh.id])
    }

    func testOlderCopyWinsTiesAndArticleJoins() {
        let old = word("Haus", .das, created: 0)
        let new = word("Haus", .das, created: 50)
        let bare = word("haus", nil, created: 10)
        let groups = DuplicateFinder.groups(in: [new, bare, old])
        XCTAssertEqual(groups.count, 1)
        XCTAssertEqual(groups[0].keep, old.id)
        XCTAssertEqual(Set(groups[0].remove), [new.id, bare.id])
    }

    func testDifferentGendersStayApart() {
        let lake = word("See", .der)
        let sea = word("See", .die)
        let bare = word("See")
        XCTAssertTrue(DuplicateFinder.groups(in: [lake, sea, bare]).isEmpty)
        let lake2 = word("See", .der, answers: 1)
        let groups = DuplicateFinder.groups(in: [lake, sea, lake2])
        XCTAssertEqual(groups.count, 1)
        XCTAssertEqual(groups[0].keep, lake2.id)
    }

    func testMatchesForManualAdd() {
        let table = word("Tisch", .der)
        let lake = word("See", .der)
        let words = [table, lake]
        XCTAssertEqual(DuplicateFinder.matches(german: "der tisch", article: nil, in: words).map(\.id), [table.id])
        XCTAssertEqual(DuplicateFinder.matches(german: "Tisch", article: .der, in: words).map(\.id), [table.id])
        XCTAssertTrue(DuplicateFinder.matches(german: "See", article: .die, in: words).isEmpty)
        XCTAssertTrue(DuplicateFinder.matches(german: "Tisch", article: .der, in: words, excluding: table.id).isEmpty)
        XCTAssertTrue(DuplicateFinder.matches(german: "  ", article: nil, in: words).isEmpty)
    }

    func testMergedEnglishAndSetRemap() {
        XCTAssertEqual(DuplicateFinder.mergedEnglish(["table", "desk"], ["Table", " counter "]), ["table", "desk", "counter"])
        let keep = UUID(), gone = UUID(), other = UUID()
        let set = WordSet(name: "Set 1", wordIDs: [gone, other, keep])
        XCTAssertEqual(set.remapping([gone: keep]).wordIDs, [keep, other])
    }
}
