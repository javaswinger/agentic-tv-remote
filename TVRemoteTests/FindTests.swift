import Testing
@testable import TVRemote

struct BoxAppTests {
    @Test func searchLinksEncodeEverything() {
        #expect(BoxApp.youTubeSearchLink("apollo 13") == "https://www.youtube.com/results?search_query=apollo%2013")
        #expect(BoxApp.primeSearchLink("AC/DC & friends") == "https://app.primevideo.com/search?phrase=AC%2FDC%20%26%20friends")
        #expect(BoxApp.youTubeSearchLink("é") == "https://www.youtube.com/results?search_query=%C3%A9")
    }

    @Test("Only Hulu gets the automatic OK")
    func huluOnly() {
        #expect(BoxApp.all.filter(\.pressOKAfterOpening).map(\.name) == ["Hulu"])
    }

    @Test("Links that were confirmed on the box")
    func links() {
        let links = Dictionary(uniqueKeysWithValues: BoxApp.all.map { ($0.name, $0.link) })
        #expect(links["Netflix"] == "https://www.netflix.com/title")
        #expect(links["Hulu"] == "https://www.hulu.com/welcome")
    }
}

struct RatingTests {
    @Test(arguments: [(75.0, RatingQuality.good), (74.9, .mixed), (60, .mixed), (59, .bad)])
    func tomatoes(_ score: Double, _ expected: RatingQuality) {
        #expect(RatingQuality(score, good: 75, mixed: 60) == expected)
    }

    @Test func missingScoreHasNoQuality() {
        #expect(RatingQuality(nil, good: 75, mixed: 60) == nil)
    }

    @Test func counts() {
        #expect(RatingText.count(207, "Review") == "207 Reviews")
        #expect(RatingText.count(1, "Review") == "1 Review")
        #expect(RatingText.count(6, "Rating", plus: true) == "6 Ratings")      // small counts are exact
        #expect(RatingText.count(2_500, "Rating", plus: true) == "2,500+ Ratings")
        #expect(RatingText.count(250_000, "Rating", plus: true) == "250K+ Ratings")
        #expect(RatingText.count(0, "Review") == nil)
        #expect(RatingText.count(nil, "Review") == nil)
    }
}

struct RoomSelectionTests {
    private let a = Room(name: "A", samsungHost: "", directvHost: "")
    private let b = Room(name: "B", samsungHost: "", directvHost: "")
    private let c = Room(name: "C", samsungHost: "", directvHost: "")

    @Test func keepsTheSameRoomWhenAnotherIsRemoved() {
        #expect(roomSelection(2, from: [a, b, c], to: [a, c]) == 1)
    }

    @Test func picksTheNearestWhenTheSelectedRoomIsRemoved() {
        #expect(roomSelection(2, from: [a, b, c], to: [a, b]) == 1)
        #expect(roomSelection(0, from: [a], to: []) == 0)
    }
}
