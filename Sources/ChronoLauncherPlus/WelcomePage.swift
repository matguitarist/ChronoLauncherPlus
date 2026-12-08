import ChronoLauncherPlusKit
import SwiftUI
import UniformTypeIdentifiers

struct WelcomePage: View {
    @Environment(AppModel.self) private var model

    static let romTypes: [UTType] = [UTType(filenameExtension: "nds"), .zip, UTType(filenameExtension: "7z")].compactMap { $0 }

    var body: some View {
        @Bindable var model = model
        LauncherWelcome(title: String(localized: "Play Chrono Trigger on This Mac"),
                        subtitle: String(localized: "Chrono Launcher Plus installs Egg of Time, a native static recompilation of Chrono Trigger (Nintendo DS), using your own ROM."),
                        subtitleWidth: 460,
                        announcement: title,
                        back: model.forceWelcome && model.currentProfile != nil ? { model.forceWelcome = false } : nil) {
            RomDropZone(verdict: verdict, isChecking: isChecking, title: title, detail: detail,
                        detailHelp: model.rom?.path,
                        accent: Palette.accent, cornerRadius: Radius.card, padding: Space.xxl,
                        choose: { model.showChooser = true }, drop: { url in Task { await model.choose(url) } },
                        decorate: { AnyView($0.gridProbe("drop-content", area: "drop-zone")) })
                .gridArea("drop-zone", inset: Space.xxl)
        } footer: {
            footer
        }
        .fileImporter(isPresented: $model.showChooser, allowedContentTypes: Self.romTypes) { result in
            if case .success(let url) = result { Task { await model.choose(url) } }
        }
    }

    @ViewBuilder private var footer: some View {
        switch model.welcome {
        case .ready:
            VStack(spacing: Space.sm) {
                Button("Install Egg of Time") { model.startInstall() }
                    .disabled(model.install != nil)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .keyboardShortcut(.defaultAction)
                Button("Choose Another…") { model.showChooser = true }
                    .buttonStyle(.borderless)
            }
        case .failed:
            Button("Choose Another…") { model.showChooser = true }
                .controlSize(.large)
        case .empty, .checking:
            VStack(spacing: Space.md) {
                Button("Choose…") { model.showChooser = true }
                    .controlSize(.large)
                    .disabled(isChecking)
                Text("Your ROM stays where it is and nothing is uploaded. USA, Europe, and Japan Nintendo DS dumps are supported.")
                    .font(.callout)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: 440)
            }
        }
    }

    private var isChecking: Bool { model.isCheckingROM }

    private var verdict: RomVerdict? {
        switch model.welcome {
        case .ready: .match
        case .failed(let problem, _):
            if case .patched = problem { .wrongCopy } else { .wrongGame }
        case .empty, .checking: nil
        }
    }

    private var title: String {
        switch model.welcome {
        case .empty: String(localized: "Drop your ROM here, or choose it.")
        case .checking: String(localized: "Checking your ROM…")
        case .failed(let problem, _): problem.message
        case .ready:
            if let region = model.rom?.region {
                String(localized: "Chrono Trigger (\(region.name)) verified")
            } else {
                String(localized: "Chrono Trigger verified")
            }
        }
    }

    private var detail: String? {
        switch model.welcome {
        case .empty: String(localized: ".nds, or a .zip or .7z holding one")
        case .checking(let name), .failed(_, let name): name
        case .ready: model.rom?.name
        }
    }
}
