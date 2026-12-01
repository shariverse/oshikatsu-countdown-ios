//
//  StickerMakerLauncher.swift
//  OshiCon
//

import PhotosUI
import SwiftUI

extension View {
    /// 「作る」で、OS の写真の選択画面を開き、選んだらすぐステッカーを作る画面（`StickerMakerScreen`）を全画面で開く。
    /// `PhotosPicker` は写真ライブラリへのアクセスの許可が要らない（選んだ写真だけを受け取る）。
    /// UI テストでは、起動引数 `-useTestPhoto` で、写真ライブラリの代わりに生成した画像を選ぶ（`LaunchOptions.usesTestPhoto`）。
    /// 保存したら `onSaved`（`place` が true なら、置く画面を開く）。
    func stickerMaker(isPresented: Binding<Bool>, onSaved: @escaping (_ sticker: ShelfSticker, _ place: Bool) -> Void) -> some View {
        modifier(StickerMakerLauncher(isPresented: isPresented, onSaved: onSaved))
    }
}

private struct StickerMakerLauncher: ViewModifier {
    @Binding var isPresented: Bool
    let onSaved: (ShelfSticker, Bool) -> Void

    @State private var isPicking = false
    @State private var selectedItem: PhotosPickerItem?
    @State private var making: Making?

    /// 開いている作る画面の写真。
    struct Making: Identifiable {
        let id = UUID()
        let data: Data
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: isPresented) { _, presented in
                guard presented else {
                    return
                }
                isPresented = false
                if LaunchOptions.usesTestPhoto {
                    making = PhotoCropPreviewImage.pngData().map { Making(data: $0) }
                } else {
                    isPicking = true
                }
            }
            .photosPicker(isPresented: $isPicking, selection: $selectedItem, matching: .images)
            .task(id: selectedItem) {
                guard let selectedItem else {
                    return
                }
                if let data = try? await selectedItem.loadTransferable(type: Data.self) {
                    making = Making(data: data)
                }
                self.selectedItem = nil
            }
            .fullScreenCover(item: $making) { making in
                StickerMakerScreen(photoData: making.data, onSaved: onSaved)
            }
    }
}
