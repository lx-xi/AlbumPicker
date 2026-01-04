//
//  PhotoPreviewCell.swift
//  WaveDemo
//
//  Created by un on 2025/12/29.
//

import UIKit
import Photos
import AVFoundation

class PhotoPreviewCell: UICollectionViewCell, UIScrollViewDelegate {
    static let identifier = "PhotoPreviewCell"
    
    private let scrollView: UIScrollView = {
        let sv = UIScrollView()
        sv.translatesAutoresizingMaskIntoConstraints = false
        sv.minimumZoomScale = 1.0
        sv.maximumZoomScale = 3.0
        sv.showsHorizontalScrollIndicator = false
        sv.showsVerticalScrollIndicator = false
        return sv
    }()
    
    private let imageView: UIImageView = {
        let iv = UIImageView()
        iv.contentMode = .scaleAspectFit
        iv.translatesAutoresizingMaskIntoConstraints = false
        return iv
    }()
    
    // 视频播放相关
    private var player: AVPlayer?
    private var playerLayer: AVPlayerLayer?
    private let playButton: UIButton = {
        let btn = UIButton(type: .custom)
        let config = UIImage.SymbolConfiguration(pointSize: 60)
        btn.setImage(UIImage(systemName: "play.circle.fill")?.withConfiguration(config), for: .normal)
        btn.tintColor = .white
        btn.translatesAutoresizingMaskIntoConstraints = false
        btn.isHidden = true
        return btn
    }()
    
    private var currentAsset: PHAsset?
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.backgroundColor = .black
        
        contentView.addSubview(scrollView)
        scrollView.addSubview(imageView)
        contentView.addSubview(playButton)
        
        scrollView.delegate = self
        
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: contentView.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            
            imageView.centerXAnchor.constraint(equalTo: scrollView.centerXAnchor),
            imageView.centerYAnchor.constraint(equalTo: scrollView.centerYAnchor),
            imageView.widthAnchor.constraint(equalTo: scrollView.widthAnchor),
            imageView.heightAnchor.constraint(equalTo: scrollView.heightAnchor),
            
