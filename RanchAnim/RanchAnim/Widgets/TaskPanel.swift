//
//  TaskPanel.swift
//  Widgets
//
//  每日任务面板。需求第十一节 Daily Tasks：展示当日任务进度条与奖励，
//  完成后可领取金币/宝石。订阅 TaskProgressEvent 实时刷新进度。
//

import UIKit

final class TaskPanel: SlideOverPanel {

    private weak var world: RanchWorld?
    private let stack = UIStackView()
    private var tokens: [EventToken] = []

    init(world: RanchWorld) {
        self.world = world
        super.init(title: "📋  Daily Tasks", heightRatio: 0.6)
        buildContent()
        bind()
        reload()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func buildContent() {
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 18),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -18),
        ])
    }

    private func bind() {
        guard let world = world else { return }
        tokens.append(world.bus.observe(TaskProgressEvent.self) { [weak self] _ in self?.reload() })
        tokens.append(world.bus.observe(NewRanchDayEvent.self) { [weak self] _ in self?.reload() })
    }

    private func reload() {
        guard let world = world else { return }
        stack.arrangedSubviews.forEach { $0.removeFromParent2() }
        for task in world.ledger.tasks {
            stack.addArrangedSubview(taskRow(task))
        }
    }

    private func taskRow(_ task: DailyTask) -> UIView {
        let row = UIView()
        row.backgroundColor = .white
        row.layer.cornerRadius = 14
        row.translatesAutoresizingMaskIntoConstraints = false

        let caption = UILabel()
        caption.text = task.caption
        caption.font = .systemFont(ofSize: 14, weight: .semibold)
        caption.textColor = UIColor(white: 0.18, alpha: 1)

        let reward = UILabel()
        reward.text = task.rewardCaption
        reward.font = .systemFont(ofSize: 12, weight: .medium)
        reward.textColor = UIColor(white: 0.45, alpha: 1)

        // 进度条。
        let track = UIView()
        track.backgroundColor = UIColor(white: 0.9, alpha: 1)
        track.layer.cornerRadius = 5
        track.translatesAutoresizingMaskIntoConstraints = false

        let fill = UIView()
        let ratio = CGFloat(task.progress) / CGFloat(max(1, task.target))
        fill.backgroundColor = task.isComplete
            ? UIColor(red: 0.3, green: 0.7, blue: 0.4, alpha: 1)
            : UIColor(red: 0.4, green: 0.6, blue: 0.85, alpha: 1)
        fill.layer.cornerRadius = 5
        fill.translatesAutoresizingMaskIntoConstraints = false
        track.addSubview(fill)

        let progressText = UILabel()
        progressText.text = "\(task.progress)/\(task.target)"
        progressText.font = .systemFont(ofSize: 11, weight: .medium)
        progressText.textColor = UIColor(white: 0.5, alpha: 1)

        let textStack = UIStackView(arrangedSubviews: [caption, reward])
        textStack.axis = .vertical
        textStack.spacing = 2
        textStack.translatesAutoresizingMaskIntoConstraints = false

        let action = UIButton(type: .system)
        action.translatesAutoresizingMaskIntoConstraints = false
        if task.claimed {
            action.setTitle("Claimed ✓", for: .normal)
            action.setTitleColor(UIColor(white: 0.6, alpha: 1), for: .normal)
            action.titleLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
            action.isEnabled = false
        } else if task.isComplete {
            action.setTitle("Claim", for: .normal)
            action.setTitleColor(.white, for: .normal)
            action.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
            action.backgroundColor = UIColor(red: 0.95, green: 0.7, blue: 0.2, alpha: 1)
            action.contentEdgeInsets = UIEdgeInsets(top: 6, left: 14, bottom: 6, right: 14)
            action.layer.cornerRadius = 13
            action.addAction(for: .touchUpInside) { [weak self] in
                self?.world?.claimTask(task.id)
                self?.reload()
            }
        } else {
            action.setTitle("In progress", for: .normal)
            action.setTitleColor(UIColor(white: 0.6, alpha: 1), for: .normal)
            action.titleLabel?.font = .systemFont(ofSize: 12, weight: .medium)
            action.isEnabled = false
        }

        row.addSubview(textStack)
        row.addSubview(track)
        row.addSubview(progressText)
        row.addSubview(action)

        NSLayoutConstraint.activate([
            textStack.topAnchor.constraint(equalTo: row.topAnchor, constant: 12),
            textStack.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 14),

            action.centerYAnchor.constraint(equalTo: textStack.centerYAnchor),
            action.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
            action.leadingAnchor.constraint(greaterThanOrEqualTo: textStack.trailingAnchor, constant: 8),

            track.topAnchor.constraint(equalTo: textStack.bottomAnchor, constant: 10),
            track.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 14),
            track.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
            track.heightAnchor.constraint(equalToConstant: 10),
            track.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -12),

            fill.leadingAnchor.constraint(equalTo: track.leadingAnchor),
            fill.topAnchor.constraint(equalTo: track.topAnchor),
            fill.bottomAnchor.constraint(equalTo: track.bottomAnchor),
            fill.widthAnchor.constraint(equalTo: track.widthAnchor, multiplier: max(0.02, min(1, ratio))),

            progressText.centerYAnchor.constraint(equalTo: track.centerYAnchor),
            progressText.trailingAnchor.constraint(equalTo: track.trailingAnchor, constant: -6),
        ])
        return row
    }
}
