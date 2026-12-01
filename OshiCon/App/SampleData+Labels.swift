//
//  SampleData+Labels.swift
//  OshiCon
//

import Foundation
import SwiftData

/// 見本のラベル（UI テストと PR のスクリーンショット。起動引数 `-seedSampleLabels`）。
/// App Store 用スクリーンショット（ホームの絞り込み）が変わらないよう、見本を入れるときの既定では入れない。
nonisolated extension SampleData {
    /// 見本のラベルの 1 つ。名前と、付ける推しの役どころ。
    struct LabelSeed: Equatable, Sendable {
        let name: String
        let roles: [Role]
    }

    /// 見本のラベル。並びはラベルの並び。声優の推しは 2 つのラベル（舞台・声優）に付け、アイドルグループとキャラクターの推しには付けない（「ラベルなし」に出る）。
    static func labels(language: Language) -> [LabelSeed] {
        let names = LabelNames.byLanguage[language] ?? .english
        return [
            LabelSeed(name: names.stage, roles: [.voiceActor, .stageActor]),
            LabelSeed(name: names.stream, roles: [.streamer, .singer]),
            LabelSeed(name: names.voice, roles: [.voiceActor])
        ]
    }

    /// 言語ごとの見本のラベルの名前。
    struct LabelNames: Sendable {
        /// 舞台に立つ推し
        let stage: String
        /// 配信・歌の推し
        let stream: String
        /// 声の仕事の推し
        let voice: String

        static let english = Self(stage: "Stage", stream: "Streaming", voice: "Voice acting")

        /// 言語ごとの名前。無い言語は英語にする（`SampleDataTests` で全言語があることを確かめる）。
        static let byLanguage: [Language: Self] = [
            .english: english,
            .japanese: Self(stage: "舞台", stream: "配信", voice: "声優"),
            .simplifiedChinese: Self(stage: "舞台", stream: "直播", voice: "声优"),
            .traditionalChinese: Self(stage: "舞台", stream: "直播", voice: "聲優"),
            .korean: Self(stage: "무대", stream: "방송", voice: "성우"),
            .french: Self(stage: "Scène", stream: "Streaming", voice: "Doublage"),
            .german: Self(stage: "Bühne", stream: "Streaming", voice: "Synchron"),
            .spanish: Self(stage: "Teatro", stream: "Directos", voice: "Doblaje"),
            .brazilianPortuguese: Self(stage: "Teatro", stream: "Lives", voice: "Dublagem"),
            .italian: Self(stage: "Teatro", stream: "Live", voice: "Doppiaggio"),
            .thai: Self(stage: "ละครเวที", stream: "สตรีม", voice: "นักพากย์"),
            .indonesian: Self(stage: "Panggung", stream: "Siaran", voice: "Pengisi suara")
        ]
    }
}

extension SampleData {
    /// 見本のラベルをストアに入れ、役どころの推し（`oshiIDs`）に付ける。保存に失敗したものは飛ばす。
    @MainActor
    static func insertLabels(_ seeds: [LabelSeed], oshiIDs: [Role: Oshi.ID], into context: ModelContext, now: Date) {
        let store = OshiConStore(context: context)
        for (index, seed) in seeds.enumerated() {
            // 作った順に並ぶよう、1 秒ずつずらす
            guard let label = try? store.addLabel(named: seed.name, now: now.addingTimeInterval(Double(index - seeds.count))) else {
                continue
            }
            for oshiID in seed.roles.compactMap({ oshiIDs[$0] }) {
                try? store.attachLabel(id: label.id, toOshi: oshiID)
            }
        }
    }
}
