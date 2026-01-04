//
//  PhotoGridCell.swift
//  WaveDemo
//
//  Created by un on 2025/12/29.
//

import UIKit
import Photos

class PhotoGridCell: UICollectionViewCell {
    static let identifier = "PhotoGridCell"
    let imageView: UIImageView = {
        let iv = UIImageView()
        iv.contentMode = .scaleAspectFill
        iv.clipsToBounds = true
        iv.translatesAutoresizingMaskIntoConstraints = false
        iv.backgroundColor = .secondarySystemBackground
        return iv
    }()
    
    // The circle area for selection
    let selectionButton: UIButton = {
        let btn = UIButton()
        btn.translatesAutoresizingMaskIntoConstraints = false
        // Increase touch target
        btn.contentEdgeInsets = UIEdgeInsets(top: 5, left: 5, bottom: 5, right: 5)
        return btn
    }()
    
    // The visual indicator (circle with number or empty ring)
    private let indicatorView: UIView = {
        let v = UIView()
        v.translatesAutoresizingMaskIntoConstraints = false
        v.layer.cornerRadius = 12
        v.layer.borderWidth = 1.5
        v.layer.borderColor = UIColor.white.cgColor
        v.backgroundColor = UIColor.clear
        v.isUserInteractionEnabled = false
        return v
    }()
    
    private let numberLabel: UILabel = {
        let lbl = UILabel()
        lbl.translatesAutoresizingMaskIntoConstraints = false
        lbl.textColor = .white
        lbl.font = UIFont.systemFont(ofSize: 12, weight: .bold)
        lbl.textAlignment = .center
        lbl.isHidden = true
        return lbl
    }()
    
    // 视频时长标签
    private let durationLabel: UILabel = {
        let lbl = UILabel()
        lbl.translatesAutoresizingMaskIntoConstraints = false
        lbl.textColor = .white
        lbl.font = UIFont.systemFont(ofSize: 11, weight: .medium)
        lbl.textAlignment = .right
        lbl.isHidden = true
        return lbl
    }()
    
    // 视频播放图标
    private let videoIcon: UIImageView = {
        let iv = UIImageView()
        iv.image = UIImage(systemName: "play.fill")
        iv.tintColor = .white
        iv.translatesAutoresizingMaskIntoConstraints = false
        iv.isHidden = true
        return iv
    }()
    
    var onSelectionTap: (() -> Void)?
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.addSubview(imageView)
        contentView.addSubview(selectionButton)
        contentView.addSubview(durationLabel)
        contentView.addSubview(videoIcon)
        selectionButton.addSubview(indicatorView)
        indicatorView.addSubview(numberLabel)
        
        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: contentView.topAnchor),
            imageView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            imageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            
            selectionButton.topAnchor.constraint(equalTo: contentView.topAnchor),
            selectionButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            selectionButton.widthAnchor.constraint(equalToConstant: 40),
            selectionButton.heightAnchor.constraint(equalToConstant: 40),
            
            indicatorView.topAnchor.constraint(equalTo: selectionButton.topAnchor, constant: 6),
            indicatorView.trailingAnchor.constraint(equalTo: selectionButton.trailingAnchor, constant: -6),
            indicatorView.widthAnchor.constraint(equalToConstant: 24),
            indicatorView.heightAnchor.constraint(equalToConstant: 24),
            
            numberLabel.centerXAnchor.constraint(equalTo: indicatorView.centerXAnchor),
            numberLabel.centerYAnchor.constraint(equalTo: indicatorView.centerYAnchor),
            
            durationLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 4),
            durationLabel.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -4),
            
            videoIcon.leadingAnchor.constraint(equalTo: durationLabel.leadingAnchor, constant: -2),
            videoIcon.centerYAnchor.constraint(equalTo: durationLabel.centerYAnchor),
            videoIcon.widthAnchor.constraint(equalToConstant: 12),
            videoIcon.heightAnchor.constraint(equalToConstant: 12)
        ])
        
        selectionButton.addTarget(self, action: #selector(didTapSelection), for: .touchUpInside)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    @objc private func didTapSelection() {
        onSelectionTap?()
    }
    
    func configure(with asset: PHAsset, selectionIndex: Int?) {
        // Load image
        let scale = UIScreen.main.scale
        let size = CGSize(width: contentView.bounds.width * scale, height: contentView.bounds.height * scale)
        AssetManager.shared.requestImage(for: asset, targetSize: size) { [weak self] image in
            self?.imageView.image = image
        }
        
        // 显示视频信息
        if asset.mediaType == .video {
            videoIcon.isHidden = false
            durationLabel.isHidden = false
            let duration = Int(asset.duration)
            let minutes = duration / 60
            let seconds = duration % 60
            durationLabel.text = String(format: "%d:%02d", minutes, seconds)
        } else {
            videoIcon.isHidden = true
            durationLabel.isHidden = true
        }
        
        if let index = selectionIndex {
            // Selected
            indicatorView.backgroundColor = .systemRed
            indicatorView.layer.borderColor = UIColor.clear.cgColor
            numberLabel.isHidden = false
            numberLabel.text = "\(index)"
        } else {
            // Unselected
            indicatorView.backgroundColor = UIColor.black.withAlphaComponent(0.2)
            indicatorView.layer.borderColor = UIColor.white.cgColor
            numberLabel.isHidden = true
        }
    }
    
    override func prepareForReuse() {
        super.prepareForReuse()
        imageView.image = nil
        durationLabel.text = nil
        videoIcon.isHidden = true
        durationLabel.isHidden = true
        onSelectionTap = nil
    }
}

