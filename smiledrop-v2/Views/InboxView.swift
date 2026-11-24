import SwiftUI

struct InboxView: View {
    @ObservedObject var appreciationInboxManager:
        AppreciationInboxManager

    @State private var selectedAppreciation:
        AppreciationMessage?
    @State private var appreciationToDelete: AppreciationMessage?
    
    @State private var isSelecting = false
    @State private var selectedIDs: Set<String> = []
    @State private var showBulkDeleteConfirmation = false
    @State private var isBulkDeleting = false
    @State private var bulkDeleteError = ""
    @State private var showBulkDeleteError = false

    var body: some View {
        NavigationStack {
            Group {
                if appreciationInboxManager.isLoading {
                    ProgressView("Loading appreciations...")

                } else if let errorMessage =
                    appreciationInboxManager.errorMessage {

                    VStack(spacing: 12) {
                        Text("Unable to load your Inbox.")
                            .font(.headline)

                        Text(errorMessage)
                            .font(.caption)
                            .foregroundStyle(.red)
                            .multilineTextAlignment(.center)
                    }
                    .padding()

                } else if appreciationInboxManager
                    .appreciations.isEmpty {

                    Text("Your Inbox is empty.")
                        .foregroundStyle(.secondary)
                        .padding(.top, 40)

                } else {
                    ScrollView {
                        LazyVStack(spacing: 14) {
                            ForEach(
                                appreciationInboxManager.appreciations
                            ) { appreciation in

                                Button {
                                    if isSelecting {
                                        if selectedIDs.contains(appreciation.id) {
                                            selectedIDs.remove(appreciation.id)
                                        } else {
                                            selectedIDs.insert(appreciation.id)
                                        }
                                        return
                                    }
                                    selectedAppreciation = appreciation

                                    Task {
                                        await appreciationInboxManager
                                            .markAsRead(appreciation)
                                    }
                                } label: {
                                    HStack(spacing: 14) {
                                        if isSelecting {
                                            Image(systemName: selectedIDs.contains(appreciation.id)
                                                ? "checkmark.circle.fill" : "circle")
                                                .foregroundStyle(.blue)
                                                .font(.title3)
                                        }
                                        Text("💙")
                                            .font(.largeTitle)

                                        VStack(
                                            alignment: .leading,
                                            spacing: 5
                                        ) {
                                            Text(
                                                "Appreciation from \(appreciation.senderSmileName)"
                                            )
                                            .font(.headline)
                                            .foregroundStyle(.primary)

                                            Text(appreciation.message)
                                                .font(.subheadline)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(2)
                                        }

                                        Spacer()

                                        if !appreciation.isRead {
                                            Circle()
                                                .fill(.red)
                                                .frame(
                                                    width: 10,
                                                    height: 10
                                                )
                                        }

                                        Image(
                                            systemName: "chevron.right"
                                        )
                                        .foregroundStyle(.secondary)
                                    }
                                    .padding()
                                    .background(.ultraThinMaterial)
                                    .clipShape(
                                        RoundedRectangle(
                                            cornerRadius: 18
                                        )
                                    )
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button(role: .destructive) {
                                        appreciationToDelete = appreciation
                                    } label: {
                                        Label("Delete Appreciation", systemImage: "trash")
                                    }
                                }
                            }
                        }
                        .padding()
                    }
                }
            }
            .frame(
                maxWidth: .infinity,
                maxHeight: .infinity
            )
            .background(Color.blue.opacity(0.06))
            .navigationTitle("Inbox")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(isSelecting ? "Cancel" : "Edit") {
                        isSelecting.toggle()
                        selectedIDs.removeAll()
                    }
                    .disabled(isBulkDeleting || appreciationInboxManager.appreciations.isEmpty)
                }
            }
            .safeAreaInset(edge: .bottom) {
                if isSelecting {
                    HStack {
                        Button(selectedIDs.count == appreciationInboxManager.appreciations.count
                               ? "Deselect All" : "Select All") {
                            if selectedIDs.count == appreciationInboxManager.appreciations.count {
                                selectedIDs.removeAll()
                            } else {
                                selectedIDs = Set(appreciationInboxManager.appreciations.map(\.id))
                            }
                        }
                        Spacer()
                        Button("Delete Selected (\(selectedIDs.count))", role: .destructive) {
                            showBulkDeleteConfirmation = true
                        }
                        .disabled(selectedIDs.isEmpty || isBulkDeleting)
                    }
                    .padding()
                    .background(.regularMaterial)
                }
            }
            .confirmationDialog(
                "Delete selected appreciations?",
                isPresented: $showBulkDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button("Delete \(selectedIDs.count) appreciations", role: .destructive) {
                    let ids = selectedIDs
                    isBulkDeleting = true
                    Task {
                        let failed = await appreciationInboxManager.deleteAppreciations(ids: ids)
                        isBulkDeleting = false
                        if failed.isEmpty {
                            selectedIDs.removeAll()
                            isSelecting = false
                        } else {
                            selectedIDs = Set(failed)
                            bulkDeleteError = "\(failed.count) item(s) could not be deleted. The remaining selected items can be retried."
                            showBulkDeleteError = true
                        }
                    }
                }
            } message: {
                Text("This will permanently delete the selected appreciations. This cannot be undone.")
            }
            .alert("Bulk Deletion Incomplete", isPresented: $showBulkDeleteError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(bulkDeleteError)
            }

            .sheet(item: $selectedAppreciation) {
                appreciation in

                AppreciationMessageView(
                    appreciation: appreciation
                )
                .presentationDetents([.medium])
            }
            
            .alert(
                "Delete Appreciation?",
                isPresented: Binding(
                    get: { appreciationToDelete != nil },
                    set: { isPresented in
                        if !isPresented {
                            appreciationToDelete = nil
                        }
                    }
                )
            ) {
                Button("Cancel", role: .cancel) {
                    appreciationToDelete = nil
                }

                Button("Delete", role: .destructive) {
                    guard let appreciation = appreciationToDelete else {
                        return
                    }

                    Task {
                        await appreciationInboxManager
                            .deleteAppreciation(appreciation)

                        appreciationToDelete = nil
                    }
                }
            } message: {
                Text("This appreciation reply will be permanently removed.")
            }
        }
    }
}
