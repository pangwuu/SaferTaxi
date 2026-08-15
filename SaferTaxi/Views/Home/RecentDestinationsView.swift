import SwiftUI
import MapKit

struct RecentDestinationsView: View {
    @Environment(\.dismiss) var dismiss
    var viewModel: AppViewModel
    var onSelect: (RecentDestination) -> Void
    
    @State private var showClearAllAlert = false
    
    var body: some View {
        NavigationStack {
            List {
                if viewModel.recentDestinations.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.system(size: 44))
                            .foregroundStyle(.gray)
                        Text("No Recent Destinations")
                            .font(.headline)
                            .foregroundStyle(.primary)
                        Text("Your recently searched places will appear here for quick access.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.vertical, 24)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .listRowBackground(Color.clear)
                } else {
                    Section(
                        header: HStack {
                            Text("RECENT DESTINATIONS (\(viewModel.recentDestinations.count))")
                            Spacer()
                            Button("Clear All") {
                                showClearAllAlert = true
                            }
                            .font(.caption)
                            .foregroundStyle(.red)
                        }
                    ) {
                        ForEach(viewModel.recentDestinations) { dest in
                            let isFav = isDestinationFavorite(dest)
                            
                            Button(action: {
                                onSelect(dest)
                            }) {
                                HStack(spacing: 14) {
                                    Image(systemName: "clock.arrow.circlepath")
                                        .font(.title3)
                                        .foregroundStyle(.cyan)
                                        .frame(width: 32, height: 32)
                                        .background(Color.cyan.opacity(0.15))
                                        .clipShape(Circle())
                                    
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(dest.name)
                                            .font(.body)
                                            .fontWeight(.semibold)
                                            .foregroundStyle(.primary)
                                        Text(formattedDate(dest.date))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    
                                    Spacer()
                                    
                                    if isFav {
                                        Image(systemName: "star.fill")
                                            .font(.caption)
                                            .foregroundStyle(.yellow)
                                    }
                                    
                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.vertical, 4)
                            }
                            .swipeActions(edge: .leading, allowsFullSwipe: false) {
                                Button {
                                    toggleFavorite(dest)
                                } label: {
                                    Label(isFav ? "Unfavorite" : "Favorite", systemImage: isFav ? "star.slash" : "star.fill")
                                }
                                .tint(.yellow)
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    viewModel.removeRecentDestination(id: dest.id)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Recent Destinations")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .alert("Clear All Recents?", isPresented: $showClearAllAlert) {
                Button("Clear All", role: .destructive) {
                    withAnimation {
                        viewModel.clearAllRecentDestinations()
                    }
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("Are you sure you want to remove all recent destinations? This action cannot be undone.")
            }
        }
    }
    
    private func isDestinationFavorite(_ dest: RecentDestination) -> Bool {
        viewModel.favoriteDestinations.contains(where: { $0.name.caseInsensitiveCompare(dest.name) == .orderedSame })
    }
    
    private func toggleFavorite(_ dest: RecentDestination) {
        if let existing = viewModel.favoriteDestinations.first(where: { $0.name.caseInsensitiveCompare(dest.name) == .orderedSame }) {
            viewModel.removeFavoriteDestination(id: existing.id)
        } else {
            let fav = FavoriteDestination(
                name: dest.name,
                latitude: dest.latitude,
                longitude: dest.longitude,
                iconName: "star.fill"
            )
            viewModel.addFavoriteDestination(fav)
        }
    }
    
    private func formattedDate(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}
