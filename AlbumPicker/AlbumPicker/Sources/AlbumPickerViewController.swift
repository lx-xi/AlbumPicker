//
//  AlbumPickerViewController.swift
//  WaveDemo
//
//  Created by un on 2025/12/29.
//

import UIKit
import Photos
import PhotosUI

// 媒体类型配置
@objc enum MediaTypeFilter: Int {
    case all = 0          // 图片和视频
    case imagesOnly = 1   // 仅图片
    case videosOnly = 2   // 仅视频
}

// 配置结构
struct AlbumPickerConfiguration {
    var maxImageSelection: Int = 9
    var maxVideoSelection: Int = 1
    var mediaTypeFilter: MediaTypeFilter = .all
//    var allowsMultipleSelection: Bool = true  // 是否允许多选，false时为单选模式
    var authorizationLimited: Bool = false //是否未“受限访问”权限
    
    var allowedMediaTypes: [PHAssetMediaType] {
        switch mediaTypeFilter {
        case .all:
            return [.image, .video]
        case .imagesOnly:
            return [.image]
        case .videosOnly:
            return [.video]
        }
    }
    
    var isSingleSelection: Bool {
//        return !allowsMultipleSelection || (maxImageSelection == 1 && maxVideoSelection == 1 && mediaTypeFilter != .all)
        return (maxImageSelection == 1 && maxVideoSelection == 0) || (maxImageSelection == 0 && maxVideoSelection == 1)
    }
}

@objc
public class AlbumPickerViewController: UIViewController {
    // Public
    var didFinishPickingPhotosHandle:((_ photos: [UIImage], _ assets: [PHAsset], _ isSelectOriginalPhoto: Bool) -> Void)?
    
    // MARK: - Properties
    private var configuration: AlbumPickerConfiguration = AlbumPickerConfiguration()
    
    private var fetchResult: PHFetchResult<PHAsset>?
    private var selectedAssets: [PHAsset] = []
    private var currentCollection: PHAssetCollection?  // 当前选中的相册
    private var currentAlbumTitle: String = "全部照片" {
        didSet {
            titleButton.setTitle(currentAlbumTitle + " ", for: .normal)
            titleButton.sizeToFit()
        }
    }
    
