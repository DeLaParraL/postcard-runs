import RunnerKit
import SwiftUI

/// For when progress feels slow. What the runner picks here is never saved.
struct SupportView: View {
    let app: AppModel
    @State private var model: SupportViewModel
    @State private var path: [SupportViewModel.Topic]

    init(app: AppModel, topic: SupportViewModel.Topic? = nil) {
        self.app = app
        _model = State(initialValue: SupportViewModel(app: app))
        _path = State(initialValue: topic.map { [$0] } ?? [])
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Headline("What's going on?", size: 46)
                    Text("Pick what fits. Your choice isn't saved.").foregroundStyle(Theme.textSoft)
                    ForEach(SupportViewModel.Topic.allCases) { topic in
                        ChoiceButton(title: topic.name) { path = [topic] }
                    }
                    TalkLink().padding(.top, 8)
                }
                .padding(20)
            }
            .background { Theme.background.ignoresSafeArea() }
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { app.sheet = nil } } }
            .navigationDestination(for: SupportViewModel.Topic.self, destination: page)
        }
    }

    private func page(_ topic: SupportViewModel.Topic) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Headline(model.title(for: topic), size: 46)
                ForEach(model.paragraphs(for: topic), id: \.self) { Text($0).lineSpacing(4) }
                if model.offersEasierWeek(for: topic) {
                    Button("Make this week easier") { app.startEasierWeek() }.buttonStyle(.main)
                    Text("Seven gentler days. Your plan keeps its place.").font(.subheadline).foregroundStyle(Theme.textSoft)
                }
                if topic == .hardTime { TalkOptions() } else { TalkLink() }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
        .background { Theme.background.ignoresSafeArea() }
    }
}

private struct TalkLink: View {
    var body: some View {
        NavigationLink { TalkView() } label: {
            HStack(spacing: 14) {
                Image(systemName: "heart.fill")
                    .font(.title2)
                    .foregroundStyle(Theme.ink)
                    .frame(width: 54, height: 54)
                    .background(Theme.action, in: .circle)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Talk to someone").font(.headline).foregroundStyle(.white)
                    Text("Free helplines with real people who listen").font(.subheadline).foregroundStyle(Theme.textSoft)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.subheadline.bold()).foregroundStyle(Theme.softPink).accessibilityHidden(true)
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .background(LinearGradient(colors: [Theme.pink.opacity(0.32), Theme.orange.opacity(0.22)], startPoint: .topLeading, endPoint: .bottomTrailing), in: .rect(cornerRadius: 24))
            .overlay { RoundedRectangle(cornerRadius: 24).strokeBorder(Theme.softPink.opacity(0.6)) }
            .contentShape(.rect(cornerRadius: 24))
        }
        .buttonStyle(.plain)
    }
}

/// Reachable from settings too, so nobody has to explain themselves to find it.
struct TalkView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Headline("Talk to someone", size: 46)
                TalkOptions()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
        .background { Theme.background.ignoresSafeArea() }
    }
}

struct TalkOptions: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Panel(spacing: 10) {
                Text("If you're in danger, or might hurt yourself").font(.headline)
                Text("Call your local emergency number now. In the US, that's 911.").foregroundStyle(Theme.textSoft)
            }
            Panel(spacing: 12) {
                Text("In the US: 988 Lifeline").font(.headline)
                Text("Free, confidential support at any hour, for any kind of emotional distress.").foregroundStyle(Theme.textSoft)
                link("Call 988", symbol: "phone.fill", to: "tel:988")
                link("Text 988", symbol: "message.fill", to: "sms:988")
            }
            Panel(spacing: 12) {
                Text("Anywhere else").font(.headline)
                Text("Find A Helpline lists free helplines in many countries.").foregroundStyle(Theme.textSoft)
                link("Open Find A Helpline", symbol: "safari", to: "https://findahelpline.com/")
            }
            Panel(spacing: 10) {
                Text("For everyday support").font(.headline)
                Text("A friend, a doctor or a counselor can help before things feel urgent.").foregroundStyle(Theme.textSoft)
            }
            Text("Nobody monitors this app, so it can't call for help for you.").font(.footnote).foregroundStyle(Theme.textSoft)
        }
    }

    @ViewBuilder private func link(_ title: String, symbol: String, to address: String) -> some View {
        if let url = URL(string: address) {
            Link(destination: url) { Label(title, systemImage: symbol) }.buttonStyle(.second)
        }
    }
}
