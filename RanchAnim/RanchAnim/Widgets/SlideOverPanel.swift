//
//  SlideOverPanel.swift
//  Widgets
//
//  通用底部滑出面板基座。商店/图鉴/任务三个面板复用它：
//  半透明遮罩 + 圆角卡片 + 标题栏 + 关闭，内容区由子类填充。
//

import UIKit

class SlideOverPanel: UIView {

    let dimming = UIControl()
    let sheet = UIView()
    let titleLabel = UILabel()
    let contentView = UIView()

    private var sheetBottom: NSLayoutConstraint!
    private let sheetHeightRatio: CGFloat

    init(title: String, heightRatio: CGFloat = 0.72) {
        self.sheetHeightRatio = heightRatio
        super.init(frame: .zero)
        buildBase(title: title)
    }

    required init?(coder: NSCoder) { fatalError() }

    private func buildBase(title: String) {
        translatesAutoresizingMaskIntoConstraints = false

        dimming.backgroundColor = UIColor(white: 0, alpha: 0.0)
        dimming.translatesAutoresizingMaskIntoConstraints = false
        dimming.addTarget(self, action: #selector(close), for: .touchUpInside)
        addSubview(dimming)

        sheet.backgroundColor = UIColor(red: 0.98, green: 0.97, blue: 0.94, alpha: 1)
        sheet.layer.cornerRadius = 26
        sheet.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        sheet.translatesAutoresizingMaskIntoConstraints = false
        addSubview(sheet)

        titleLabel.text = title
        titleLabel.font = .systemFont(ofSize: 20, weight: .heavy)
        titleLabel.textColor = UIColor(white: 0.15, alpha: 1)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        sheet.addSubview(titleLabel)

        let closeButton = UIButton(type: .system)
        closeButton.setTitle("✕", for: .normal)
        closeButton.titleLabel?.font = .systemFont(ofSize: 20, weight: .bold)
        closeButton.tintColor = UIColor(white: 0.3, alpha: 1)
        closeButton.setTitleColor(UIColor(white: 0.3, alpha: 1), for: .normal)
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        closeButton.addTarget(self, action: #selector(SlideOverPanel.close), for: .touchUpInside)
        sheet.addSubview(closeButton)

        let grip = UIView()
        grip.backgroundColor = UIColor(white: 0.8, alpha: 1)
        grip.layer.cornerRadius = 2.5
        grip.translatesAutoresizingMaskIntoConstraints = false
        sheet.addSubview(grip)

        contentView.translatesAutoresizingMaskIntoConstraints = false
        sheet.addSubview(contentView)

        sheetBottom = sheet.bottomAnchor.constraint(equalTo: bottomAnchor, constant: 600)

        NSLayoutConstraint.activate([
            dimming.topAnchor.constraint(equalTo: topAnchor),
            dimming.leadingAnchor.constraint(equalTo: leadingAnchor),
            dimming.trailingAnchor.constraint(equalTo: trailingAnchor),
            dimming.bottomAnchor.constraint(equalTo: bottomAnchor),

            sheet.leadingAnchor.constraint(equalTo: leadingAnchor),
            sheet.trailingAnchor.constraint(equalTo: trailingAnchor),
            sheet.heightAnchor.constraint(equalTo: heightAnchor, multiplier: sheetHeightRatio),
            sheetBottom,

            grip.topAnchor.constraint(equalTo: sheet.topAnchor, constant: 10),
            grip.centerXAnchor.constraint(equalTo: sheet.centerXAnchor),
            grip.widthAnchor.constraint(equalToConstant: 40),
            grip.heightAnchor.constraint(equalToConstant: 5),

            titleLabel.topAnchor.constraint(equalTo: sheet.topAnchor, constant: 24),
            titleLabel.leadingAnchor.constraint(equalTo: sheet.leadingAnchor, constant: 20),

            closeButton.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
            closeButton.trailingAnchor.constraint(equalTo: sheet.trailingAnchor, constant: -18),
            closeButton.widthAnchor.constraint(equalToConstant: 40),
            closeButton.heightAnchor.constraint(equalToConstant: 40),

            contentView.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 14),
            contentView.leadingAnchor.constraint(equalTo: sheet.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: sheet.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: sheet.bottomAnchor),
        ])
    }

    // MARK: - 呈现 / 关闭

    func present(in host: UIView) {
        host.addSubview(self)
        topAnchor.constraint(equalTo: host.topAnchor).isActive = true
        leadingAnchor.constraint(equalTo: host.leadingAnchor).isActive = true
        trailingAnchor.constraint(equalTo: host.trailingAnchor).isActive = true
        bottomAnchor.constraint(equalTo: host.bottomAnchor).isActive = true

        layoutIfNeeded()
        sheetBottom.constant = 0
        UIView.animate(withDuration: 0.32, delay: 0, usingSpringWithDamping: 0.86,
                       initialSpringVelocity: 0.5, options: [.curveEaseOut]) {
            self.dimming.backgroundColor = UIColor(white: 0, alpha: 0.4)
            self.layoutIfNeeded()
        }
    }

    @objc func close() {
        sheetBottom.constant = 700
        UIView.animate(withDuration: 0.26, animations: {
            self.dimming.backgroundColor = UIColor(white: 0, alpha: 0)
            self.layoutIfNeeded()
        }, completion: { _ in
            self.removeFromSuperview()
        })
    }
}
