import SwiftData
import SwiftUI
import UIKit

/// A backup file that is ready to import. The log does not change until the user picks Merge or Replace.
struct StagedBackup: Identifiable, Equatable {
    var id = UUID()
    var data: Data
    var summary: BackupSummary
}

/// Export, import, and the saved-backup list for the Log screen.
@MainActor
final class SessionBackupController: ObservableObject {
    @Published var showImporter = false
    @Published var showShare = false
    @Published var showList = false
    @Published var exportURL: URL?
    @Published var staged: StagedBackup?
    @Published var alertTitle = ""
    @Published var alertMessage = ""
    @Published var showAlert = false
    /// True when the error must appear on the backup list, which covers the Log screen.
    @Published var alertOnList = false

    func export(context: ModelContext) {
        do {
            let data = try ExportImportService.exportBackup(context: context)
            if let library = try? BackupLibrary.app() {
                _ = try? library.add(data)
            }
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent(BackupLibrary.fileStem(for: Date()) + ".json")
            try data.write(to: url, options: .atomic)
            exportURL = url
            showShare = true
        } catch {
            alertOnList = false
            present(BackupCopy.exportFailedTitle, error.localizedDescription)
        }
    }

    /// A file opened from Files, or picked in the file sheet. A valid backup is added to the list.
    /// The log stays unchanged until the user confirms Merge or Replace.
    func openFile(_ url: URL) {
        guard url.isFileURL else { return }
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        do {
            stage(try Data(contentsOf: url))
        } catch {
            alertOnList = showList
            present(BackupCopy.importFailedTitle, ExportImportError.decodeFailed.localizedDescription)
        }
    }

    func stage(_ data: Data) {
        do {
            _ = try BackupDocument.decode(data)
            let summary = try BackupSummary.read(data)
            if let library = try? BackupLibrary.app() {
                _ = try? library.add(data)
            }
            staged = StagedBackup(data: data, summary: summary)
        } catch {
            alertOnList = showList
            present(BackupCopy.importFailedTitle, error.localizedDescription)
        }
    }

    func apply(_ staged: StagedBackup, mode: ImportMode, context: ModelContext) {
        let listWasOpen = showList
        self.staged = nil
        do {
            let result = try BackupRestore.importConfirmed(staged.data, mode: mode, context: context)
            showList = false
            alertOnList = false
            Haptics.light()
            present(
                BackupCopy.importCompleteTitle,
                BackupCopy.restoredMessage(sessions: result.sessions, checkIns: result.checkIns)
            )
        } catch {
            alertOnList = listWasOpen
            present(BackupCopy.importFailedTitle, error.localizedDescription)
        }
    }

    func present(_ title: String, _ message: String) {
        alertTitle = title
        alertMessage = message
        showAlert = true
    }
}

/// File sheet, share sheet, import choice, and errors. The backup list uses the choice and the error only.
struct SessionBackupChrome: ViewModifier {
    @ObservedObject var backup: SessionBackupController
    var presentsFiles: Bool
    var presentsChoice: Bool
    var presentsAlert: Bool
    @Environment(\.modelContext) private var modelContext

    func body(content: Content) -> some View {
        content
            .fileImporter(
                isPresented: presentsFiles ? $backup.showImporter : .constant(false),
                allowedContentTypes: [.json],
                allowsMultipleSelection: false
            ) { result in
                guard presentsFiles else { return }
                switch result {
                case .success(let urls):
                    guard let url = urls.first else { return }
                    backup.openFile(url)
                case .failure:
                    backup.alertOnList = backup.showList
                    backup.present(BackupCopy.importFailedTitle, ExportImportError.decodeFailed.localizedDescription)
                }
            }
            .sheet(isPresented: presentsFiles ? $backup.showShare : .constant(false)) {
                if let url = backup.exportURL {
                    BackupShareSheet(url: url)
                        .preferredColorScheme(.dark)
                }
            }
            .confirmationDialog(
                BackupCopy.importTitle,
                isPresented: Binding(
                    get: { presentsChoice && backup.staged != nil },
                    set: { if !$0, presentsChoice { backup.staged = nil } }
                ),
                titleVisibility: .visible,
                presenting: backup.staged
            ) { staged in
                Button(BackupCopy.mergeButton) {
                    backup.apply(staged, mode: .merge, context: modelContext)
                }
                Button(BackupCopy.replaceButton, role: .destructive) {
                    backup.apply(staged, mode: .replace, context: modelContext)
                }
                Button("Cancel", role: .cancel) {}
            } message: { staged in
                Text(BackupCopy.importChoice(staged.summary))
            }
            .alert(backup.alertTitle, isPresented: alertPresented) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(backup.alertMessage)
            }
    }

    private var alertPresented: Binding<Bool> {
        Binding(
            get: { presentsAlert && backup.showAlert },
            set: { isShown in
                if !isShown, presentsAlert {
                    backup.showAlert = false
                    backup.alertOnList = false
                }
            }
        )
    }
}

/// Log → Saved backups. Newest first. Tap a row to import it. Swipe left to delete the file.
struct BackupListView: View {
    @EnvironmentObject private var backup: SessionBackupController
    @State private var entries: [BackupLibrary.Entry] = []

    private var library: BackupLibrary? { try? BackupLibrary.app() }

    var body: some View {
        List {
            if entries.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text(BackupCopy.emptyTitle)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(AppTheme.ivory)
                    Text(BackupCopy.emptyBody)
                        .font(.body)
                        .foregroundStyle(AppTheme.quiet)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 12)
                .listRowBackground(AppTheme.canvas)
            } else {
                Section {
                    ForEach(entries) { entry in
                        Button {
                            open(entry)
                        } label: {
                            BackupRow(entry: entry)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("backup-row")
                        .accessibilityHint(BackupCopy.importButton)
                        .listRowBackground(AppTheme.canvas)
                    }
                    .onDelete(perform: delete)
                } footer: {
                    Text(BackupCopy.listFooter)
                        .foregroundStyle(AppTheme.quiet)
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .appListCanvas()
        .navigationTitle(BackupCopy.listTitle)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: reload)
        .onChange(of: backup.staged?.id) { _, _ in reload() }
        .modifier(SessionBackupChrome(backup: backup, presentsFiles: false, presentsChoice: true, presentsAlert: backup.alertOnList))
    }

    private func reload() {
        entries = library?.entries() ?? []
    }

    private func open(_ entry: BackupLibrary.Entry) {
        guard let library else {
            backup.present(BackupCopy.importFailedTitle, ExportImportError.decodeFailed.localizedDescription)
            return
        }
        do {
            backup.stage(try library.data(for: entry))
        } catch {
            backup.alertOnList = true
            backup.present(BackupCopy.importFailedTitle, error.localizedDescription)
        }
    }

    private func delete(at offsets: IndexSet) {
        guard let library else { return }
        for entry in offsets.map({ entries[$0] }) {
            do {
                try library.delete(entry)
            } catch {
                backup.alertOnList = true
                backup.present(BackupCopy.deleteFailedTitle, BackupCopy.deleteFailedMessage)
            }
        }
        reload()
    }
}

private struct BackupRow: View {
    let entry: BackupLibrary.Entry

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(BackupCopy.made(entry.summary))
                    .font(.body)
                    .foregroundStyle(AppTheme.ivory)
                Text(BackupCopy.counts(entry.summary))
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.quiet)
                Text(BackupCopy.range(entry.summary))
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.quiet)
            }
            Spacer(minLength: 8)
            Text(BackupCopy.size(entry.fileSize))
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(AppTheme.quiet)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

private struct BackupShareSheet: UIViewControllerRepresentable {
    var url: URL

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
