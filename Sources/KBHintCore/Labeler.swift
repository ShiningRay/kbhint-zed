import Foundation

/// Turns Zed action ids into short, readable labels. Curated Vim hints supply
/// most user-facing labels; this is the fallback for everything else.
public enum Labeler {
    private static let curated: [String: String] = [
        "vim::Left": "左移",
        "vim::Right": "右移",
        "vim::Up": "上移",
        "vim::Down": "下移",
        "vim::NextWordStart": "下一词",
        "vim::PreviousWordStart": "上一词",
        "vim::NextWordEnd": "词尾",
        "vim::StartOfLine": "行首",
        "vim::EndOfLine": "行尾",
        "vim::StartOfDocument": "文件头",
        "vim::EndOfDocument": "文件尾",
        "vim::InsertBefore": "插入",
        "vim::InsertAfter": "追加",
        "vim::InsertLineBelow": "下行插入",
        "vim::InsertLineAbove": "上行插入",
        "vim::Delete": "删除",
        "vim::Change": "修改",
        "vim::Yank": "复制",
        "vim::Paste": "粘贴",
        "vim::Undo": "撤销",
        "vim::Redo": "重做",
        "vim::Visual": "可视",
        "vim::VisualLine": "可视行",
        "vim::VisualBlock": "可视块",
        "vim::Search": "搜索",
        "vim::SearchBackwards": "反搜",
        "vim::SearchNext": "下个",
        "vim::SearchPrevious": "上个",
        "vim::PushOperator": "操作符",
        "vim::PushObject": "文本对象",
        "vim::ClearOperators": "取消",
        "vim::MoveToNext": "查找",
        "vim::MoveToPrevious": "反向查找",
        "vim::ToggleComments": "注释",
        "vim::ToggleCase": "大小写",
        "vim::JoinLines": "合并行",
        "vim::Indent": "缩进",
        "vim::Outdent": "反缩进",
        "vim::Fold": "折叠",
        "vim::Hover": "悬停",
        "vim::Register": "寄存器",
        "vim::RepeatLast": "重复",
        "vim::MacroRecord": "录制",
        "vim::MacroPlay": "宏",
        "vim::Escape": "退出",
        "vim::NormalBefore": "普通",
        "vim::CurrentLine": "当前行",
    ]

    private static let shortVim: [String: String] = [
        "vim::PushObject": "对象",
        "vim::PushOperator": "操作",
        "vim::ClearOperators": "取消",
        "vim::NextWordStart": "下一词",
        "vim::PreviousWordStart": "上一词",
        "vim::NextWordEnd": "词尾",
        "vim::StartOfLine": "行首",
        "vim::EndOfLine": "行尾",
    ]

    public static func shortLabel(for action: String) -> String {
        if let curated = shortVim[action] { return curated }
        let name = action.components(separatedBy: "::").last ?? action
        return humanize(name)
    }

    public static func longLabel(for action: String) -> String {
        if let curated = curated[action] { return curated }
        let name = action.components(separatedBy: "::").last ?? action
        return humanize(name)
    }

    public static func humanize(_ identifier: String) -> String {
        var words: [String] = []
        var current = ""
        for char in identifier {
            if char == "_" {
                if !current.isEmpty { words.append(current); current = "" }
                continue
            }
            if char.isUppercase, !current.isEmpty, current.last?.isUppercase == false {
                words.append(current)
                current = String(char)
                continue
            }
            current.append(char)
        }
        if !current.isEmpty { words.append(current) }
        guard !words.isEmpty else { return identifier }
        return words.enumerated()
            .map { index, word in
                index == 0 ? word.lowercased() : word.lowercased()
            }
            .joined(separator: " ")
    }
}