    // MARK: - UI
    private lazy var titleButton: UIButton = {
        let btn = UIButton(type: .system)
        btn.backgroundColor = UIColor.white.withAlphaComponent(0.1)
        btn.layer.cornerRadius = 14
        btn.setTitle("全部照片 ", for: .normal)
        let config = UIImage.SymbolConfiguration(pointSize: 12)
        btn.setImage(UIImage(systemName: "chevron.down", withConfiguration: config), for: .normal)
        btn.tintColor = .white
        btn.titleLabel?.font = UIFont.systemFont(ofSize: 14, weight: .medium)
        btn.semanticContentAttribute = .forceRightToLeft
        btn.contentEdgeInsets = UIEdgeInsets(top: 7, left: 8, bottom: 7, right: 8)
        btn.addTarget(self, action: #selector(didTapTitleView), for: .touchUpInside)
        return btn
    }()
    
    private lazy var collectionView: UICollectionView = {
        let layout = UICollectionViewFlowLayout()
        let width = (UIScreen.main.bounds.width - 5 * 2) / 4 // 4 columns, 2px spacing?
        layout.itemSize = CGSize(width: width, height: width)
        layout.minimumInteritemSpacing = 2
        layout.minimumLineSpacing = 2
        
        let cv = UICollectionView(frame: .zero, collectionViewLayout: layout)
        cv.backgroundColor = UIColor.clear//.systemBackground
        cv.translatesAutoresizingMaskIntoConstraints = false
        cv.register(PhotoGridCell.self, forCellWithReuseIdentifier: PhotoGridCell.identifier)
        return cv
    }()
    
    private let bottomView: BottomView = {
        let v = BottomView(frame: .zero, fromPreview: false)
        v.translatesAutoresizingMaskIntoConstraints = false
        return v
    }()
    
    // collectionView 的底部约束，用于动态调整
    private var collectionViewBottomConstraint: NSLayoutConstraint?
    
    // 权限提示视图
    private let permissionView: UIView = {
        let v = UIView()
        v.backgroundColor = UIColor(red: 51.0/255.0, green: 51.0/255.0, blue: 51.0/255.0, alpha: 1)
        v.translatesAutoresizingMaskIntoConstraints = false
        v.isHidden = true
        return v
    }()
    
    private let permissionIcon: UIImageView = {
        let iv = UIImageView()
        iv.image = UIImage(systemName: "photo.on.rectangle")
        iv.tintColor = .white
        iv.contentMode = .scaleAspectFit
        iv.translatesAutoresizingMaskIntoConstraints = false
        return iv
    }()
    
    private let permissionTitleLabel: UILabel = {
        let lbl = UILabel()
        lbl.text = "需要访问相册权限"
        lbl.textColor = .white
        lbl.font = UIFont.systemFont(ofSize: 18, weight: .semibold)
        lbl.textAlignment = .center
        lbl.translatesAutoresizingMaskIntoConstraints = false
        return lbl
    }()
    
    private let permissionMessageLabel: UILabel = {
        let lbl = UILabel()
        lbl.text = "请在设置中开启相册权限，以便选择照片和视频"
        lbl.textColor = .lightGray
        lbl.font = UIFont.systemFont(ofSize: 14)
        lbl.textAlignment = .center
        lbl.numberOfLines = 0
        lbl.translatesAutoresizingMaskIntoConstraints = false
        return lbl
    }()
    
    private let permissionButton: UIButton = {
        let btn = UIButton(type: .system)
        btn.setTitle("前往设置", for: .normal)
        btn.setTitleColor(.white, for: .normal)
        btn.titleLabel?.font = UIFont.systemFont(ofSize: 16, weight: .medium)
        btn.backgroundColor = .systemBlue
        btn.layer.cornerRadius = 8
        btn.contentEdgeInsets = UIEdgeInsets(top: 12, left: 24, bottom: 12, right: 24)
        btn.translatesAutoresizingMaskIntoConstraints = false
        return btn
    }()
    
    private var authorizationStatus: PHAuthorizationStatus = .notDetermined
    
    // MARK: - Lifecycle
    init(filter: MediaTypeFilter, maxImg: Int, maxVideo: Int) {
        self.configuration = AlbumPickerConfiguration()
        self.configuration.mediaTypeFilter = filter
        self.configuration.maxImageSelection = maxImg
        self.configuration.maxVideoSelection = maxVideo
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    public override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 51.0/255.0, green: 51.0/255.0, blue: 51.0/255.0, alpha: 1)
        configuration.authorizationLimited = AssetManager.shared.isPHAuthorizationStatusLimited()
        setupNavigation()
        setupUI()
        checkPermissionsAndFetch()
    }
    
