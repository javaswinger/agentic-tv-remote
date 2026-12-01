import Foundation

/// A streaming app on the DirecTV box. These links opened their apps on a real box (Netflix's was
/// tested with words after `q=`, which it ignored). A link the box doesn't accept does nothing, or makes
/// it drop the connection.
struct BoxApp: Identifiable {
    let name: String
    let link: String
    /// What the box reports when the app is in front.
    let package: String

    var id: String { package }

    static let all = [
        BoxApp(name: "Netflix", link: "nflx://www.netflix.com/search?q=", package: "com.netflix.ninja"),
        BoxApp(name: "Hulu", link: "https://www.hulu.com/hub/home", package: "com.hulu.livingroomplus"),
        BoxApp(name: "Prime", link: "https://app.primevideo.com", package: "com.amazon.amazonvideo.livingroom"),
        BoxApp(name: "Apple TV", link: "https://tv.apple.com", package: "com.apple.atve.androidtv.appletv"),
        BoxApp(name: "YouTube", link: "https://www.youtube.com", package: "com.google.android.youtube.tv")
    ]
}
