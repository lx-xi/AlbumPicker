//
//  AssetManager.swift
//  WaveDemo
//
//  Created by un on 2025/12/29.
//

import Photos
import UIKit
import AVFoundation

struct AlbumModel {
    let title: String
    let count: Int
    let fetchResult: PHFetchResult<PHAsset>
    let collection: PHAssetCollection?
}

class AssetManager {
    static let shared = AssetManager()
    
    private init() {}
    
    // Request permission
    func requestAuthorization(completion: @escaping (PHAuthorizationStatus) -> Void) {
        let status = PHPhotoLibrary.authorizationStatus()
        switch status {
        case .authorized, .limited:
            DispatchQueue.main.async {
                completion(status)
            }
        case .notDetermined:
            PHPhotoLibrary.requestAuthorization { newStatus in
                DispatchQueue.main.async {
                    completion(newStatus)
                }
            }
        default:
            DispatchQueue.main.async {
                completion(status)
            }
        }
    }
    
    // 获取当前权限状态
    func currentAuthorizationStatus() -> PHAuthorizationStatus {
        return PHPhotoLibrary.authorizationStatus()
    }
    // 获取当前权限是否为受限访问权限
    func isPHAuthorizationStatusLimited() -> Bool {
        if #available(iOS 14, *) {
            let status = PHPhotoLibrary.authorizationStatus(for: PHAccessLevel.readWrite)
            if (status == .limited) {
                return true
            }
        }
        return false
    }
    
    // 获取"最近项目"相册
    func fetchRecentCollection(mediaTypes: [PHAssetMediaType]? = nil) -> PHAssetCollection? {
        let options = PHFetchOptions()
        let smartAlbums = PHAssetCollection.fetchAssetCollections(with: .smartAlbum, subtype: .smartAlbumUserLibrary, options: options)
        return smartAlbums.firstObject
    }
    
    // Fetch all assets (default "Recents" logic)
    func fetchAssets(in collection: PHAssetCollection? = nil, mediaTypes: [PHAssetMediaType]? = nil) -> PHFetchResult<PHAsset> {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        
        // 如果指定了媒体类型，添加过滤条件
        if let mediaTypes = mediaTypes, !mediaTypes.isEmpty {
            let predicates = mediaTypes.map { NSPredicate(format: "mediaType = %d", $0.rawValue) }
            options.predicate = NSCompoundPredicate(orPredicateWithSubpredicates: predicates)
        }
        
        if let collection = collection {
            return PHAsset.fetchAssets(in: collection, options: options)
        } else {
            // 如果没有指定集合，根据媒体类型过滤
            if let mediaTypes = mediaTypes, !mediaTypes.isEmpty {
                if mediaTypes.count == 1 {
                    return PHAsset.fetchAssets(with: mediaTypes[0], options: options)
                } else {
                    // 多个媒体类型，使用 fetchAssets 然后手动过滤
                    let allAssets = PHAsset.fetchAssets(with: options)
                    return allAssets
                }
            } else {
                // 默认只获取图片
                return PHAsset.fetchAssets(with: .image, options: options)
            }
        }
    }
    
    // Fetch Albums
    func fetchAlbums(mediaTypes: [PHAssetMediaType]? = nil) -> [AlbumModel] {
        var albums: [AlbumModel] = []
        
        let options = PHFetchOptions()
        
        // 1. Smart Albums (Recents, Favorites, etc.)
        let smartAlbums = PHAssetCollection.fetchAssetCollections(with: .smartAlbum, subtype: .any, options: options)
        smartAlbums.enumerateObjects { collection, _, _ in
            let fetchOptions = PHFetchOptions()
            // 根据媒体类型过滤
            if let mediaTypes = mediaTypes, !mediaTypes.isEmpty {
                let predicates = mediaTypes.map { NSPredicate(format: "mediaType = %d", $0.rawValue) }
                fetchOptions.predicate = NSCompoundPredicate(orPredicateWithSubpredicates: predicates)
            } else {
                fetchOptions.predicate = NSPredicate(format: "mediaType = %d", PHAssetMediaType.image.rawValue)
            }
            let assets = PHAsset.fetchAssets(in: collection, options: fetchOptions)
            
            if assets.count > 0 {
                // Fix for "Recent" being called "Recents" or translated
                let title = collection.localizedTitle ?? "Unknown"
                if collection.assetCollectionSubtype == .smartAlbumUserLibrary {
                     // Insert at top
                    albums.insert(AlbumModel(title: title, count: assets.count, fetchResult: self.fetchAssets(in: collection, mediaTypes: mediaTypes), collection: collection), at: 0)
                } else {
                    albums.append(AlbumModel(title: title, count: assets.count, fetchResult: self.fetchAssets(in: collection, mediaTypes: mediaTypes), collection: collection))
                }
            }
        }
        
        // 2. User Albums
        let userAlbums = PHAssetCollection.fetchAssetCollections(with: .album, subtype: .any, options: options)
        userAlbums.enumerateObjects { collection, _, _ in
            let fetchOptions = PHFetchOptions()
            // 根据媒体类型过滤
            if let mediaTypes = mediaTypes, !mediaTypes.isEmpty {
                let predicates = mediaTypes.map { NSPredicate(format: "mediaType = %d", $0.rawValue) }
                fetchOptions.predicate = NSCompoundPredicate(orPredicateWithSubpredicates: predicates)
            } else {
                fetchOptions.predicate = NSPredicate(format: "mediaType = %d", PHAssetMediaType.image.rawValue)
            }
            let assets = PHAsset.fetchAssets(in: collection, options: fetchOptions)
            
            if assets.count > 0 {
                albums.append(AlbumModel(title: collection.localizedTitle ?? "Unknown", count: assets.count, fetchResult: self.fetchAssets(in: collection, mediaTypes: mediaTypes), collection: collection))
            }
        }
        
        return albums
    }
    
    // Get image for asset
    func requestImage(for asset: PHAsset, targetSize: CGSize, contentMode: PHImageContentMode = .aspectFill, completion: @escaping (UIImage?) -> Void) {
        let manager = PHImageManager.default()
        let options = PHImageRequestOptions()
        options.isNetworkAccessAllowed = true
        options.deliveryMode = .opportunistic
        options.isSynchronous = false // Ensure async
        
        manager.requestImage(for: asset, targetSize: targetSize, contentMode: contentMode, options: options) { image, info in
            // Handle degraded images or final images
            if let image = image {
                completion(image)
            }
        }
    }
    
    // Get video player item for asset
    func requestVideoPlayerItem(for asset: PHAsset, completion: @escaping (AVPlayerItem?) -> Void) {
        let manager = PHImageManager.default()
        let options = PHVideoRequestOptions()
        options.isNetworkAccessAllowed = true
        options.deliveryMode = .automatic
        
        manager.requestPlayerItem(forVideo: asset, options: options) { playerItem, info in
            completion(playerItem)
        }
    }
}
