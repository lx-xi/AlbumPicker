//
//  AlbumListViewController.swift
//  WaveDemo
//
//  Created by un on 2025/12/29.
//

import UIKit
import Photos

class AlbumListViewController: UITableViewController {
    
    var albums: [AlbumModel] = []
    var onSelect: ((AlbumModel) -> Void)?
    
    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
        tableView.rowHeight = 60
        tableView.separatorInset = UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 0)
        tableView.backgroundColor = .systemBackground
    }
    
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return albums.count
    }
    
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        let album = albums[indexPath.row]
        
        // Simple configuration
        var content = cell.defaultContentConfiguration()
        content.text = album.title
        content.secondaryText = "\(album.count)"
        content.imageProperties.maximumSize = CGSize(width: 40, height: 40)
        content.imageProperties.cornerRadius = 4
        
        // Fetch last image as thumbnail
        if let lastAsset = album.fetchResult.firstObject {
             AssetManager.shared.requestImage(for: lastAsset, targetSize: CGSize(width: 80, height: 80)) { image in
                 DispatchQueue.main.async {
                     // Check if cell is still visible/valid for this index path could be better,
                     // but for simple list this is usually fine or we rely on cell reuse clearing
                     if tableView.cellForRow(at: indexPath) == cell {
                        var updatedContent = cell.defaultContentConfiguration()
                        updatedContent.text = album.title
                        updatedContent.secondaryText = "\(album.count)"
                        updatedContent.image = image
                        updatedContent.imageProperties.maximumSize = CGSize(width: 40, height: 40)
                        updatedContent.imageProperties.cornerRadius = 4
                        cell.contentConfiguration = updatedContent
                     }
                 }
             }
        }
        
        cell.contentConfiguration = content
        cell.accessoryType = .disclosureIndicator
        return cell
    }
    
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let album = albums[indexPath.row]
        onSelect?(album)
        dismiss(animated: true)
    }
}
