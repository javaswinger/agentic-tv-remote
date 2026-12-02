import Foundation

/// A streaming app on the DirecTV box, opened by link. The box rejects `market://` and `intent:`
/// links (it drops the connection), so each app needs a link it handles. Netflix's other links and
/// every Hulu link tried show "There was an error playing this video"; OK closes it on Hulu.
struct BoxApp: Identifiable {
    let name: String
    /// Image file downloaded by scripts/fetch_app_icons.sh (may be missing).
    let icon: String
    let link: String
    /// What the box reports when the app is in front.
    let package: String
    /// TMDB's numbers for this service's subscription, free and ad-supported plans.
    let tmdbProviders: Set<Int>
    /// Hulu shows a playback error when opened by link; OK closes it and leaves Hulu's home screen.
    var pressOKAfterOpening = false

    var id: String { package }

    static let all = [
        BoxApp(name: "Netflix", icon: "icon-netflix.jpg", link: "https://www.netflix.com/title", package: "com.netflix.ninja",
               tmdbProviders: [8, 1796]),
        BoxApp(name: "Hulu", icon: "icon-hulu.jpg", link: "https://www.hulu.com/welcome", package: "com.hulu.livingroomplus",
               tmdbProviders: [15], pressOKAfterOpening: true),
        BoxApp(name: "Prime", icon: "icon-prime.jpg", link: "https://app.primevideo.com", package: "com.amazon.amazonvideo.livingroom",
               tmdbProviders: [9, 613, 2100]),
        BoxApp(name: "Apple TV", icon: "icon-appletv.jpg", link: "https://tv.apple.com", package: "com.apple.atve.androidtv.appletv",
               tmdbProviders: [350]),
        BoxApp(name: "YouTube", icon: "icon-youtube.jpg", link: "https://www.youtube.com", package: "com.google.android.youtube.tv",
               tmdbProviders: [192, 235])
    ]

    static let youTube = all.first { $0.package == "com.google.android.youtube.tv" }!
    static let prime = all.first { $0.package == "com.amazon.amazonvideo.livingroom" }!

    // YouTube and Prime accept search words in a link. Netflix and Apple TV drop them;
    // Hulu shows a playback error.

    static func youTubeSearchLink(_ words: String) -> String {
        "https://www.youtube.com/results?search_query=" + encoded(words)
    }

    static func primeSearchLink(_ words: String) -> String {
        "https://app.primevideo.com/search?phrase=" + encoded(words)
    }

    static func encoded(_ words: String) -> String {
        var allowed = CharacterSet.alphanumerics.intersection(CharacterSet(charactersIn: "\u{0}"..."\u{7F}"))
        allowed.insert(charactersIn: "-._~")
        return words.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
    }
}
