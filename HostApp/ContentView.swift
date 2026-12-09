import SwiftUI

struct ContentView: View {
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("原生键盘")
                            .font(.largeTitle.bold())
                        Text("外观对齐 iOS 系统键盘的自定义键盘")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 14) {
                        Text("启用步骤")
                            .font(.headline)
                        step("1", "设置 → 通用 → 键盘 → 键盘 → 添加新键盘")
                        step("2", "在列表中选择「原生键盘」，点进去打开「允许完全访问」（可选，基础打字不需要）")
                        step("3", "在任意输入框里点地球键，切换到「原生键盘」")
                    }
                    .padding(16)
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(14)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("试一试")
                            .font(.headline)
                        TextEditor(text: $text)
                            .focused($focused)
                            .frame(height: 180)
                            .padding(8)
                            .background(Color(.secondarySystemBackground))
                            .cornerRadius(12)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(Color(.separator), lineWidth: 0.5)
                            )
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("已实现")
                            .font(.headline)
                        bullet("字母 QWERTY 布局，大小写切换、双击大写锁定")
                        bullet("123 / #+= 数字与符号层，退格长按连删")
                        bullet("空格双击自动句号加空格")
                        bullet("候选栏英文前缀联想（轻量词库）")
                        bullet("浅色 / 深色自动适配，按键圆角与间距按系统键盘比例")
                    }

                    Spacer(minLength: 40)
                }
                .padding(20)
            }
            .navigationBarHidden(true)
        }
    }

    private func step(_ index: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(index)
                .font(.caption.bold())
                .frame(width: 22, height: 22)
                .background(Color.accentColor.opacity(0.15))
                .foregroundColor(.accentColor)
                .clipShape(Circle())
            Text(text)
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("•").foregroundColor(.secondary)
            Text(text)
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

#Preview {
    ContentView()
}
