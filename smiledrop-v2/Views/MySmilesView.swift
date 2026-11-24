import SwiftUI

struct MySmilesView: View {
    @ObservedObject var inboxManager: InboxManager

    @State private var selectedMessage: SmileDropMessage?
    @State private var messageToDelete: SmileDropMessage?

    @State private var isSelecting = false
    @State private var selectedIDs: Set<String> = []
    @State private var showBulkDeleteConfirmation = false
    @State private var isBulkDeleting = false
    @State private var bulkDeleteError = ""
    @State private var showBulkDeleteError = false

    var body: some View {
        NavigationStack {
            Group {
                if inboxManager.isLoading {
                    ProgressView("Loading Smile Drops...")

                } else if let errorMessage = inboxManager.errorMessage {
                    VStack(spacing: 12) {
                        Text("Unable to load your Smile Drops.")
                            .font(.headline)

                        Text(errorMessage)
                            .font(.caption)
                            .foregroundStyle(.red)
                            .multilineTextAlignment(.center)
                    }
                    .padding()

                } else if inboxManager.messages.isEmpty {
                    Text("No Smile Drops received yet.")
                        .foregroundStyle(.secondary)

                } else {
                    ScrollView {
                        LazyVStack(spacing: 14) {
                            ForEach(inboxManager.messages) { message in
                                Button {
                                    if isSelecting {
                                        if selectedIDs.contains(message.id) {
                                            selectedIDs.remove(message.id)
                                        } else {
                                            selectedIDs.insert(message.id)
                                        }
                                        return
                                    }
                                    selectedMessage = message

                                    Task {
                                        await inboxManager.markAsRead(message)
                                    }
                                } label: {
                                    HStack(spacing: 14) {
                                        if isSelecting {
                                            Image(systemName: selectedIDs.contains(message.id)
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
                                                "Smile Drop from \(message.senderSmileName)"
                                            )
                                            .font(.headline)
                                            .foregroundStyle(.primary)

                                            if message.senderCountry.isEmpty {
                                                Text(
                                                    "You received a motivational message."
                                                )
                                                .font(.subheadline)
                                                .foregroundStyle(.secondary)
                                            } else {
                                                Text(
                                                    "\(message.senderSmileName) from \(message.senderCountry) sent you a Smile Drop."
                                                )
                                                .font(.subheadline)
                                                .foregroundStyle(.secondary)
                                            }
                                        }

                                        Spacer()

                                        if !message.isRead {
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
                                        messageToDelete = message
                                    } label: {
                                        Label("Delete Smile Drop", systemImage: "trash")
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
            .navigationTitle("My Smiles")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(isSelecting ? "Cancel" : "Edit") {
                        isSelecting.toggle()
                        selectedIDs.removeAll()
                    }
                    .disabled(isBulkDeleting || inboxManager.messages.isEmpty)
                }
            }
            .safeAreaInset(edge: .bottom) {
                if isSelecting {
                    HStack {
                        Button(selectedIDs.count == inboxManager.messages.count
                               ? "Deselect All" : "Select All") {
                            if selectedIDs.count == inboxManager.messages.count {
                                selectedIDs.removeAll()
                            } else {
                                selectedIDs = Set(inboxManager.messages.map(\.id))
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
                "Delete selected Smile Drops?",
                isPresented: $showBulkDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button("Delete \(selectedIDs.count) Smile Drops", role: .destructive) {
                    let ids = selectedIDs
                    isBulkDeleting = true
                    Task {
                        let failed = await inboxManager.deleteMessages(ids: ids)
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
                Text("This will permanently delete the selected smile drops. This cannot be undone.")
            }
            .alert("Bulk Deletion Incomplete", isPresented: $showBulkDeleteError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(bulkDeleteError)
            }

            .sheet(item: $selectedMessage) { message in
                SmileDropMessageView(message: message)
                    .presentationDetents([.medium, .large])
            }
            .alert(
                "Delete Smile Drop?",
                isPresented: Binding(
                    get: { messageToDelete != nil },
                    set: { isPresented in
                        if !isPresented {
                            messageToDelete = nil
                        }
                    }
                )
            ) {
                Button("Cancel", role: .cancel) {
                    messageToDelete = nil
                }

                Button("Delete", role: .destructive) {
                    guard let message = messageToDelete else { return }

                    Task {
                        await inboxManager.deleteMessage(message)
                        messageToDelete = nil
                    }
                }
            } message: {
                Text("This Smile Drop will be permanently removed.")
            }
        }
    }
}//-> Close MySmilesView