    public override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // 检查权限状态是否改变（用户可能从设置页面返回）
        let currentStatus = AssetManager.shared.currentAuthorizationStatus()
        if currentStatus != authorizationStatus {
            checkPermissionsAndFetch()
        } else {
            // 即使状态未变，也更新导航栏（可能从受限选择器返回）
            updateNavigationForLimitedAccess()
        }
    }
    
    private func setupNavigation() {
        navigationItem.titleView = titleButton
        
        let closeBtn = UIBarButtonItem(image: UIImage(systemName: "xmark"), style: .plain, target: self, action: #selector(didTapClose))
        closeBtn.tintColor = .white
        navigationItem.leftBarButtonItem = closeBtn
        
        // 受限访问模式下，添加"添加更多照片"按钮
        updateNavigationForLimitedAccess()
        
        navigationController?.navigationBar.barStyle = .black
        navigationController?.navigationBar.tintColor = .white
    }
    
    private func updateNavigationForLimitedAccess() {
        if configuration.authorizationLimited {
            if #available(iOS 14, *) {
                let addMoreBtn = UIButton()
                addMoreBtn.setTitle("添加更多", for: .normal)
                addMoreBtn.setTitleColor(UIColor.white, for: .normal)
                addMoreBtn.titleLabel?.font = UIFont.systemFont(ofSize: 14, weight: .bold)
                addMoreBtn.addTarget(self, action: #selector(didTapAddMorePhotos), for: .touchUpInside)
                addMoreBtn.backgroundColor = UIColor.systemRed
                addMoreBtn.layer.cornerRadius = 6
                addMoreBtn.contentEdgeInsets = UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)
                navigationItem.rightBarButtonItem = UIBarButtonItem(customView: addMoreBtn)
            } else {
                // iOS 14 以下版本不支持受限访问选择器
                navigationItem.rightBarButtonItem = nil
            }
        } else {
            navigationItem.rightBarButtonItem = nil
        }
    }
    
    private func setupUI() {
        view.addSubview(collectionView)
        view.addSubview(bottomView)
        view.addSubview(permissionView)
        
        permissionView.addSubview(permissionIcon)
        permissionView.addSubview(permissionTitleLabel)
        permissionView.addSubview(permissionMessageLabel)
        permissionView.addSubview(permissionButton)
        
        NSLayoutConstraint.activate([
            permissionView.topAnchor.constraint(equalTo: view.topAnchor),
            permissionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            permissionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            permissionView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            
            permissionIcon.centerXAnchor.constraint(equalTo: permissionView.centerXAnchor),
            permissionIcon.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 100),
            permissionIcon.widthAnchor.constraint(equalToConstant: 80),
            permissionIcon.heightAnchor.constraint(equalToConstant: 80),
            
            permissionTitleLabel.topAnchor.constraint(equalTo: permissionIcon.bottomAnchor, constant: 24),
            permissionTitleLabel.leadingAnchor.constraint(equalTo: permissionView.leadingAnchor, constant: 40),
            permissionTitleLabel.trailingAnchor.constraint(equalTo: permissionView.trailingAnchor, constant: -40),
            
            permissionMessageLabel.topAnchor.constraint(equalTo: permissionTitleLabel.bottomAnchor, constant: 12),
            permissionMessageLabel.leadingAnchor.constraint(equalTo: permissionView.leadingAnchor, constant: 40),
            permissionMessageLabel.trailingAnchor.constraint(equalTo: permissionView.trailingAnchor, constant: -40),
            
            permissionButton.topAnchor.constraint(equalTo: permissionMessageLabel.bottomAnchor, constant: 32),
            permissionButton.centerXAnchor.constraint(equalTo: permissionView.centerXAnchor)
        ])
        
        permissionButton.addTarget(self, action: #selector(didTapPermissionButton), for: .touchUpInside)
        
        // 单选模式下，collectionView直接到底部
        if configuration.isSingleSelection {
            NSLayoutConstraint.activate([
                collectionView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
                collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
                collectionView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
            ])
            bottomView.isHidden = true
        } else {
            // 多选模式下，使用可变约束
            collectionView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor).isActive = true
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor).isActive = true
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor).isActive = true
            
            // 初始时 bottomView 隐藏，约束到 safeAreaLayoutGuide
            collectionViewBottomConstraint = collectionView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
            collectionViewBottomConstraint?.isActive = true
            
            NSLayoutConstraint.activate([
                bottomView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                bottomView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
                bottomView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
            ])
            // 多选模式下，初始时没有选择，隐藏 bottomView
            bottomView.isHidden = true
        }
        
        collectionView.dataSource = self
        collectionView.delegate = self
        
        bottomView.previewCollectionView.dataSource = self
        bottomView.previewCollectionView.delegate = self
        
        bottomView.onConfirmTap = { [weak self] in
            guard let self = self else { return }
            print("Confirmed selection of \(self.selectedAssets.count) items")
            self.navigationController?.dismiss(animated: true)
            
//            var imgs: [UIImage] = []
//            var assets: [PHAsset] = []
            self.selectedAssets.forEach { asset in
                
            }
//            didFinishPickingPhotosHandle
        }
        
        bottomView.onOriginalTap = { isOriginal in
            print("Original toggled: \(isOriginal)")
        }
    }
    
    private func checkPermissionsAndFetch() {
        // 先取消之前的注册，避免重复注册
        PHPhotoLibrary.shared().unregisterChangeObserver(self)
        
        AssetManager.shared.requestAuthorization { [weak self] status in
            guard let self = self else { return }
            self.authorizationStatus = status
            
            switch status {
            case .authorized, .limited:
                self.permissionView.isHidden = true
                self.collectionView.isHidden = false
                
                // 默认加载"最近项目"相册
                if let recentCollection = AssetManager.shared.fetchRecentCollection(mediaTypes: self.configuration.allowedMediaTypes) {
                    self.currentCollection = recentCollection
                    self.currentAlbumTitle = recentCollection.localizedTitle ?? "最近项目"
                    self.loadAssets(collection: recentCollection)
                } else {
                    // 如果没有找到"最近项目"，加载全部
                    self.currentCollection = nil
                    self.currentAlbumTitle = "全部照片"
                    self.loadAssets()
                }
                
                // 如果是部分权限，监听权限变化并更新导航栏
                if status == .limited {
                    PHPhotoLibrary.shared().register(self)
                }
                // 更新导航栏按钮
                self.updateNavigationForLimitedAccess()
            case .denied, .restricted:
                self.permissionView.isHidden = false
                self.collectionView.isHidden = true
            case .notDetermined:
                // 这种情况不应该发生，因为 requestAuthorization 会处理
                self.permissionView.isHidden = false
                self.collectionView.isHidden = true
            @unknown default:
                self.permissionView.isHidden = false
                self.collectionView.isHidden = true
            }
        }
    }
    
    @objc private func didTapPermissionButton() {
        // 打开设置页面
        if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(settingsURL)
        }
    }
    
    @available(iOS 14, *)
    @objc private func didTapAddMorePhotos() {
        // 显示系统的受限相册选择器
        PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: self)
    }
    
    deinit {
        // 取消注册权限变化监听
        PHPhotoLibrary.shared().unregisterChangeObserver(self)
    }
    
    private func loadAssets(collection: PHAssetCollection? = nil) {
        // 保存当前相册
        if collection != nil {
            currentCollection = collection
        }
        
        fetchResult = AssetManager.shared.fetchAssets(in: currentCollection, mediaTypes: configuration.allowedMediaTypes)
        DispatchQueue.main.async {
            self.collectionView.reloadData()
            // Reset scroll to top
            if (self.fetchResult?.count ?? 0) > 0 {
                self.collectionView.scrollToItem(at: IndexPath(item: 0, section: 0), at: .top, animated: false)
            }
        }
    }
    
    @objc private func didTapClose() {
        self.navigationController?.dismiss(animated: true)
    }
    
    @objc private func didTapTitleView() {
        // Animate arrow rotation
        UIView.animate(withDuration: 0.2) {
            self.titleButton.imageView?.transform = CGAffineTransform(rotationAngle: .pi)
        }
        
        // Fetch albums
        let albums = AssetManager.shared.fetchAlbums(mediaTypes: configuration.allowedMediaTypes)
        let albumVC = AlbumListViewController()
        albumVC.title = "选择相册"
        albumVC.albums = albums
        albumVC.onSelect = { [weak self] album in
            self?.currentAlbumTitle = album.title
            self?.currentCollection = album.collection
            self?.loadAssets(collection: album.collection)
            // Reset arrow
            UIView.animate(withDuration: 0.2) {
                self?.titleButton.imageView?.transform = .identity
            }
        }
        
        let nav = UINavigationController(rootViewController: albumVC)
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
        }
        nav.presentationController?.delegate = self
        
        present(nav, animated: true)
    }
    
    // MARK: - Logic
    private func toggleSelection(for asset: PHAsset) {
        if configuration.isSingleSelection {
            // 单选模式：直接选择并确认
            selectedAssets = [asset]
            // 单选模式下，直接进入预览，在预览中确认
            // 需要找到asset的索引
            guard let fetchResult = fetchResult else { return }
//            if let index = fetchResult.index(of: asset) {
//                presentPhotoPreviewForSingleSelection(asset: asset, index: index)
//            }
            let index = fetchResult.index(of: asset)
            presentPhotoPreviewForSingleSelection(asset: asset, index: index)
            return
        }
        
        if let index = selectedAssets.firstIndex(of: asset) {
            // Deselect
            selectedAssets.remove(at: index)
        } else {
            // Select - 检查是否超过限制
            if !canSelectAsset(asset) {
                // Show alert or shake
                showMaxSelectionAlert(for: asset)
                return
            }
            selectedAssets.append(asset)
        }
        
        updateUI()
    }
    
    private func presentPhotoPreviewForSingleSelection(asset: PHAsset, index: Int) {
        // 单选模式：直接进入预览
        guard let fetchResult = fetchResult else { return }
        var assets: [PHAsset] = []
        fetchResult.enumerateObjects { a, _, _ in
            assets.append(a)
        }
        
        let previewVC = PhotoPreviewViewController()
        previewVC.assets = assets
        previewVC.initialIndex = index
        previewVC.delegate = self
        previewVC.isSingleSelectionMode = true
        previewVC.modalPresentationStyle = .fullScreen
        present(previewVC, animated: true)
    }
    
    private func canSelectAsset(_ asset: PHAsset) -> Bool {
        let imageCount = selectedAssets.filter { $0.mediaType == .image }.count
        let videoCount = selectedAssets.filter { $0.mediaType == .video }.count
        
        if asset.mediaType == .image {
            return imageCount < configuration.maxImageSelection
        } else if asset.mediaType == .video {
            return videoCount < configuration.maxVideoSelection
        }
        return false
    }
    
    private func showMaxSelectionAlert(for asset: PHAsset) {
        let message: String
        if asset.mediaType == .image {
            message = "最多只能选择\(configuration.maxImageSelection)张图片"
        } else if asset.mediaType == .video {
            message = "最多只能选择\(configuration.maxVideoSelection)个视频"
        } else {
            message = "已达到最大选择数量"
        }
        
        let alert = UIAlertController(title: "提示", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "确定", style: .default))
        present(alert, animated: true)
    }
    
    private func removeAsset(_ asset: PHAsset) {
        if let index = selectedAssets.firstIndex(of: asset) {
            selectedAssets.remove(at: index)
            updateUI()
        }
    }
    
    private func updateUI() {
        // 优化：只更新可见的选中/取消选中的cell，避免整个reload导致闪烁
        let visibleIndexPaths = collectionView.indexPathsForVisibleItems
        for indexPath in visibleIndexPaths {
            if let cell = collectionView.cellForItem(at: indexPath) as? PhotoGridCell,
               let asset = fetchResult?.object(at: indexPath.item) as? PHAsset {
                let index = selectedAssets.firstIndex(of: asset).map { $0 + 1 }
                cell.configure(with: asset, selectionIndex: index)
            }
        }
        
        // 更新BottomView显示状态
        let hasSelections = !selectedAssets.isEmpty
        if configuration.isSingleSelection {
            bottomView.isHidden = true
        } else {
            let shouldShowBottomView = hasSelections
            let wasHidden = bottomView.isHidden
            
            // 只在状态改变时更新约束
            if shouldShowBottomView != !wasHidden {
                // 先更新 bottomView 显示状态
                bottomView.isHidden = !shouldShowBottomView
                
                // 状态改变时，更新约束
                collectionViewBottomConstraint?.isActive = false
                
                if shouldShowBottomView {
                    // 显示 bottomView 时，约束到 bottomView.topAnchor
                    collectionViewBottomConstraint = collectionView.bottomAnchor.constraint(equalTo: bottomView.topAnchor, constant: -10)
                } else {
                    // 隐藏 bottomView 时，约束到 safeAreaLayoutGuide.bottomAnchor
                    collectionViewBottomConstraint = collectionView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
                }
                
                collectionViewBottomConstraint?.isActive = true
                
                // 动画更新布局
                UIView.animate(withDuration: 0.25) {
                    self.view.layoutIfNeeded()
                }
            } else {
                // 状态未改变，只更新显示状态
                bottomView.isHidden = !shouldShowBottomView
            }
        }
        
        if hasSelections && !configuration.isSingleSelection {
            // 直接调用 reloadData，不使用 performBatchUpdates
            bottomView.previewCollectionView.reloadData()
            bottomView.updateCount(selectedAssets.count)
            
            // 延迟滚动，确保数据已加载
            DispatchQueue.main.async {
                if !self.selectedAssets.isEmpty {
                    let lastIdx = IndexPath(item: self.selectedAssets.count - 1, section: 0)
                    self.bottomView.previewCollectionView.scrollToItem(at: lastIdx, at: .right, animated: true)
                }
            }
        } else if !hasSelections && !configuration.isSingleSelection {
            // 没有选择时，确保 count 也更新
            bottomView.updateCount(0)
        }
    }
    private func presentPhotoPreview(with assets: [PHAsset], initialIndex: Int) {
        let previewVC = PhotoPreviewViewController()
        previewVC.assets = assets
        previewVC.initialIndex = initialIndex
        previewVC.delegate = self
        previewVC.modalPresentationStyle = .fullScreen
        present(previewVC, animated: true)
    }
}

