import SwiftUI
import AppKit
import AuraNotchCore

public struct NotchLaunchpadTabView: View {
    @ObservedObject public var store: AuraNotchStore
    private let itemsPerPage: Int = 12

    public init(store: AuraNotchStore) {
        self.store = store
    }

    public var body: some View {
        let entries = store.visibleLaunchpadEntries
        let totalPages = max(1, (entries.count + itemsPerPage - 1) / itemsPerPage)
        let safePage = min(max(0, store.launchpadCurrentPage), totalPages - 1)
        let pageSlice = Array(entries.dropFirst(safePage * itemsPerPage).prefix(itemsPerPage))

        VStack(alignment: .leading, spacing: 7) {
            // Top bar: Search + Breadcrumb + Category Filters + Sort
            HStack(spacing: 6) {
                // Search Box
                HStack(spacing: 4) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.55))
                    TextField("搜索应用…", text: $store.launchpadSearchQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11))
                        .foregroundStyle(.white)
                        .onChange(of: store.launchpadSearchQuery) { _, _ in
                            store.launchpadCurrentPage = 0
                        }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .frame(width: 145)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(Color.black.opacity(0.45))
                        .overlay(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.15), lineWidth: 0.8)
                        )
                )

                // Breadcrumb Navigation ("面包屑导航以及文件夹显示")
                if let subFolder = store.currentLaunchpadFolderPath {
                    HStack(spacing: 4) {
                        Button("全部应用") {
                            store.currentLaunchpadFolderPath = nil
                            store.launchpadCurrentPage = 0
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Color(hex: "#38BDF8"))

                        Image(systemName: "chevron.right")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(.white.opacity(0.45))

                        Text(FileManager.default.displayName(atPath: subFolder))
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.white.opacity(0.08)))
                } else {
                    ForEach(LaunchpadEntry.SourceCategory.allCases, id: \.rawValue) { cat in
                        Button {
                            store.launchpadCategory = cat
                            store.launchpadCurrentPage = 0
                        } label: {
                            Text(cat.rawValue)
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(store.launchpadCategory == cat ? .white : .white.opacity(0.6))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(
                                    Capsule()
                                        .fill(store.launchpadCategory == cat ? Color(hex: "#38BDF8").opacity(0.32) : Color.white.opacity(0.06))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

                Spacer()

                // Sort menu
                Menu {
                    ForEach(LaunchpadSortOrder.allCases) { order in
                        Button(order.rawValue) {
                            store.launchpadSortOrder = order
                        }
                    }
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "arrow.up.arrow.down")
                        Text(store.launchpadSortOrder.rawValue)
                    }
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.75))
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }

            // Paginated App Grid
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                ForEach(pageSlice) { entry in
                    Button {
                        store.openLaunchpadEntry(entry)
                    } label: {
                        VStack(spacing: 3) {
                            ZStack(alignment: .topTrailing) {
                                Image(nsImage: WorkspaceIconCache.shared.icon(forFile: entry.path))
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(width: 34, height: 34)

                                if entry.isDirectoryFolder {
                                    Image(systemName: "folder.badge.gearshape")
                                        .font(.system(size: 9))
                                        .foregroundStyle(.white)
                                        .padding(2)
                                        .background(Circle().fill(Color(hex: "#38BDF8")))
                                } else if entry.isPinnedFavorite {
                                    Image(systemName: "star.fill")
                                        .font(.system(size: 8))
                                        .foregroundStyle(Color(hex: "#F59E0B"))
                                }
                            }
                            Text(entry.name)
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundStyle(.white.opacity(0.9))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(Color.white.opacity(0.05))
                        )
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button(entry.isPinnedFavorite ? "取消常用置顶" : "设为常用置顶") {
                            store.togglePinApp(entry.path)
                        }
                        Button("在访达中显示") {
                            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: entry.path)])
                        }
                    }
                }
            }
            .frame(maxHeight: .infinity)

            // Bottom Bar: Quick System Shortcuts Dock + Pagination Controls
            HStack(spacing: 6) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 5) {
                        ForEach(store.quickActionShortcuts) { sc in
                            Button {
                                store.executeQuickAction(sc)
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: sc.sfSymbol)
                                        .font(.system(size: 10))
                                        .foregroundStyle(Color(hex: sc.accentHex))
                                    Text(sc.title)
                                        .font(.system(size: 9.5, weight: .semibold))
                                        .foregroundStyle(.white.opacity(0.88))
                                }
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3.5)
                                .background(
                                    Capsule()
                                        .fill(Color.white.opacity(0.08))
                                )
                            }
                            .buttonStyle(.plain)
                            .help(sc.subtitle)
                        }
                    }
                }

                Spacer()

                // Pagination dots & arrows ("分页模式")
                HStack(spacing: 5) {
                    Button {
                        store.launchpadCurrentPage = max(0, safePage - 1)
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(safePage > 0 ? .white : .white.opacity(0.3))
                    }
                    .buttonStyle(.plain)
                    .disabled(safePage == 0)

                    Text("\(safePage + 1)/\(totalPages)")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.75))

                    Button {
                        store.launchpadCurrentPage = min(totalPages - 1, safePage + 1)
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(safePage < totalPages - 1 ? .white : .white.opacity(0.3))
                    }
                    .buttonStyle(.plain)
                    .disabled(safePage >= totalPages - 1)
                }
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(0.06))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.10), lineWidth: 0.8)
                )
        )
    }
}
