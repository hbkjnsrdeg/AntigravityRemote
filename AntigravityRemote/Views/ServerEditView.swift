import SwiftUI
import UIKit

struct ServerEditView: View {
    @EnvironmentObject private var connection: ConnectionManager
    @Environment(\.presentationMode) private var presentationMode

    private let existingID: UUID?

    @State private var name: String
    @State private var lanURL: String
    @State private var relayURL: String
    @State private var healthPath: String
    @State private var trustSelfSigned: Bool
    @State private var desktopUA: Bool
    @State private var showValidation: Bool = false
    @State private var validationMessage: String = ""

    init(existing: ServerProfile?) {
        existingID = existing?.id
        _name = State(initialValue: existing?.name ?? "")
        _lanURL = State(initialValue: existing?.lanURL ?? "http://192.168.1.100:8000")
        _relayURL = State(initialValue: existing?.relayURL ?? "https://antigravity.google")
        _healthPath = State(initialValue: existing?.healthPath ?? "/")
        _trustSelfSigned = State(initialValue: existing?.trustSelfSigned ?? true)
        _desktopUA = State(initialValue: existing?.desktopUA ?? false)
    }

    var body: some View {
        Form {
            Section(header: Text("主机"),
                    footer: Text("局域网地址可省略 http://，例如 192.168.1.20:8000。")) {
                TextField("名称", text: $name)
                    .autocapitalization(.none)
                    .disableAutocorrection(true)
                TextField("局域网地址", text: $lanURL)
                    .keyboardType(.URL)
                    .autocapitalization(.none)
                    .disableAutocorrection(true)
                TextField("健康检查路径", text: $healthPath)
                    .autocapitalization(.none)
                    .disableAutocorrection(true)
            }

            Section(header: Text("中转"),
                    footer: Text("默认为官方 Web 面板 https://antigravity.google ，可替换为自建反向代理。")) {
                TextField("中转地址", text: $relayURL)
                    .keyboardType(.URL)
                    .autocapitalization(.none)
                    .disableAutocorrection(true)
            }

            Section(header: Text("选项")) {
                Toggle("信任自签名证书", isOn: $trustSelfSigned)
                Toggle("桌面版 User-Agent", isOn: $desktopUA)
            }

            Section(header: Text("预览")) {
                InfoRow(title: "探测地址", value: probePreview)
                InfoRow(title: "局域网页面", value: pagePreview)
                InfoRow(title: "中转页面", value: relayPreview)
            }

            Section {
                Button(action: save) {
                    Text(existingID == nil ? "新增主机" : "保存修改")
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .navigationTitle(existingID == nil ? "新增主机" : "编辑主机")
        .navigationBarTitleDisplayMode(.inline)
        .alert(isPresented: $showValidation) {
            Alert(title: Text("无法保存"),
                  message: Text(validationMessage),
                  dismissButton: .default(Text("好")))
        }
    }

    private var probePreview: String {
        let base = ServerProfile.sanitizeBase(lanURL)
        var path = healthPath.trimmingCharacters(in: .whitespaces)
        if path.isEmpty { path = "/" }
        if !path.hasPrefix("/") { path = "/" + path }
        return base.isEmpty ? "无效" : base + path
    }

    private var pagePreview: String {
        let base = ServerProfile.sanitizeBase(lanURL)
        return base.isEmpty ? "无效" : base + "/"
    }

    private var relayPreview: String {
        let base = ServerProfile.sanitizeBase(relayURL)
        return base.isEmpty ? "无效" : base + "/"
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            validationMessage = "请填写主机名称"
            showValidation = true
            return
        }

        let cleanedLAN = ServerProfile.sanitizeBase(lanURL)
        guard !cleanedLAN.isEmpty, URL(string: cleanedLAN) != nil else {
            validationMessage = "局域网地址无效，请检查格式"
            showValidation = true
            return
        }

        let cleanedRelay = ServerProfile.sanitizeBase(relayURL)
        guard !cleanedRelay.isEmpty, URL(string: cleanedRelay) != nil else {
            validationMessage = "中转地址无效，请检查格式"
            showValidation = true
            return
        }

        var path = healthPath.trimmingCharacters(in: .whitespacesAndNewlines)
        if path.isEmpty { path = "/" }
        if !path.hasPrefix("/") { path = "/" + path }

        let profile = ServerProfile(id: existingID ?? UUID(),
                                    name: trimmedName,
                                    lanURL: cleanedLAN,
                                    relayURL: cleanedRelay,
                                    healthPath: path,
                                    trustSelfSigned: trustSelfSigned,
                                    desktopUA: desktopUA)
        connection.upsert(profile)
        if existingID == nil {
            connection.activate(profile.id)
        }
        presentationMode.wrappedValue.dismiss()
    }
}