// MARK: - Public
extension AlbumPickerViewController {
    public func showTo(vc: UIViewController) {
        let nav = UINavigationController(rootViewController: self)
        nav.modalPresentationStyle = .fullScreen
        vc.present(nav, animated: true)
    }
}

// MARK: - UICollectionView DataSource & Delegate
extension AlbumPickerViewController: UICollectionViewDataSource, UICollectionViewDelegate {
    
    public func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        if collectionView == self.collectionView {
            return fetchResult?.count ?? 0
        } else {
            return selectedAssets.count
        }
    }
    
    public func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        if collectionView == self.collectionView {
            guard let cell = collectionView.dequeueReusableCell(withReuseIdentifier: PhotoGridCell.identifier, for: indexPath) as? PhotoGridCell else {
                return UICollectionViewCell()
            }
            
            if let asset = fetchResult?.object(at: indexPath.item) {
                let selectionIndex = selectedAssets.firstIndex(of: asset).map { $0 + 1 }
                cell.configure(with: asset, selectionIndex: selectionIndex)
                
                cell.onSelectionTap = { [weak self] in
                    self?.toggleSelection(for: asset)
                }
            }
            
            return cell
        } else {
            guard let cell = collectionView.dequeueReusableCell(withReuseIdentifier: PreviewRemoveCell.identifier, for: indexPath) as? PreviewRemoveCell else {
                return UICollectionViewCell()
            }
            
            let asset = selectedAssets[indexPath.item]
            cell.configure(with: asset)
            
            cell.onRemove = { [weak self] in
                self?.removeAsset(asset)
            }
            
            return cell
        }
    }
    
    public func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        collectionView.deselectItem(at: indexPath, animated: false)
        
        if collectionView == self.collectionView {
            // Main grid preview: Show all assets in current fetch result
            guard let fetchResult = fetchResult else { return }
            
            if configuration.isSingleSelection {
                // 单选模式：直接选择并进入预览
                let asset = fetchResult.object(at: indexPath.item)
                presentPhotoPreviewForSingleSelection(asset: asset, index: indexPath.item)
            } else {
                // 多选模式：进入预览
                var assets: [PHAsset] = []
                fetchResult.enumerateObjects { asset, _, _ in
                    assets.append(asset)
                }
                presentPhotoPreview(with: assets, initialIndex: indexPath.item)
            }
        } else {
            // Preview strip: Show only selected assets
            let assets = selectedAssets
            presentPhotoPreview(with: assets, initialIndex: indexPath.item)
        }
    }
}

