import UIKit

class DemoAlbumPickerVC: UIViewController {

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .white
        
        let stackView = UIStackView()
        stackView.axis = .vertical
        stackView.spacing = 20
        stackView.translatesAutoresizingMaskIntoConstraints = false
        
        // 全部媒体类型（图片+视频）
        let allButton = createButton(title: "打开相册选择器（图片+视频）", action: #selector(openAllPicker))
        
        // 仅图片
        let imageButton = createButton(title: "打开相册选择器（仅图片）", action: #selector(openImagePicker))
        
        // 仅视频
        let videoButton = createButton(title: "打开相册选择器（仅视频）", action: #selector(openVideoPicker))
        
        stackView.addArrangedSubview(allButton)
        stackView.addArrangedSubview(imageButton)
        stackView.addArrangedSubview(videoButton)
        
        view.addSubview(stackView)
        NSLayoutConstraint.activate([
            stackView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            stackView.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }
    
    private func createButton(title: String, action: Selector) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.titleLabel?.font = UIFont.systemFont(ofSize: 16)
        button.addTarget(self, action: action, for: .touchUpInside)
        return button
    }

    @objc func openAllPicker() {
        // 默认配置：图片和视频都可以选择
        let picker = AlbumPickerViewController(filter: .all, maxImg: 9, maxVideo: 3)
        picker.showTo(vc: self)
    }
    
    @objc func openImagePicker() {
        // 仅图片
        let picker = AlbumPickerViewController(filter: .imagesOnly, maxImg: 1, maxVideo: 0)
        picker.showTo(vc: self)
    }
    
    @objc func openVideoPicker() {
        // 仅视频
        let picker = AlbumPickerViewController(filter: .videosOnly, maxImg: 0, maxVideo: 3)
        picker.showTo(vc: self)
    }
}
