import SwiftUI

struct AboutView: View {
    @Environment(\.dismiss) private var dismiss
    private static let email = "irvineapps@mail.com"

    private var version: String {
        let info = Bundle.main.infoDictionary
        let release = info?["CFBundleShortVersionString"] as? String ?? ""
        let build = info?["CFBundleVersion"] as? String ?? ""
        return "Version \(release) (build \(build))"
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Bubble Quest").font(.title.bold())
                        Text("Festival Pop").foregroundStyle(.yellow)
                        Text(version).font(.subheadline).textSelection(.enabled)
                    }
                    .padding(.vertical, 6)
                    NavigationLink {
                        article("Help & support", entries: Self.help)
                    } label: {
                        Label("Help & support", systemImage: "questionmark.circle")
                    }
                    NavigationLink {
                        article("Privacy policy", entries: Self.privacy)
                    } label: {
                        Label("Privacy policy", systemImage: "hand.raised")
                    }
                }
                contact
                Section("Credits") {
                    Text("A game by Irvine Dynamics")
                }
            }
            .navigationTitle("About")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .tint(Color(red: 0.45, green: 0.94, blue: 0.87))
        .preferredColorScheme(.dark)
    }

    private var contact: some View {
        Section("Contact") {
            if let url = URL(string: "mailto:\(Self.email)?subject=Bubble%20Quest") {
                Link(destination: url) {
                    Label("Email support", systemImage: "envelope")
                }
            }
            Text(verbatim: Self.email).textSelection(.enabled)
        }
    }

    private struct Entry {
        let title: String
        let text: String
    }

    private func article(_ title: String, entries: [Entry]) -> some View {
        List {
            ForEach(entries, id: \.title) { entry in
                VStack(alignment: .leading, spacing: 8) {
                    Text(entry.title).font(.headline).accessibilityAddTraits(.isHeader)
                    Text(entry.text).lineSpacing(3)
                }
                .padding(.vertical, 6)
            }
            contact
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private static let help = [
        Entry(title: "How do I start a level?",
              text: "Read the goal at the top. When you see “Tap to start,” tap once. Then drag to aim and lift your finger to shoot. Drag back down to cancel. Tap the goal during play for details."),
        Entry(title: "Which bubbles match?",
              text: "Match three or more of the same color. Look at the center symbol, even when a bubble has a small quest badge. Drop a group by popping the bubbles that connect it to the top. Keep hanging bubbles above the red line."),
        Entry(title: "How do I swap or use a booster?",
              text: "Tap the bubble beside your animal helper to swap it with the loaded one. Hold Rainbow or Bomb to see what it does. Tap to select it, then shoot. Tap it again to cancel. Rainbow pops the largest neighboring color group. Bomb clears nearby bubbles."),
        Entry(title: "How do I help Hana?",
              text: "After clearing level 3, open Festival in the first area and choose Side quests. Accept Hana’s delivery. Pop or drop a tagged bubble and win the puzzle. Do this in three market puzzles. Side quests are optional."),
        Entry(title: "Where do my rewards go?",
              text: "Each set of five different levels cleared earns a spin. Finishing a side quest earns another. Open Festival and choose Prize wheel. Extra boosters are saved for play. Find pins in Collection under My team, and place decorations in the Garden."),
        Entry(title: "Where is my progress?",
              text: "On Play, tap your nickname to switch profiles. Each profile saves automatically on this device. To delete one, select it first, then choose Manage active profile and confirm Delete profile. Deleting a profile is permanent. There’s no in-game cloud restore."),
        Entry(title: "How do I report a problem?",
              text: "Email the level number, what happened, and what you expected. Include your game version and iPhone model if you know them. Leave out personal details and passwords.")
    ]

    private static let privacy = [
        Entry(title: "What stays on your device",
              text: "Bubble Quest saves your profile nickname, preferences, puzzle progress, results, and rewards on your device. These let you resume play and keep separate profiles. You can use a nickname without creating an online account."),
        Entry(title: "Data collection and sharing",
              text: "The game does not send your profile or gameplay data to us. It contains no advertising or third-party analytics and does not track you across apps or websites."),
        Entry(title: "Storage and deletion",
              text: "Local saves stay on your device until you delete the profile or delete the app and its data. On Play, tap your nickname, select the profile, then choose Manage active profile and confirm Delete profile. Device backups may contain earlier copies, depending on your Apple backup settings."),
        Entry(title: "Contacting support",
              text: "If you choose to email us, we receive your email address and whatever you include. We use this information to respond and resolve the issue. Email providers process the messages. We keep correspondence only as long as needed for support or as required by law. You can request deletion or ask a privacy question at the address below.")
    ]
}
