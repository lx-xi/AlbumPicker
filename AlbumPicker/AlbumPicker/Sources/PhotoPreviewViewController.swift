//
//  PhotoPreviewViewController.swift
//  WaveDemo
//
//  Created by un on 2025/12/29.
//

import UIKit
import Photos

protocol PhotoPreviewDelegate: AnyObject {
    func photoPreviewDidToggleSelection(for asset: PHAsset)
    func photoPreviewDidConfirm()
    func photoPreviewDidSingleConfirm(for asset: PHAsset)
    func photoPreviewSelectedAssets() -> [PHAsset]
    func photoPreviewMaxSelectionReached() -> Bool
    func photoPreviewCanSelectAsset(_ asset: PHAsset) -> Bool
}

class PhotoPreviewViewController: UIViewController {
    
    // MARK: - Properties
    var assets: [PHAsset] = []
    var initialIndex: Int = 0
    weak var delegate: PhotoPreviewDelegate?
    var isSingleSelectionMode: Bool = false  // 单选模式
    
    private var currentIndex: Int = 0
    private var isToolbarHidden = false
    
    // MARK: - UI
    private lazy var collectionView: UICollectionView = {
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .horizontal
        layout.itemSize = UIScreen.main.bounds.size
        layout.minimumInteritemSpacing = 0
        layout.minimumLineSpacing = 0
        
        let cv = UICollectionView(frame: .zero, collectionViewLayout: layout)
        cv.backgroundColor = .black
        cv.isPagingEnabled = true
        cv.showsHorizontalScrollIndicator = false
        cv.translatesAutoresizingMaskIntoConstraints = false
        cv.register(PhotoPreviewCell.self, forCellWithReuseIdentifier: PhotoPreviewCell.identifier)
        return cv
    }()
    
    private let topBar: UIView = {
        let v = UIView()
        v.backgroundColor = UIColor.black.withAlphaComponent(0.5)
        v.translatesAutoresizingMaskIntoConstraints = false
        return v
    }()
    
    private let backButton: UIButton = {
        let btn = UIButton(type: .system)
        btn.setImage(UIImage(systemName: "chevron.left"), for: .normal)
        btn.tintColor = .white
        btn.translatesAutoresizingMaskIntoConstraints = false
        return btn
    }()
    
    private let selectionButton: UIButton = {
        let btn = UIButton()
        btn.translatesAutoresizingMaskIntoConstraints = false
        // Visuals similar to grid cell
        btn.layer.cornerRadius = 15
        btn.layer.borderWidth = 1.5
        btn.layer.borderColor = UIColor.white.cgColor
        btn.backgroundColor = UIColor.clear
        btn.setTitleColor(.white, for: .normal)
        btn.titleLabel?.font = UIFont.systemFont(ofSize: 14, weight: .bold)
        return btn
    }()
    
