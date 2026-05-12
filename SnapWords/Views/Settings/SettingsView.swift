import SwiftUI
import UIKit

struct SettingsView: View {
    @ObservedObject var store: SavedCardStore
    @State private var showClearDataAlert = false

    var body: some View {
        List {
            Section("语言") {
                LabeledContent("学习语言", value: "英语")
                LabeledContent("翻译语言", value: "中文")
            }

            Section("隐私") {
                Text("v0.1 会尽量在本机处理照片。已保存的单词卡和缩略图只存储在本设备。")
                Text("当前版本不需要账号，不做云同步，不包含广告，也不接入第三方追踪。")
                Button {
                    openAppSettings()
                } label: {
                    Label("打开系统设置", systemImage: "gearshape")
                }
            }

            Section("本地数据") {
                LabeledContent("已保存单词卡", value: "\(store.cards.count)")
                Button(role: .destructive) {
                    showClearDataAlert = true
                } label: {
                    Label("清除本地数据", systemImage: "trash")
                }
            }

            Section("关于") {
                LabeledContent("应用名称", value: "识物学英语")
                LabeledContent("版本", value: "0.1")
            }
        }
        .navigationTitle("设置")
        .alert("清除所有本地数据？", isPresented: $showClearDataAlert) {
            Button("取消", role: .cancel) {}
            Button("清除", role: .destructive) {
                store.clearAll()
            }
        } message: {
            Text("这会删除本设备上的单词卡、缩略图和复习记录。")
        }
    }

    private func openAppSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else {
            return
        }
        UIApplication.shared.open(url)
    }
}
