import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject private var connection: ConnectionManager
    @EnvironmentObject private var scanner: BonjourScanner
    @Environment(\.presentationMode) private var presentationMode

    @State private var activeAlert: SettingsAlert?

    enum SettingsAlert: Identifiable {
        case confirmClear
        case done(String)

        var id: String {
            switch self {
            case .confirmClear: return "confirmClear"
            case .done(let message): return "done-" + message
            }
        }
    }

    var body: some View {
        NavigationView {
            List {
                statusSection
                channelSection
                hostSection
                discoverySection
                webSection
                cleanupSection
                aboutSection
            }
            .listStyle(InsetGroupedListStyle())
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: {
                        presentationMode.wrappedValue.dismiss()
                    }) {
                        Text("完成")
                    }
                }
            }
            .alert(item: $activeAlert) { alert in
                switch alert {
                case .confirmClear:
                    return Alert(title: Text("清除网站数据"),
                                 message: Text("将删除所有 Cookie、LocalStorage 与缓存，登录状态会丢失。"),
                                 primaryButton: .destructive(Text("清除")) {
                                     WebViewStore.clearAllWebsiteData {
                                         activeAlert = .done("网站数据已清除")
                                     }
                                 },
                                 secondaryButton: .cancel(Text("取消")))
                case .done(let message):
                    return Alert(title: Text("完成"),
                                 message: Text(message),
                                 dismissButton: .default(Text("好")))
                }
            }
        }
        .navigationViewStyle(.stack)
    }

    // MARK: - 状态

    private var statusSection: some View {
        Section(header: Text("连接状态")) {
            HStack {
                Text("当前通道")
                Spacer()
                ChannelBadge(channel: connection.channel, latencyMs: connection.latencyMs)
            }
            InfoRow(title: "通道说明", value: connection.statusDetail)
            InfoRow(title: "网络类型", value: connection.networkText)
            InfoRow(title: "当前地址", value: connection.activeURLString.isEmpty ? "无" : connection.activeURLString)
            InfoRow(title: "探测状态", value: connection.isProbing ? "探测中" : "空闲")
            InfoRow(title: "上次探测", value: formattedLastProbe)
            Button(action: {
                connection.probeNow()
            }) {
                Label("立即探测", systemImage: "arrow.triangle.2.circlepath")
            }
        }
    }

    private var formattedLastProbe: String {
        guard let date = connection.lastProbeDate else { return "尚未探测" }
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: date)
    }

    // MARK: - 通道设置

    private var channelSection: some View {
        Section(header: Text("通道策略"), footer: Text(connection.mode.detail)) {
            Picker("工作模式", selection: Binding(get: { connection.mode }, set: { connection.mode = $0 })) {
                ForEach(ConnectionMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            Picker("定时探测", selection: Binding(get: { connection.probeInterval }, set: { connection.probeInterval = $0 })) {
                ForEach(ConnectionManager.intervalOptions, id: \.self) { interval in
                    Text(String(Int(interval)) + " 秒").tag(interval)
                }
            }
        }
    }

    // MARK: - 主机

    private var hostSection: some View {
        Section(header: Text("主机配置"),
                footer: Text("点按主机可切换为当前主机；左滑可删除。")) {
            ForEach(connection.profiles) { profile in
                NavigationLink(destination: ServerEditView(existing: profile)) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(profile.name)
                                .font(.system(size: 14, weight: .semibold))
                            if connection.activeProfile?.id == profile.id {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(.accentColor)
                                    .font(.system(size: 12))
                            }
                            Spacer()
                        }
                        Text(profile.summary)
                            .font(.system(size: 11))
                            .foregroundColor(Color(UIColor.secondaryLabel))
                            .lineLimit(1)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        connection.activate(profile.id)
                    }
                }
            }
            .onDelete(perform: deleteProfiles)

            NavigationLink(destination: ServerEditView(existing: nil)) {
                Label("新增主机", systemImage: "plus.circle")
            }
        }
    }

    private func deleteProfiles(at offsets: IndexSet) {
        let targets = offsets.map { connection.profiles[$0] }
        for profile in targets {
            connection.delete(profile)
        }
    }

    // MARK: - 扫描

    private var discoverySection: some View {
        Section(header: Text("局域网发现")) {
            NavigationLink(destination: DiscoveryView()) {
                HStack {
                    Label("Bonjour 扫描", systemImage: "dot.radiowaves.left.and.right")
                    Spacer()
                    Text(scanner.isScanning ? "扫描中" : String(scanner.services.count) + " 个")
                        .font(.footnote)
                        .foregroundColor(Color(UIColor.secondaryLabel))
                }
            }
        }
    }

    // MARK: - 网页选项

    private var webSection: some View {
        Section(header: Text("网页行为"),
                footer: Text("桌面版 UA 会让服务端返回桌面布局；自签名证书开关仅在你使用本地 HTTPS 时打开。")) {
            Toggle("桌面版 User-Agent", isOn: Binding(
                get: { connection.activeProfile?.desktopUA ?? false },
                set: { connection.setDesktopUA($0) }
            ))
            Toggle("信任自签名证书", isOn: Binding(
                get: { connection.activeProfile?.trustSelfSigned ?? true },
                set: { connection.setTrustSelfSigned($0) }
            ))
        }
    }

    // MARK: - 清理

    private var cleanupSection: some View {
        Section(header: Text("数据清理")) {
            Button(action: {
                WebViewStore.clearCacheOnly {
                    activeAlert = .done("缓存已清除（登录状态保留）")
                }
            }) {
                Label("仅清除缓存", systemImage: "trash.slash")
            }
            Button(action: {
                activeAlert = .confirmClear
            }) {
                Label("清除 Cookie 与全部网站数据", systemImage: "trash")
                    .foregroundColor(.red)
            }
        }
    }

    // MARK: - 关于

    private var aboutSection: some View {
        Section(header: Text("关于")) {
            InfoRow(title: "版本", value: "1.0.0 (1)")
            InfoRow(title: "最低系统", value: "iOS 15.0")
            InfoRow(title: "签名", value: "未签名 · TrollStore")
            InfoRow(title: "通道数", value: String(connection.profiles.count))
        }
    }
}