    // 单选模式下的确定按钮
    private let confirmSingleTypeButton: UIButton = {
        let btn = UIButton()
        btn.setTitle("确定", for: .normal)
        btn.setTitleColor(.white, for: .normal)
        btn.titleLabel?.font = UIFont.systemFont(ofSize: 12, weight: .medium)
        btn.backgroundColor = .systemRed
        btn.layer.cornerRadius = 6
        btn.contentEdgeInsets = UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)
        btn.translatesAutoresizingMaskIntoConstraints = false
        btn.isHidden = true
        return btn
    }()
    
    private let bottomView: BottomView = {
        let v = BottomView(frame: .zero, fromPreview: true)
        v.translatesAutoresizingMaskIntoConstraints = false
        v.previewCollectionView.isHidden = true // Hide preview strip in large view usually? Or keep it?
        // Let's keep consistent with typical pickers: usually they show it or just the count.
        // The screenshot shows preview strip is in the main picker.
        // For this preview, let's keep the bottom bar simple or reuse BottomView but maybe hide the strip if it takes too much space?
        // Actually, many pickers show the strip here too. Let's keep it visible for now, logic is shared.
        return v
    }()
    
    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        currentIndex = initialIndex
        
        setupUI()
        updateSelectionState()
        
        // Scroll to initial
        DispatchQueue.main.async {
            let indexPath = IndexPath(item: self.initialIndex, section: 0)
            self.collectionView.scrollToItem(at: indexPath, at: .centeredHorizontally, animated: false)
        }
    }
    
    private func setupUI() {
        view.addSubview(collectionView)
        view.addSubview(topBar)
        topBar.addSubview(backButton)
        topBar.addSubview(selectionButton)
        topBar.addSubview(confirmSingleTypeButton)
        view.addSubview(bottomView)
        
        NSLayoutConstraint.activate([
            collectionView.topAnchor.constraint(equalTo: view.topAnchor),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            
            topBar.topAnchor.constraint(equalTo: view.topAnchor),
            topBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            topBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            topBar.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 44),
            
            backButton.leadingAnchor.constraint(equalTo: topBar.leadingAnchor, constant: 16),
            backButton.bottomAnchor.constraint(equalTo: topBar.bottomAnchor, constant: -10),
            
            selectionButton.trailingAnchor.constraint(equalTo: topBar.trailingAnchor, constant: -16),
            selectionButton.centerYAnchor.constraint(equalTo: backButton.centerYAnchor),
            selectionButton.widthAnchor.constraint(equalToConstant: 30),
            selectionButton.heightAnchor.constraint(equalToConstant: 30),
            
            confirmSingleTypeButton.trailingAnchor.constraint(equalTo: topBar.trailingAnchor, constant: -16),
            confirmSingleTypeButton.centerYAnchor.constraint(equalTo: backButton.centerYAnchor),
            
            bottomView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bottomView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        
        collectionView.dataSource = self
        collectionView.delegate = self
        
        backButton.addTarget(self, action: #selector(didTapBack), for: .touchUpInside)
        selectionButton.addTarget(self, action: #selector(didTapSelection), for: .touchUpInside)
        confirmSingleTypeButton.addTarget(self, action: #selector(didTapSingleConfirm), for: .touchUpInside)
        
        // Single tap to toggle controls
        let tap = UITapGestureRecognizer(target: self, action: #selector(toggleControls))
        view.addGestureRecognizer(tap)
        
        // 根据模式更新UI
        updateUIForMode()
        
        // Setup Bottom View (Reuse logic slightly)
        // We need to sync the bottom view state with the main picker
        refreshBottomView()
        
        bottomView.onConfirmTap = { [weak self] in
            self?.dismiss(animated: false)
            self?.delegate?.photoPreviewDidConfirm()
        }
        
        // Sync bottom view preview list
        // Note: The BottomView in this VC is separate instance. We need to feed it data.
        // Ideally we should extract BottomView logic to be driven by a view model or shared state.
        // For now, we will just manually update it.
        bottomView.previewCollectionView.dataSource = self
        bottomView.previewCollectionView.delegate = self
    }
    
    @objc private func didTapBack() {
        dismiss(animated: true)
    }
    
    @objc private func didTapSingleConfirm() {
        // 单选模式下，确认选择当前资产
        guard currentIndex < assets.count else { return }
        let asset = assets[currentIndex]
        dismiss(animated: false)
        delegate?.photoPreviewDidSingleConfirm(for: asset)
    }
    
    private func updateUIForMode() {
        if isSingleSelectionMode {
            selectionButton.isHidden = true
            bottomView.isHidden = true
            confirmSingleTypeButton.isHidden = false
        } else {
            selectionButton.isHidden = false
            bottomView.isHidden = false
            confirmSingleTypeButton.isHidden = true
        }
    }
    
    @objc private func didTapSelection() {
        guard currentIndex < assets.count else { return }
        let asset = assets[currentIndex]
        
        // Check if we can select
        if !isAssetSelected(asset) {
            if delegate?.photoPreviewCanSelectAsset(asset) == false {
                return
            }
        }
        
        delegate?.photoPreviewDidToggleSelection(for: asset)
        updateSelectionState()
        refreshBottomView()
    }
    
    @objc private func toggleControls() {
        isToolbarHidden.toggle()
        UIView.animate(withDuration: 0.3) {
            self.topBar.alpha = self.isToolbarHidden ? 0 : 1
            self.bottomView.alpha = self.isToolbarHidden ? 0 : 1
        }
    }
    
    private func isAssetSelected(_ asset: PHAsset) -> Bool {
        guard let selected = delegate?.photoPreviewSelectedAssets() else { return false }
        return selected.contains(asset)
    }
    
    private func updateSelectionState() {
        guard currentIndex < assets.count else { return }
        let asset = assets[currentIndex]
        
        if let selected = delegate?.photoPreviewSelectedAssets(),
           let index = selected.firstIndex(of: asset) {
            selectionButton.backgroundColor = .systemRed
            selectionButton.layer.borderColor = UIColor.clear.cgColor
            selectionButton.setTitle("\(index + 1)", for: .normal)
        } else {
            selectionButton.backgroundColor = UIColor.black.withAlphaComponent(0.2)
            selectionButton.layer.borderColor = UIColor.white.cgColor
            selectionButton.setTitle(nil, for: .normal)
        }
    }
    
    private func refreshBottomView() {
        guard let selected = delegate?.photoPreviewSelectedAssets() else { return }
        bottomView.updateCount(selected.count)
        bottomView.previewCollectionView.reloadData()
        
        // Scroll to end if needed, similar to main picker
        if !selected.isEmpty {
             let lastIdx = IndexPath(item: selected.count - 1, section: 0)
             // Only scroll if we added? For now simple logic
             // bottomView.previewCollectionView.scrollToItem(at: lastIdx, at: .right, animated: true)
        }
    }
}

// MARK: - UICollectionView DataSource & Delegate
extension PhotoPreviewViewController: UICollectionViewDataSource, UICollectionViewDelegate {
    
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        if collectionView == self.collectionView {
            return assets.count
        } else {
            // Preview strip
            return delegate?.photoPreviewSelectedAssets().count ?? 0
        }
    }
    
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        if collectionView == self.collectionView {
            guard let cell = collectionView.dequeueReusableCell(withReuseIdentifier: PhotoPreviewCell.identifier, for: indexPath) as? PhotoPreviewCell else {
                return UICollectionViewCell()
            }
            cell.configure(with: assets[indexPath.item])
            return cell
        } else {
            // Preview strip
             guard let cell = collectionView.dequeueReusableCell(withReuseIdentifier: PreviewRemoveCell.identifier, for: indexPath) as? PreviewRemoveCell else {
                return UICollectionViewCell()
            }
            
            if let selected = delegate?.photoPreviewSelectedAssets() {
                let asset = selected[indexPath.item]
                cell.configure(with: asset)
                
                cell.onRemove = { [weak self] in
                    self?.delegate?.photoPreviewDidToggleSelection(for: asset)
                    self?.updateSelectionState()
                    self?.refreshBottomView()
                }
            }
            return cell
        }
    }
    
    // Track page change
    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        if scrollView == collectionView {
            let width = scrollView.frame.width
            let newIndex = Int(scrollView.contentOffset.x / width)
            
            // 停止之前页面的视频播放
            if newIndex != currentIndex {
                stopVideoOnVisibleCells()
            }
            
            currentIndex = newIndex
            updateSelectionState()
        }
    }
    
    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        if scrollView == collectionView {
            // 开始滚动时停止视频播放
            stopVideoOnVisibleCells()
        }
    }
    
    private func stopVideoOnVisibleCells() {
        // 停止所有可见单元格的视频播放
        collectionView.visibleCells.forEach { cell in
            if let previewCell = cell as? PhotoPreviewCell {
                previewCell.stopVideoPlayback()
            }
        }
    }
}
