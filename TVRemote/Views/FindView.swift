import SwiftUI

/// Where a movie or show is streaming, with ratings. Tapping an app's icon opens it on the box.
struct FindView: View {
    let words: String
    let boxConnected: Bool
    let open: (BoxApp, FoundTitle) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var titles: [FoundTitle]?
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if let problem {
                        Text(problem).foregroundStyle(.secondary).padding(.top, 40)
                        Button("Try Again") { Task { await load() } }
                            .buttonStyle(.borderedProminent)
                            .tint(Color("AccentFill"))
                    } else if let titles {
                        if titles.isEmpty {
                            Text("Nothing found for \u{201C}\(words)\u{201D}. Check the spelling, or try fewer words.")
                                .foregroundStyle(.secondary)
                                .padding(.top, 40)
                        } else if !boxConnected {
                            Text("The DirecTV box isn't connected, so apps can't be opened from here.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        ForEach(titles) { card($0) }
                        credits
                    } else {
                        ProgressView("Looking it up…").padding(.top, 60)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding()
            }
            .background(Color("AppBackground"))
            .navigationTitle(words)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .task { if titles == nil { await load() } }
    }

    private func load() async {
        problem = nil
        titles = nil
        do {
            titles = try await TitleFinder.search(words)
        } catch is CancellationError {
        } catch {
            problem = error.localizedDescription
        }
    }

    private func card(_ title: FoundTitle) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                AsyncImage(url: title.posterURL) { $0.resizable().scaledToFill() } placeholder: { Color("ButtonFill") }
                    .frame(width: 72, height: 108)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title.name).font(.headline)
                    if let original = title.originalName {
                        Text(original).font(.footnote).foregroundStyle(.secondary)
                    }
                    Text(title.summary).font(.footnote).foregroundStyle(.secondary)
                    if !title.overview.isEmpty {
                        Text(title.overview).font(.footnote).lineLimit(3)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            ratings(title)
            watch(title)
        }
        .padding()
        .background(Color("CardBackground"), in: RoundedRectangle(cornerRadius: 16))
    }

    /// Critics and Audience are Rotten Tomatoes scores ("–" = none). IMDb fills in when both are
    /// missing. Each button opens the title's page.
    private func ratings(_ title: FoundTitle) -> some View {
        let tomatoes = title.rottenTomatoesPage
            ?? URL(string: "https://www.rottentomatoes.com/search?search=" + BoxApp.encoded(title.name))
        return HStack(spacing: 8) {
            rating("Critics", title.critics.map { "\($0)%" }, quality(title.critics.map(Double.init), 75, 60),
                   count(title.criticsCount, "Review"), tomatoes)
            rating("Audience", title.audience.map { "\($0)%" }, quality(title.audience.map(Double.init), 75, 60),
                   count(title.audienceCount, "Rating", plus: true), tomatoes)
            if title.critics == nil, title.audience == nil, let imdb = title.imdb {
                rating("IMDb", imdb.formatted(.number.precision(.fractionLength(1))) + "/10", quality(imdb, 7.5, 6),
                       count(title.imdbCount, "Rating"), title.imdbPage)
            }
            if let stars = title.ebert {
                rating("Ebert", stars.formatted(.number.precision(.fractionLength(0...1))) + "/4",
                       quality(stars, 3, 2), "Stars", title.ebertPage)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)   // equal buttons on one line
    }

    private enum Quality: String {
        case good, mixed, bad

        var color: Color {
            switch self {
            case .good: return .green
            case .mixed: return .yellow
            case .bad: return .red
            }
        }
    }

    private func quality(_ score: Double?, _ good: Double, _ mixed: Double) -> Quality? {
        score.map { $0 >= good ? .good : $0 >= mixed ? .mixed : .bad }
    }

    /// "207 Reviews", "250K+ Ratings". Rotten Tomatoes rounds its audience counts down.
    private func count(_ number: Int?, _ noun: String, plus: Bool = false) -> String? {
        guard let number, number > 0 else { return nil }
        let plus = plus && number >= 50   // smaller counts are exact
        let text = number < 10_000 ? number.formatted() : number.formatted(.number.notation(.compactName))
        return "\(text)\(plus ? "+" : "") \(noun)\(number == 1 && !plus ? "" : "s")"
    }

    @ViewBuilder
    private func rating(_ name: String, _ score: String?, _ quality: Quality?, _ detail: String?,
                        _ page: URL?) -> some View {
        let label = VStack(spacing: 2) {
            Text(name).font(.caption)
            HStack(spacing: 5) {
                if let quality {
                    Circle().fill(quality.color).frame(width: 10, height: 10)
                        .overlay(Circle().strokeBorder(Color.primary.opacity(0.25), lineWidth: 1))
                }
                Text(score ?? "–").font(.headline)
            }
            Text(score == nil ? " " : detail ?? " ").font(.caption2)
        }
        .singleLineButton()
        .padding(.horizontal, 5)
        .frame(maxWidth: .infinity, minHeight: 66)
        if let page {
            Link(destination: page) { label }
                .buttonStyle(SoftButtonStyle(shape: RoundedRectangle(cornerRadius: 10)))
                .accessibilityLabel([name, score ?? "no score", quality?.rawValue, score == nil ? nil : detail]
                    .compactMap { $0 }.joined(separator: ", "))
                .accessibilityHint("Opens the page")
        } else {
            label.background(Color("ButtonFill"), in: RoundedRectangle(cornerRadius: 10))
        }
    }

    @ViewBuilder
    private func watch(_ title: FoundTitle) -> some View {
        if !title.apps.isEmpty {
            HStack(spacing: 10) {
                ForEach(title.apps) { app in
                    Button { open(app, title) } label: { AppIcon(app: app).frame(width: 60, height: 60) }
                        .buttonStyle(IconButtonStyle())
                        .accessibilityLabel("Open \(app.name)")
                }
            }
            .disabled(!boxConnected)
            .opacity(boxConnected ? 1 : 0.5)
        }
        if !title.otherServices.isEmpty {
            Text((title.apps.isEmpty ? "Streaming on " : "Also on ") + title.otherServices.joined(separator: ", "))
                .font(.footnote)
                .foregroundStyle(.secondary)
        } else if title.apps.isEmpty {
            Text(title.rentOrBuy.isEmpty ? "No US service listed."
                 : "Not streaming. Rent or buy: " + title.rentOrBuy.joined(separator: ", "))
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var credits: some View {
        Text("Title data from TMDB, streaming services from JustWatch"
             + (TitleFinder.hasScores ? ", scores from MDBList" : "")
             + ". This product uses the TMDB API but is not endorsed or certified by TMDB.")
            .font(.caption2)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
    }
}