// Bottom Preview Cell
class PreviewRemoveCell: UICollectionViewCell {
    static let identifier = "PreviewRemoveCell"
    
    let imageView: UIImageView = {
        let iv = UIImageView()
        iv.contentMode = .scaleAspectFill
        iv.clipsToBounds = true
        iv.translatesAutoresizingMaskIntoConstraints = false
        iv.layer.cornerRadius = 2
        return iv
    }()
    
    let removeButton: UIButton = {
        let btn = UIButton()
        btn.translatesAutoresizingMaskIntoConstraints = false
//        btn.backgroundColor = UIColor.black.withAlphaComponent(0.5)
        btn.setImage(UIImage(systemName: "xmark.circle.fill"), for: .normal)
        btn.tintColor = UIColor.white.withAlphaComponent(0.7)
//        btn.layer.cornerRadius = 8
        return btn
    }()
    
    // 视频图标
    private let videoIcon: UIImageView = {
        let iv = UIImageView()
        iv.contentMode = .scaleAspectFit
        iv.image = UIImage(systemName: "play.fill")
        iv.tintColor = .white
        iv.translatesAutoresizingMaskIntoConstraints = false
        iv.isHidden = true
        return iv
    }()
    
    var onRemove: (() -> Void)?
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.addSubview(imageView)
        contentView.addSubview(removeButton)
        contentView.addSubview(videoIcon)
        
        NSLayoutConstraint.activate([
//            imageView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 6),
            imageView.topAnchor.constraint(equalTo: contentView.topAnchor),
            imageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
//            imageView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -6),
            imageView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            imageView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            
            removeButton.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 3),
            removeButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -3),
            removeButton.widthAnchor.constraint(equalToConstant: 16),
            removeButton.heightAnchor.constraint(equalToConstant: 16),
            
            videoIcon.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            videoIcon.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            videoIcon.widthAnchor.constraint(equalToConstant: 20),
            videoIcon.heightAnchor.constraint(equalToConstant: 20)
        ])
        
        removeButton.addTarget(self, action: #selector(didTapRemove), for: .touchUpInside)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    @objc private func didTapRemove() {
        onRemove?()
    }
    
    func configure(with asset: PHAsset) {
        AssetManager.shared.requestImage(for: asset, targetSize: CGSize(width: 100, height: 100)) { [weak self] image in
            self?.imageView.image = image
        }
        
        // 显示视频图标
        videoIcon.isHidden = asset.mediaType != .video
    }
    
    override func prepareForReuse() {
        super.prepareForReuse()
        imageView.image = nil
        videoIcon.isHidden = true
        onRemove = nil
    }
}
