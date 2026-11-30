//
//  OshiEditing.swift
//  OshiCon
//

import Foundation

/// 推しを保存するときの写真の扱い。
nonisolated enum PhotoChange: Sendable {
    /// 今の写真のまま。
    case keep
    /// 写真を外す。
    case remove
    /// 選んだ写真（PhotosPicker で読んだデータ）に差し替える。`crop` があればその範囲で正方形に切り抜き、無ければ写真全体を取り込む。
    case replace(Data, crop: PhotoCrop? = nil)
}

/// 推しを保存・削除する口。`OshiConStore` が満たす（テストでは失敗させる偽物に差し替える）。
protocol OshiStoring {
    /// 登録している推しの人数（無料で登録できる人数を確かめる）。
    func oshiCount() throws -> Int
    func save(_ oshi: Oshi, now: Date) throws
    func deleteOshi(id: Oshi.ID) throws -> Oshi?
}

extension OshiConStore: OshiStoring {}

/// 推しの保存・削除と、写真の取り込み・削除をまとめて行う。
final class OshiEditing {
    let store: any OshiStoring
    let photos: OshiPhotoLibrary
    /// Plus の着せ替えの設定。推しを削除したら、その推しの背景の写真も消す。nil なら触れない。
    let appearance: AppearanceStore?

    init(store: any OshiStoring, photos: OshiPhotoLibrary = .shared, appearance: AppearanceStore? = nil) {
        self.store = store
        self.photos = photos
        self.appearance = appearance
    }

    /// 推しを保存する。写真を差し替えるときは新しい写真を取り込んでから保存し、使わなくなった写真を消す。
    /// 取り込みに失敗したときは今の写真のまま保存する。保存に失敗したときは取り込んだ写真を消して投げる。
    ///
    /// 新しく登録するときは、無料で登録できる人数（`OshiRegistrationLimit`）を確かめ、達していたら写真も取り込まずに
    /// `OshiRegistrationLimit.Reached` を投げる（登録のシートを開いた後に Plus が切れたときなど。入口の「推しを登録」でも止めている）。
    /// 今いる推しの編集は、上限を超えていても止めない。
    ///
    /// - Parameters:
    ///   - current: 編集中の推し。新しく登録するときは nil。
    ///   - newOshiID: 新しく登録するときの id。画面で一度だけ作って渡す（保存に失敗してやり直したときに、
    ///     別の推しとして重ねて登録しないため）。
    ///   - isPlusUnlocked: Plus が使えるか。既定は false（無料の上限で止める）。
    /// - Returns: 保存した推し。名前が空のときは保存せず nil。
    func save(
        current: Oshi?,
        name: String,
        color: OshiColor,
        photoChange: PhotoChange,
        now: Date,
        newOshiID: Oshi.ID = UUID(),
        isPlusUnlocked: Bool = false
    ) async throws -> Oshi? {
        let normalizedName = InputField.oshiName.normalized(name)
        guard !normalizedName.isEmpty else {
            return nil
        }
        if current == nil,
           try !OshiRegistrationLimit.canRegister(registeredCount: store.oshiCount(), isPlusUnlocked: isPlusUnlocked) {
            throw OshiRegistrationLimit.Reached()
        }
        let currentPhoto = current?.photoFileName
        var importedPhoto: String?
        if case let .replace(data, crop) = photoChange {
            importedPhoto = try? await photos.importPhoto(data, crop: crop)
        }
        let photoFileName: String? = switch photoChange {
        case .keep:
            currentPhoto
        case .remove:
            nil
        case .replace:
            importedPhoto ?? currentPhoto
        }

        var oshi = current ?? Oshi(id: newOshiID, name: normalizedName, color: color)
        oshi.name = normalizedName
        oshi.color = color
        oshi.photoFileName = photoFileName
        do {
            try store.save(oshi, now: now)
        } catch {
            if let importedPhoto {
                photos.delete(fileName: importedPhoto)
            }
            throw error
        }
        if let currentPhoto, currentPhoto != photoFileName {
            photos.delete(fileName: currentPhoto)
        }
        return oshi
    }

    /// 推しを削除する。結び付いた予定と写真も消す。着せ替えのその推しの背景の写真と設定も消す（共通の背景の写真とほかの推しの分は残す）。
    /// 削除に失敗したときは何も消さない。
    func delete(oshiID: Oshi.ID) throws {
        let deleted = try store.deleteOshi(id: oshiID)
        if let photoFileName = deleted?.photoFileName {
            photos.delete(fileName: photoFileName)
        }
        appearance?.removeBackgroundPhoto(for: oshiID)
    }
}
