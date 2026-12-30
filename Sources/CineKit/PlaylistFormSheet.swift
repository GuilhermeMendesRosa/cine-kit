import CineKitCore
import SwiftUI

/// Asks for the link of an M3U playlist and only accepts one that brings channels (ADR 0026).
struct PlaylistFormSheet: View {
    let onSave: (URL) -> Void

    @Environment(PlaylistStore.self) private var playlist
    @Environment(\.dismiss) private var dismiss
    @State private var link: String
    @State private var check: Task<Void, Never>?
    @State private var failure: String?

    init(link: URL?, onSave: @escaping (URL) -> Void) {
        self.onSave = onSave
        _link = State(initialValue: link?.absoluteString ?? "")
    }

    private var validation: Result<ValidatedApp, AppDraftError> {
        AppDraft(name: "TV ao vivo", link: link).validate()
    }

    private var validationMessage: String? {
        guard case .failure(let error) = validation else { return nil }
        switch error {
        case .emptyName, .emptyLink: return nil
        case .unsupportedScheme: return "Use um link http ou https."
        case .missingHost: return "O link não tem o endereço do site."
        }
    }

    var body: some View {
        Form {
            TextField("Link", text: $link, prompt: Text("https://exemplo.com/lista.m3u"))
            if check != nil {
                HStack(spacing: 12) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Verificando…")
                }
            } else if let message = validationMessage ?? failure {
                Text(message)
                    .foregroundStyle(.red)
            }
        }
        .formStyle(.grouped)
        .font(.title3)
        .frame(minWidth: 560)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancelar") {
                    check?.cancel()
                    dismiss()
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Salvar", action: save)
                    .disabled(check != nil || (try? validation.get()) == nil)
            }
        }
        .onChange(of: link) {
            check?.cancel()
            failure = nil
        }
    }

    /// Downloads the playlist before closing, so a wrong link shows here and not later as an empty screen.
    private func save() {
        guard case .success(let validated) = validation else { return }
        check = Task {
            defer { check = nil }
            do {
                try await playlist.refresh(from: validated.url)
                onSave(validated.url)
                dismiss()
            } catch {
                guard !Task.isCancelled else { return }
                failure = Self.message(for: error)
            }
        }
    }

    static func message(for error: Error) -> String {
        error is PlaylistError ? "Este link não é uma lista de canais." : "Não foi possível abrir o link. Confira o endereço e tente de novo."
    }
}