// MARK: - PhotoPreviewDelegate
extension AlbumPickerViewController: PhotoPreviewDelegate {
    func photoPreviewDidSingleConfirm(for asset: PHAsset) {
        if configuration.isSingleSelection {
            selectedAssets = [asset]
        }
        bottomView.onConfirmTap?()
    }
    
    func photoPreviewDidToggleSelection(for asset: PHAsset) {
        toggleSelection(for: asset)
    }
    
    func photoPreviewDidConfirm() {
        bottomView.onConfirmTap?()
    }
    
    func photoPreviewSelectedAssets() -> [PHAsset] {
        return selectedAssets
    }
    
    func photoPreviewMaxSelectionReached() -> Bool {
        // 这个方法保留用于向后兼容
        return false
    }
    
    func photoPreviewCanSelectAsset(_ asset: PHAsset) -> Bool {
        return canSelectAsset(asset)
    }
}

// MARK: - UIAdaptivePresentationControllerDelegate
extension AlbumPickerViewController: UIAdaptivePresentationControllerDelegate {
    public func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        UIView.animate(withDuration: 0.2) {
            self.titleButton.imageView?.transform = .identity
        }
    }
}

// MARK: - PHPhotoLibraryChangeObserver
extension AlbumPickerViewController: PHPhotoLibraryChangeObserver {
    public func photoLibraryDidChange(_ changeInstance: PHChange) {
        // 部分权限模式下，用户选择完照片后刷新页面
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            let currentStatus = AssetManager.shared.currentAuthorizationStatus()
            
            // 如果权限状态改变，重新检查权限
            if currentStatus != self.authorizationStatus {
                self.authorizationStatus = currentStatus
                self.checkPermissionsAndFetch()
            } else if currentStatus == .limited {
                // 权限状态未变但仍是部分权限，刷新当前相册的数据
                // 保持当前选中的相册，刷新数据
                self.loadAssets(collection: self.currentCollection)
                // 更新导航栏按钮
                self.updateNavigationForLimitedAccess()
            }
        }
    }
}

