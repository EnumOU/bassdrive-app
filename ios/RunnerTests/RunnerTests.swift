import CarPlay
import XCTest
@testable import Runner

class RunnerTests: XCTestCase {
  @MainActor
  func testArchivePagesReuseTheListAndKeepOlderEpisodesReachable() throws {
    let scene = CarSceneDelegate()
    let list = CPListTemplate(title: "Show", sections: [])
    let count = min(50, CPListTemplate.maximumItemCount)
    XCTAssertGreaterThan(count, 0)
    let rows: [[String: Any]] = (0...2 * count).map {
      ["id": "episode-\($0)", "title": "Mix \($0)", "playable": true]
    }

    scene.showPage(rows, in: list, offset: 0)
    XCTAssertEqual(list.itemCount, count)
    XCTAssertEqual(list.trailingNavigationBarButtons.map(\.title), ["Next"])

    scene.showPage(rows, in: list, offset: count)
    XCTAssertEqual(list.itemCount, count)
    XCTAssertEqual(list.trailingNavigationBarButtons.map(\.title), ["Prev", "Next"])

    scene.showPage(rows, in: list, offset: 2 * count)
    XCTAssertEqual(list.itemCount, 1)
    XCTAssertEqual(list.trailingNavigationBarButtons.map(\.title), ["Prev"])
    let last = try XCTUnwrap(list.sections.first?.items.first as? CPListItem)
    XCTAssertEqual(last.text, "Mix \(2 * count)")
    XCTAssertEqual(last.accessoryType, .none)
  }

  @MainActor
  func testArchiveFolderShowsDisclosureIndicator() throws {
    let list = CPListTemplate(title: "Bassdrive", sections: [])
    CarSceneDelegate().showPage(
      [["id": "archive", "title": "Archive", "playable": false]], in: list, offset: 0)
    let folder = try XCTUnwrap(list.sections.first?.items.first as? CPListItem)
    XCTAssertEqual(folder.accessoryType, .disclosureIndicator)
    XCTAssertTrue(list.trailingNavigationBarButtons.isEmpty)
  }
}
