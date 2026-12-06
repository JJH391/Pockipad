//
//  SkinStore.swift
//  Pockipad
//
//  터치패드 배경에 깔 '내 사진'을 저장하고 불러온다.
//
//  ※ 사진은 @AppStorage에 넣으면 안 된다. @AppStorage(UserDefaults)는 작은 설정값용이라
//     사진 같은 큰 데이터를 넣으면 앱 실행이 느려진다. 그래서 파일로 따로 저장한다.
//

import Combine   // ObservableObject / @Published 가 들어있는 곳
import SwiftUI

@MainActor
final class SkinStore: ObservableObject {

    /// 지금 배경으로 쓰는 사진. 없으면 nil.
    @Published private(set) var image: UIImage?

    /// 사진을 저장할 파일 위치. 앱 전용 폴더 안이라 다른 앱은 못 본다.
    private var fileURL: URL {
        let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return folder.appendingPathComponent("skin.jpg")
    }

    init() {
        load()
    }

    /// 저장해둔 사진을 불러온다. 앱을 켤 때 한 번 실행된다.
    func load() {
        guard let data = try? Data(contentsOf: fileURL) else {
            image = nil
            return
        }
        image = UIImage(data: data)
    }

    /// 새 사진을 저장한다.
    func save(_ newImage: UIImage) {
        // 원본 그대로 두면 사진 한 장이 수십 MB라 앱이 무거워진다.
        // 화면 배경으로 쓸 만큼만 줄이고 JPEG로 압축한다.
        let resized = newImage.resizedToFit(maxSide: 1200)

        guard let data = resized.jpegData(compressionQuality: 0.8) else { return }
        try? data.write(to: fileURL)

        image = resized
    }

    /// 사진을 지운다.
    func clear() {
        try? FileManager.default.removeItem(at: fileURL)
        image = nil
    }
}

/// '꽉 채우기(scaledToFill)'로 깔린 사진을, focus(-0.5~0.5)만큼 밀었을 때
/// 실제로 몇 픽셀 움직여야 하는지 계산한다.
///
/// focus 0 = 가운데, -0.5 = 한쪽 끝, +0.5 = 반대쪽 끝.
/// 배경 화면과 '위치 맞추기' 화면이 똑같은 계산을 써야 결과가 일치한다.
func skinFillOffset(imageSize: CGSize, frameSize: CGSize,
                    focusX: Double, focusY: Double, zoom: Double) -> CGSize {
    let overflow = skinFillOverflow(imageSize: imageSize, frameSize: frameSize, zoom: zoom)
    return CGSize(width: focusX * overflow.width, height: focusY * overflow.height)
}

/// 사진이 프레임 밖으로 넘치는 픽셀 양 (가로/세로). 확대할수록 커진다.
/// 이 범위 안에서만 사진을 밀 수 있다.
func skinFillOverflow(imageSize: CGSize, frameSize: CGSize, zoom: Double) -> CGSize {
    guard imageSize.width > 0, imageSize.height > 0,
          frameSize.width > 0, frameSize.height > 0 else { return .zero }

    // 프레임에 꽉 채우는 배율 × 사용자가 정한 확대 배율.
    let scale = max(frameSize.width / imageSize.width, frameSize.height / imageSize.height) * zoom
    let filledWidth = imageSize.width * scale
    let filledHeight = imageSize.height * scale

    return CGSize(
        width: max(0, filledWidth - frameSize.width),
        height: max(0, filledHeight - frameSize.height)
    )
}

extension UIImage {
    /// 긴 변이 maxSide를 넘지 않도록 사진을 줄인다. 비율은 그대로 유지.
    func resizedToFit(maxSide: CGFloat) -> UIImage {
        let longest = max(size.width, size.height)
        guard longest > maxSide else { return self }   // 이미 충분히 작으면 그대로

        let ratio = maxSide / longest
        let newSize = CGSize(width: size.width * ratio, height: size.height * ratio)

        return UIGraphicsImageRenderer(size: newSize).image { _ in
            draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}
