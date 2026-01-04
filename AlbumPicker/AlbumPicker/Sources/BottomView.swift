//
//  BottomView.swift
//  WaveDemo
//
//  Created by un on 2025/12/29.
//

import UIKit

class BottomView: UIView {
    let fromPreview: Bool
    
    // MARK: - UI Components
    private lazy var blurView: UIVisualEffectView = {
        let effect = UIBlurEffect(style: .dark)
        let v = UIVisualEffectView(effect: effect)
        v.translatesAutoresizingMaskIntoConstraints = false
        return v
    }()
    
    let previewCollectionView: UICollectionView = {
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .horizontal
        layout.itemSize = CGSize(width: 60, height: 60)
        layout.minimumInteritemSpacing = 8
        layout.minimumLineSpacing = 8
        layout.sectionInset = UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 16)
        
        let cv = UICollectionView(frame: .zero, collectionViewLayout: layout)
        cv.backgroundColor = .clear
        cv.showsHorizontalScrollIndicator = false
        cv.translatesAutoresizingMaskIntoConstraints = false
        cv.register(PreviewRemoveCell.self, forCellWithReuseIdentifier: PreviewRemoveCell.identifier)
        return cv
    }()
    
    private let separatorLine: UIView = {
        let v = UIView()
        v.backgroundColor = UIColor.white.withAlphaComponent(0.1)
        v.translatesAutoresizingMaskIntoConstraints = false
        v.isHidden = true
        return v
    }()
    
    private let toolbarView: UIView = {
        let v = UIView()
        v.backgroundColor = .clear
        v.translatesAutoresizingMaskIntoConstraints = false
        return v
    }()
    
    let originalButton: UIButton = {
        let btn = UIButton(type: .custom)
        btn.setTitle(" 原图", for: .normal)
        btn.setTitleColor(.white, for: .normal)
        btn.titleLabel?.font = UIFont.systemFont(ofSize: 14)
        btn.setImage(UIImage(systemName: "circle"), for: .normal)
        btn.setImage(UIImage(systemName: "checkmark.circle.fill"), for: .selected)
        btn.tintColor = .systemRed // For the checkmark
        btn.translatesAutoresizingMaskIntoConstraints = false
        return btn
    }()
    
    let countLabel: UILabel = {
        let lbl = UILabel()
        lbl.text = "已选0"
        lbl.textColor = .white
        lbl.font = UIFont.systemFont(ofSize: 14, weight: .medium)
        lbl.translatesAutoresizingMaskIntoConstraints = false
        return lbl
    }()
    
    let confirmButton: UIButton = {
        let btn = UIButton()
        btn.setTitle("确定", for: .normal)
        btn.setTitleColor(.white, for: .normal)
        btn.titleLabel?.font = UIFont.systemFont(ofSize: 12, weight: .medium)
        btn.backgroundColor = .systemRed
        btn.layer.cornerRadius = 6
        btn.contentEdgeInsets = UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)
        btn.translatesAutoresizingMaskIntoConstraints = false
        return btn
    }()
    
    // MARK: - Callbacks
    var onOriginalTap: ((Bool) -> Void)?
    var onConfirmTap: (() -> Void)?
    
    private var isOriginal: Bool = false
    
    init(frame: CGRect, fromPreview: Bool = false) {
        self.fromPreview = fromPreview
        super.init(frame: frame)
        backgroundColor = .black
        
        if fromPreview {
            addSubview(blurView)
        }
        addSubview(previewCollectionView)
        addSubview(separatorLine)
        addSubview(toolbarView)
        
        toolbarView.addSubview(originalButton)
        toolbarView.addSubview(countLabel)
        toolbarView.addSubview(confirmButton)
        
        setupConstraints()
        
        originalButton.addTarget(self, action: #selector(handleOriginalTap), for: .touchUpInside)
        confirmButton.addTarget(self, action: #selector(handleConfirmTap), for: .touchUpInside)
        
        // 设置圆角
        layer.cornerRadius = 16
        layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        clipsToBounds = true
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private func setupConstraints() {
        let collectionHeight: CGFloat = fromPreview ? 0 : 60
        if fromPreview {
            NSLayoutConstraint.activate([
                blurView.topAnchor.constraint(equalTo: topAnchor),
                blurView.leadingAnchor.constraint(equalTo: leadingAnchor),
                blurView.trailingAnchor.constraint(equalTo: trailingAnchor),
                blurView.bottomAnchor.constraint(equalTo: bottomAnchor)
            ])
        }
        NSLayoutConstraint.activate([
            // Toolbar 放在最上面 (Height 50 + Safe Area)
            toolbarView.topAnchor.constraint(equalTo: topAnchor),
            toolbarView.leadingAnchor.constraint(equalTo: leadingAnchor),
            toolbarView.trailingAnchor.constraint(equalTo: trailingAnchor),
            toolbarView.heightAnchor.constraint(equalToConstant: 52),
            
            // Original Button
            originalButton.centerYAnchor.constraint(equalTo: toolbarView.centerYAnchor),
            originalButton.leadingAnchor.constraint(equalTo: toolbarView.leadingAnchor, constant: 16),
            
            // Count Label
            countLabel.centerYAnchor.constraint(equalTo: toolbarView.centerYAnchor),
            countLabel.centerXAnchor.constraint(equalTo: toolbarView.centerXAnchor),
            
            // Confirm Button
            confirmButton.centerYAnchor.constraint(equalTo: toolbarView.centerYAnchor),
            confirmButton.trailingAnchor.constraint(equalTo: toolbarView.trailingAnchor, constant: -16),
            
            separatorLine.topAnchor.constraint(equalTo: toolbarView.bottomAnchor),
            separatorLine.leadingAnchor.constraint(equalTo: leadingAnchor),
            separatorLine.trailingAnchor.constraint(equalTo: trailingAnchor),
            separatorLine.heightAnchor.constraint(equalToConstant: 0.5),
            
            // Preview Collection View (Height 60) 放在下面
            previewCollectionView.topAnchor.constraint(equalTo: toolbarView.bottomAnchor),
            previewCollectionView.leadingAnchor.constraint(equalTo: leadingAnchor),
            previewCollectionView.trailingAnchor.constraint(equalTo: trailingAnchor),
            previewCollectionView.bottomAnchor.constraint(equalTo: safeAreaLayoutGuide.bottomAnchor, constant: -12),
            previewCollectionView.heightAnchor.constraint(equalToConstant: collectionHeight)
        ])
    }
    
    @objc private func handleOriginalTap() {
        isOriginal.toggle()
        originalButton.isSelected = isOriginal
        // Update tint color logic if needed, system images handle it mostly
        originalButton.tintColor = isOriginal ? .systemRed : .lightGray
        onOriginalTap?(isOriginal)
    }
    
    @objc private func handleConfirmTap() {
        onConfirmTap?()
    }
    
    func updateCount(_ count: Int) {
        countLabel.text = "已选\(count)"
        confirmButton.isEnabled = count > 0
        confirmButton.alpha = count > 0 ? 1.0 : 0.5
        
        // Hide preview if empty? Screenshot shows it existing.
        // We can keep it visible even if empty, or collapse it.
        // Let's keep it visible for simplicity as per screenshot structure.
    }
}
