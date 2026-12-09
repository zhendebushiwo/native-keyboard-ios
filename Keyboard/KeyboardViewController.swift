import UIKit

enum KeyLayer {
    case letters
    case numbers
    case symbols
}

enum KeyAction {
    case text(String)
    case shift
    case delete
    case space
    case newline
    case layer(KeyLayer)
    case globe
}

final class KeyButton: UIButton {
    var action: KeyAction = .text("")
    var isSpecial = false
    var isAccent = false

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.55 : 1.0 }
    }
}

final class KeyboardViewController: UIInputViewController {

    // MARK: - State
    private var layer: KeyLayer = .letters
    private var shiftOn = false
    private var capsLock = false
    private var lastShiftTap = Date.distantPast
    private var typed = ""
    private var lastSpaceTap = Date.distantPast
    private var allKeys: [KeyButton] = []
    private var deleteTimer: Timer?
    private var deleteWorkItem: DispatchWorkItem?

    // MARK: - Views
    private let backgroundView = UIView()
    private let candidateBar = UIStackView()
    private let rowsStack = UIStackView()

    private var isDark: Bool { traitCollection.userInterfaceStyle == .dark }

    private let lightBackground = UIColor(red: 0.82, green: 0.83, blue: 0.85, alpha: 1)
    private let darkBackground = UIColor(red: 0.17, green: 0.17, blue: 0.18, alpha: 1)
    private let lightSpecial = UIColor(red: 0.66, green: 0.69, blue: 0.74, alpha: 1)
    private let darkSpecial = UIColor(white: 0.30, alpha: 1)
    private let darkLetter = UIColor(white: 0.42, alpha: 1)

    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        setupBackground()
        setupCandidateBar()
        setupRows()
        buildKeys()
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        styleAllKeys()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        backgroundView.backgroundColor = isDark ? darkBackground : lightBackground
        styleAllKeys()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        updateReturnKeyTitle()
        updateCandidates()
    }

    // MARK: - Setup
    private func setupBackground() {
        backgroundView.translatesAutoresizingMaskIntoConstraints = false
        backgroundView.backgroundColor = isDark ? darkBackground : lightBackground
        view.addSubview(backgroundView)
        NSLayoutConstraint.activate([
            backgroundView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            backgroundView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            backgroundView.topAnchor.constraint(equalTo: view.topAnchor),
            backgroundView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    private func setupCandidateBar() {
        candidateBar.axis = .horizontal
        candidateBar.alignment = .center
        candidateBar.distribution = .fill
        candidateBar.spacing = 26
        candidateBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(candidateBar)

        NSLayoutConstraint.activate([
            candidateBar.topAnchor.constraint(equalTo: view.topAnchor, constant: 4),
            candidateBar.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            candidateBar.heightAnchor.constraint(equalToConstant: 36)
        ])

        let h = view.heightAnchor.constraint(equalToConstant: 256)
        h.priority = UILayoutPriority(999)
        h.isActive = true
    }

    private func setupRows() {
        rowsStack.axis = .vertical
        rowsStack.spacing = 12
        rowsStack.distribution = .fill
        rowsStack.alignment = .fill
        rowsStack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(rowsStack)

        NSLayoutConstraint.activate([
            rowsStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 3),
            rowsStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -3),
            rowsStack.topAnchor.constraint(equalTo: candidateBar.bottomAnchor, constant: 4),
            rowsStack.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -8)
        ])
    }

    // MARK: - Key factory
    private func makeKey(_ title: String, action: KeyAction, special: Bool = false, accent: Bool = false, fontSize: CGFloat = 23, attachTap: Bool = true) -> KeyButton {
        let key = KeyButton(type: .custom)
        key.action = action
        key.isSpecial = special
        key.isAccent = accent
        key.setTitle(title, for: .normal)
        key.titleLabel?.font = UIFont.systemFont(ofSize: fontSize, weight: special ? .regular : .regular)
        key.titleLabel?.adjustsFontSizeToFitWidth = true
        key.titleLabel?.minimumScaleFactor = 0.6
        key.layer.cornerRadius = 5
        key.layer.masksToBounds = false
        if attachTap { key.addTarget(self, action: #selector(handleKey(_:)), for: .touchUpInside) }
        allKeys.append(key)
        return key
    }

    private func makeImageKey(_ systemName: String, action: KeyAction, special: Bool = true, pointSize: CGFloat = 19) -> KeyButton {
        let key = makeKey("", action: action, special: special, fontSize: pointSize)
        let config = UIImage.SymbolConfiguration(pointSize: pointSize, weight: .regular)
        let image = UIImage(systemName: systemName, withConfiguration: config)?.withRenderingMode(.alwaysTemplate)
        key.setImage(image, for: .normal)
        return key
    }

    // MARK: - Rows
    private func rowStack(_ keys: [UIButton], spacing: CGFloat = 6) -> UIStackView {
        let stack = UIStackView(arrangedSubviews: keys)
        stack.axis = .horizontal
        stack.spacing = spacing
        stack.distribution = .fillEqually
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.heightAnchor.constraint(equalToConstant: 42).isActive = true
        return stack
    }

    private func buildKeys() {
        rowsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        allKeys.removeAll()

        switch layer {
        case .letters:
            rowsStack.addArrangedSubview(letterRowOne())
            rowsStack.addArrangedSubview(letterRowTwo())
            rowsStack.addArrangedSubview(letterRowThree())
        case .numbers:
            rowsStack.addArrangedSubview(rowStack(["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"].map { makeKey($0, action: .text($0)) }))
            rowsStack.addArrangedSubview(rowStack(["-", "/", ":", ";", "(", ")", "¥", "&", "@", "\""].map { makeKey($0, action: .text($0)) }))
            rowsStack.addArrangedSubview(symbolThirdRow(modeKey: "#+=", mode: .symbols))
        case .symbols:
            rowsStack.addArrangedSubview(rowStack(["[", "]", "{", "}", "#", "%", "^", "*", "+", "="].map { makeKey($0, action: .text($0)) }))
            rowsStack.addArrangedSubview(rowStack(["_", "\\", "|", "~", "<", ">", "€", "£", "¥", "•"].map { makeKey($0, action: .text($0)) }))
            rowsStack.addArrangedSubview(symbolThirdRow(modeKey: "123", mode: .numbers))
        }

        rowsStack.addArrangedSubview(bottomRow())
        for key in allKeys {
            if case .delete = key.action {
                key.addTarget(self, action: #selector(deleteTouchDown), for: .touchDown)
                key.addTarget(self, action: #selector(deleteTouchUp), for: [.touchUpInside, .touchUpOutside, .touchCancel])
            }
        }
        styleAllKeys()
        updateReturnKeyTitle()
        updateCandidates()
    }

    private func letterTitle(_ letter: String) -> String {
        shiftOn ? letter.uppercased() : letter
    }

    private func letterRowOne() -> UIStackView {
        let letters = ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p"]
        return rowStack(letters.map { makeKey(letterTitle($0), action: .text(letterTitle($0))) })
    }

    private func letterRowTwo() -> UIView {
        let letters = ["a", "s", "d", "f", "g", "h", "j", "k", "l"]
        let stack = rowStack(letters.map { makeKey(letterTitle($0), action: .text(letterTitle($0))) })
        let wrapper = UIView()
        wrapper.translatesAutoresizingMaskIntoConstraints = false
        wrapper.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: wrapper.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: wrapper.centerYAnchor),
            stack.widthAnchor.constraint(equalTo: wrapper.widthAnchor, multiplier: 0.90),
            wrapper.heightAnchor.constraint(equalToConstant: 42)
        ])
        return wrapper
    }

    private func letterRowThree() -> UIStackView {
        let shiftName = capsLock ? "capslock.fill" : (shiftOn ? "shift.fill" : "shift")
        let shiftKey = makeImageKey(shiftName, action: .shift, pointSize: 19)
        let deleteKey = makeImageKey("delete.left", action: .delete, pointSize: 17)
        let letters = ["z", "x", "c", "v", "b", "n", "m"]
        let lettersStack = rowStack(letters.map { makeKey(letterTitle($0), action: .text(letterTitle($0))) })

        let row = UIStackView(arrangedSubviews: [shiftKey, lettersStack, deleteKey])
        row.axis = .horizontal
        row.spacing = 6
        row.distribution = .fill
        row.translatesAutoresizingMaskIntoConstraints = false
        row.heightAnchor.constraint(equalToConstant: 42).isActive = true
        NSLayoutConstraint.activate([
            shiftKey.widthAnchor.constraint(equalTo: row.widthAnchor, multiplier: 0.13),
            deleteKey.widthAnchor.constraint(equalTo: row.widthAnchor, multiplier: 0.13)
        ])
        return row
    }

    private func symbolThirdRow(modeKey: String, mode: KeyLayer) -> UIStackView {
        let modeButton = makeKey(modeKey, action: .layer(mode), special: true, fontSize: 16)
        let deleteKey = makeImageKey("delete.left", action: .delete, pointSize: 17)
        let chars = [",", ".", "?", "!", "'"]
        let charsStack = rowStack(chars.map { makeKey($0, action: .text($0)) })

        let row = UIStackView(arrangedSubviews: [modeButton, charsStack, deleteKey])
        row.axis = .horizontal
        row.spacing = 6
        row.distribution = .fill
        row.translatesAutoresizingMaskIntoConstraints = false
        row.heightAnchor.constraint(equalToConstant: 42).isActive = true
        NSLayoutConstraint.activate([
            modeButton.widthAnchor.constraint(equalTo: row.widthAnchor, multiplier: 0.15),
            deleteKey.widthAnchor.constraint(equalTo: row.widthAnchor, multiplier: 0.13)
        ])
        return row
    }

    private func bottomRow() -> UIStackView {
        let layerKey: KeyButton
        if layer == .letters {
            layerKey = makeKey("123", action: .layer(.numbers), special: true, fontSize: 15)
        } else {
            layerKey = makeKey("ABC", action: .layer(.letters), special: true, fontSize: 15)
        }

        let globeKey = makeImageKey("globe", action: .globe, special: true, pointSize: 18)
        globeKey.isHidden = !needsInputModeSwitchKey

        let spaceKey = makeKey("空格", action: .space, special: false, fontSize: 16, attachTap: false)
        spaceKey.addTarget(self, action: #selector(spaceTapped), for: .touchUpInside)

        let returnKey = makeKey("换行", action: .newline, special: true, fontSize: 15)
        returnKey.tag = 9001

        let row = UIStackView(arrangedSubviews: [layerKey, globeKey, spaceKey, returnKey])
        row.axis = .horizontal
        row.spacing = 6
        row.distribution = .fill
        row.translatesAutoresizingMaskIntoConstraints = false
        row.heightAnchor.constraint(equalToConstant: 42).isActive = true
        NSLayoutConstraint.activate([
            layerKey.widthAnchor.constraint(equalTo: row.widthAnchor, multiplier: 0.14),
            globeKey.widthAnchor.constraint(equalTo: row.widthAnchor, multiplier: 0.11),
            returnKey.widthAnchor.constraint(equalTo: row.widthAnchor, multiplier: 0.25)
        ])

        return row
    }

    // MARK: - Styling
    private func styleAllKeys() {
        let dark = isDark
        for key in allKeys {
            key.layer.cornerRadius = 5
            key.layer.masksToBounds = false
            key.setTitleColor(dark ? .white : .black, for: .normal)
            key.tintColor = dark ? .white : .black

            if key.isSpecial || key.isAccent {
                key.backgroundColor = dark ? darkSpecial : lightSpecial
            } else {
                key.backgroundColor = dark ? darkLetter : .white
            }

            if dark {
                key.layer.shadowOpacity = 0
            } else {
                key.layer.shadowColor = UIColor.black.cgColor
                key.layer.shadowOffset = CGSize(width: 0, height: 1)
                key.layer.shadowOpacity = 0.30
                key.layer.shadowRadius = 0
            }
        }
    }

    private func updateReturnKeyTitle() {
        guard let key = allKeys.first(where: { $0.tag == 9001 }) else { return }
        var title = "换行"
        switch textDocumentProxy.returnKeyType ?? .default {
        case .go: title = "前往"
        case .google: title = "搜索"
        case .join: title = "加入"
        case .next: title = "下一项"
        case .route: title = "路线"
        case .search: title = "搜索"
        case .send: title = "发送"
        case .yahoo: title = "搜索"
        case .done: title = "完成"
        case .emergencyCall: title = "紧急"
        case .continue: title = "继续"
        default: title = "换行"
        }
        key.setTitle(title, for: .normal)
    }

    // MARK: - Candidates
    private func updateCandidates() {
        candidateBar.arrangedSubviews.forEach { $0.removeFromSuperview() }

        let current = typed.split(separator: " ").last.map(String.init) ?? ""
        let word = current.lowercased()

        var suggestions: [String] = []
        if !word.isEmpty {
            suggestions = Self.dictionary.filter { $0.hasPrefix(word) && $0 != word }.prefix(3).map { shiftOn ? $0.capitalized : $0 }
        }
        if suggestions.isEmpty {
            return
        }

        for s in suggestions {
            let button = UIButton(type: .system)
            button.setTitle(s, for: .normal)
            button.titleLabel?.font = UIFont.systemFont(ofSize: 17)
            button.setTitleColor(isDark ? .white : .black, for: .normal)
            button.addTarget(self, action: #selector(insertSuggestion(_:)), for: .touchUpInside)
            candidateBar.addArrangedSubview(button)
        }
    }

    @objc private func insertSuggestion(_ sender: UIButton) {
        guard let word = sender.title(for: .normal) else { return }
        let current = typed.split(separator: " ").last.map(String.init) ?? ""
        if !current.isEmpty {
            for _ in 0..<current.count { textDocumentProxy.deleteBackward() }
            typed = String(typed.dropLast(current.count))
        }
        textDocumentProxy.insertText(word + " ")
        typed += word + " "
        updateCandidates()
    }

    private static let dictionary: [String] = [
        "a", "about", "after", "again", "all", "also", "am", "an", "and", "any",
        "are", "as", "at", "back", "be", "because", "been", "before", "but", "by",
        "can", "come", "could", "day", "did", "do", "does", "don", "down", "each",
        "even", "first", "for", "from", "get", "go", "good", "had", "has", "have",
        "he", "her", "here", "him", "his", "how", "i", "if", "in", "into",
        "is", "it", "its", "just", "know", "like", "little", "look", "made", "make",
        "many", "me", "more", "most", "my", "new", "no", "not", "now", "of",
        "on", "one", "only", "or", "other", "our", "out", "over", "people", "say",
        "see", "she", "should", "so", "some", "still", "such", "take", "than", "that",
        "the", "their", "them", "then", "there", "these", "they", "think", "this", "time",
        "to", "two", "up", "us", "use", "very", "want", "was", "way", "we",
        "well", "were", "what", "when", "which", "who", "will", "with", "would", "you",
        "your", "hello", "thanks", "please", "sorry", "goodbye", "morning", "night", "today", "tomorrow"
    ]

    // MARK: - Actions
    @objc private func handleKey(_ sender: KeyButton) {
        switch sender.action {
        case .text(let s):
            textDocumentProxy.insertText(s)
            typed.append(s)
            if shiftOn && !capsLock {
                shiftOn = false
                buildKeys()
            } else {
                updateCandidates()
            }

        case .shift:
            handleShift()

        case .delete:
            break

        case .space:
            break

        case .newline:
            textDocumentProxy.insertText("\n")
            typed = ""
            updateCandidates()

        case .layer(let target):
            layer = target
            shiftOn = false
            capsLock = false
            buildKeys()

        case .globe:
            advanceToNextInputMode()
        }
    }

    private func handleShift() {
        let now = Date()
        if capsLock {
            capsLock = false
            shiftOn = false
        } else if shiftOn && now.timeIntervalSince(lastShiftTap) < 0.4 {
            capsLock = true
            shiftOn = true
        } else {
            shiftOn = true
        }
        lastShiftTap = now
        buildKeys()
    }

    @objc private func spaceTapped() {
        let now = Date()
        if now.timeIntervalSince(lastSpaceTap) < 0.35 {
            textDocumentProxy.insertText(". ")
            typed = ""
            updateCandidates()
            lastSpaceTap = Date.distantPast
            return
        }
        textDocumentProxy.insertText(" ")
        typed.append(" ")
        updateCandidates()
        lastSpaceTap = now
    }

    @objc private func deleteTouchDown() {
        deleteBackwardOnce()
        let work = DispatchWorkItem { [weak self] in
            self?.deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] _ in
                self?.deleteBackwardOnce()
            }
        }
        deleteWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    @objc private func deleteTouchUp() {
        deleteWorkItem?.cancel()
        deleteWorkItem = nil
        deleteTimer?.invalidate()
        deleteTimer = nil
    }

    private func deleteBackwardOnce() {
        textDocumentProxy.deleteBackward()
        if !typed.isEmpty { typed.removeLast() }
        updateCandidates()
    }
}
