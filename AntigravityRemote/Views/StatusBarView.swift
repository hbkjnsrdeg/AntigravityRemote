import SwiftUI
import UIKit

struct StatusBarView: View {
    @EnvironmentObject private var connection: ConnectionManager
    @Binding var isImmersive: Bool
    @Binding var showSettings: Bool

    var body: some View {
        HStack(spacing: 10) {
            ChannelBadge(channel: connection.channel, latencyMs: connection.latencyMs)

            VStack(alignment: .leading, spacing: 1) {
                Text(connection.activeProfile?.name ?? "未配置主机")
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                Text(connection.statusDetail)
                    .font(.system(size: 10))
                    .foregroundColor(Color(UIColor.secondaryLabel))
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Menu {
                Section(header: Text("通道模式")) {
                    ForEach(ConnectionMode.allCases) { mode in
                        Button(action: {
                            connection.mode = mode
                        }) {
                            HStack {
                                Text(mode.title)
                                if connection.mode == mode {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                }

                Section(header: Text("主机")) {
                    ForEach(connection.profiles) { profile in
                        Button(action: {
                            connection.activate(profile.id)
                        }) {
                            HStack {
                                Text(profile.name)
                                if connection.activeProfile?.id == profile.id {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                }

                Section {
                    Button(action: {
                        connection.probeNow()
                    }) {
                        Label("立即探测", systemImage: "arrow.triangle.2.circlepath")
                    }
                }
            } label: {
                Image(systemName: "arrow.triangle.branch")
                    .font(.system(size: 15, weight: .semibold))
                    .frame(width: 30, height: 30)
            }

            Button(action: {
                isImmersive = true
            }) {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(width: 30, height: 30)
            }

            Button(action: {
                showSettings = true
            }) {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 15, weight: .semibold))
                    .frame(width: 30, height: 30)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color(UIColor.secondarySystemBackground))
    }
}