            playButton.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            playButton.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            playButton.widthAnchor.constraint(equalToConstant: 80),
            playButton.heightAnchor.constraint(equalToConstant: 80)
        ])
        
        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        scrollView.addGestureRecognizer(doubleTap)
        
        playButton.addTarget(self, action: #selector(handlePlayButtonTap), for: .touchUpInside)
        
        // 监听应用进入后台/前台
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(applicationDidEnterBackground),
            name: UIApplication.didEnterBackgroundNotification,
            object: nil
        )
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(applicationWillEnterForeground),
            name: UIApplication.willEnterForegroundNotification,
            object: nil
        )
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    deinit {
        stopVideo()
        NotificationCenter.default.removeObserver(self)
    }
    
    override func prepareForReuse() {
        super.prepareForReuse()
        scrollView.zoomScale = 1.0
        imageView.image = nil
        stopVideo()
        currentAsset = nil
        // 确保播放按钮隐藏
        playButton.isHidden = true
    }
    
    override func layoutSubviews() {
        super.layoutSubviews()
        playerLayer?.frame = contentView.bounds
    }
    
    func configure(with asset: PHAsset) {
        currentAsset = asset
        
        // 停止之前的视频播放
        stopVideo()
        
        // 确保播放按钮初始状态正确
        playButton.isHidden = true
        
        if asset.mediaType == .video {
            // 视频：显示缩略图和播放按钮
            playButton.isHidden = false
            scrollView.isScrollEnabled = false
            scrollView.minimumZoomScale = 1.0
            scrollView.maximumZoomScale = 1.0
            
            // 加载视频缩略图
            let size = CGSize(width: UIScreen.main.bounds.width * UIScreen.main.scale,
                              height: UIScreen.main.bounds.height * UIScreen.main.scale)
            AssetManager.shared.requestImage(for: asset, targetSize: size, contentMode: .aspectFit) { [weak self] image in
                guard let self = self, self.currentAsset == asset else { return }
                self.imageView.image = image
            }
        } else {
            // 图片：正常显示，确保播放按钮隐藏
            playButton.isHidden = true
            scrollView.isScrollEnabled = true
            scrollView.minimumZoomScale = 1.0
            scrollView.maximumZoomScale = 3.0
            
            // Request high quality image
            let size = CGSize(width: UIScreen.main.bounds.width * UIScreen.main.scale,
                              height: UIScreen.main.bounds.height * UIScreen.main.scale)
            
            AssetManager.shared.requestImage(for: asset, targetSize: size, contentMode: .aspectFit) { [weak self] image in
                guard let self = self, self.currentAsset == asset else { return }
                self.imageView.image = image
            }
        }
    }
    
    @objc private func handlePlayButtonTap() {
        guard let asset = currentAsset, asset.mediaType == .video else { return }
        
        if player != nil && player?.rate != 0 {
            // 正在播放，暂停
            pauseVideo()
        } else {
            // 开始播放
            playVideo()
        }
    }
    
    private func playVideo() {
        guard let asset = currentAsset, asset.mediaType == .video else { return }
        
        if player == nil {
            // 创建播放器
            AssetManager.shared.requestVideoPlayerItem(for: asset) { [weak self] playerItem in
                guard let self = self, let playerItem = playerItem else { return }
                
                DispatchQueue.main.async {
                    self.player = AVPlayer(playerItem: playerItem)
                    self.playerLayer = AVPlayerLayer(player: self.player)
                    self.playerLayer?.frame = self.contentView.bounds
                    self.playerLayer?.videoGravity = .resizeAspect
                    
                    if let playerLayer = self.playerLayer {
                        self.contentView.layer.insertSublayer(playerLayer, above: self.imageView.layer)
                    }
                    
                    self.player?.play()
                    self.playButton.isHidden = true
                    
                    // 监听播放结束
                    NotificationCenter.default.addObserver(
                        self,
                        selector: #selector(self.playerDidFinishPlaying),
                        name: .AVPlayerItemDidPlayToEndTime,
                        object: playerItem
                    )
                }
            }
        } else {
            // 恢复播放
            player?.play()
            playButton.isHidden = true
        }
    }
    
    private func pauseVideo() {
        player?.pause()
        playButton.isHidden = false
    }
    
    private func stopVideo() {
        player?.pause()
        player = nil
        playerLayer?.removeFromSuperlayer()
        playerLayer = nil
        if currentAsset?.mediaType == .video {
            playButton.isHidden = false
        } else {
            playButton.isHidden = true
        }
        
        NotificationCenter.default.removeObserver(self, name: .AVPlayerItemDidPlayToEndTime, object: nil)
    }
    
    // 公共方法，供外部调用停止视频播放
    func stopVideoPlayback() {
        stopVideo()
    }
    
    @objc private func playerDidFinishPlaying() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.player?.seek(to: .zero)
            self.playButton.isHidden = false
            self.contentView.bringSubviewToFront(self.playButton)
        }
    }
    
    @objc private func applicationDidEnterBackground() {
        pauseVideo()
    }
    
    @objc private func applicationWillEnterForeground() {
        // 可以选择自动恢复播放，这里不自动恢复
    }
    
    func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        return imageView
    }
    
    @objc private func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
        if scrollView.zoomScale > 1.0 {
            scrollView.setZoomScale(1.0, animated: true)
        } else {
            let point = gesture.location(in: imageView)
            let size = scrollView.bounds.size
            let w = size.width / scrollView.maximumZoomScale
            let h = size.height / scrollView.maximumZoomScale
            let rect = CGRect(x: point.x - w/2, y: point.y - h/2, width: w, height: h)
            scrollView.zoom(to: rect, animated: true)
        }
    }
}
