//
//  MIMETests.swift
//  BearToolsTests
//

import Foundation
import Testing
import UniformTypeIdentifiers
@testable import BearTools

struct MIMETests {

    /// 字符串字面量会优先走 ExpressibleByStringLiteral（非可选），
    /// 通过变量传入才能调用 failable init?(_:)。
    private func parse(_ string: String) -> MIME? {
        MIME(string)
    }

    // MARK: - 解析与初始化

    @Test func parseBasicTypeAndNormalizeCase() {
        let mime = parse("IMAGE/JPEG")
        #expect(mime?.type == "image")
        #expect(mime?.subtype == "jpeg")
        #expect(mime?.contentType == "image/jpeg")
        #expect(mime?.parameters.isEmpty == true)
    }

    @Test func parseWithParameters() {
        let mime = parse(" text/html ; charset=utf-8 ")
        #expect(mime?.type == "text")
        #expect(mime?.subtype == "html")
        #expect(mime?.parameters["charset"] == "utf-8")
        #expect(mime?.stringValue == "text/html; charset=utf-8")
    }

    @Test func parseInvalidStrings() {
        #expect(parse("") == nil)
        #expect(parse("jpeg") == nil)
        #expect(parse("image/") == nil)
        #expect(parse("/jpeg") == nil)
        #expect(parse("image/jpeg/extra") == nil)
    }

    @Test func initFromTypeAndSubtypeLowercases() {
        let mime = MIME(type: "Application", subtype: "PDF")
        #expect(mime.contentType == "application/pdf")
        #expect(mime.description == "application/pdf")
    }

    @Test func stringLiteralFallsBackToOctetStream() {
        let valid: MIME = "image/png"
        #expect(valid == MIME.png)

        let invalid: MIME = "not-a-mime"
        #expect(invalid == MIME.octetStream)
    }

    // MARK: - HTTP 头

    @Test func httpHeaderRoundTrip() {
        #expect(MIME.fromHttpHeader(contentType: "text/html; charset=utf-8") == MIME.html)
        #expect(MIME.fromHttpHeader(contentType: "  APPLICATION/JSON  ") == MIME.json)
        #expect(MIME.fromHttpHeader(contentType: "invalid") == nil)

        #expect(MIME.html.toHttpHeader() == "text/html")
        #expect(MIME.html.toHttpHeader(charset: "utf-8") == "text/html; charset=utf-8")
        #expect(parse("text/html; charset=gbk")?.toHttpHeader(charset: "utf-8")
                == "text/html; charset=gbk")
    }

    // MARK: - 通配与集合

    @Test func conformsToMIME() {
        #expect(MIME.jpeg.conforms(to: MIME.jpeg))
        #expect(MIME.jpeg.conforms(to: MIME.anyImage))
        #expect(MIME.jpeg.conforms(to: MIME.any))
        #expect(!MIME.jpeg.conforms(to: MIME.pdf))
        #expect(!MIME.jpeg.conforms(to: MIME.anyVideo))
        #expect(MIME.anyImage.conforms(to: MIME.jpeg) == false)
    }

    @Test func setAccepts() {
        let accepted: Set<MIME> = [MIME.jpeg, MIME.png]
        #expect(accepted.accepts(MIME.jpeg))
        #expect(!accepted.accepts(MIME.pdf))

        let images: Set<MIME> = [MIME.anyImage]
        #expect(images.accepts(MIME.png))
        #expect(images.accepts(MIME.webp))
        #expect(!images.accepts(MIME.mp4))
    }

    @Test func setInitFromStringsFiltersInvalid() {
        let set = Set<MIME>(["image/jpeg", "bad", "video/mp4"])
        #expect(set == [MIME.jpeg, MIME.mp4])
    }

    @Test func categoryFlags() {
        #expect(MIME.png.isImage)
        #expect(MIME.mp4.isVideo)
        #expect(MIME.mp3.isAudio)
        #expect(MIME.plainText.isText)
        #expect(MIME.pdf.isApplication)
        #expect(!MIME.png.isVideo)
    }

    // MARK: - Codable

    @Test func codableRoundTrip() throws {
        let original = try #require(parse("text/plain; charset=utf-8"))
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(MIME.self, from: data)
        #expect(decoded == original)
    }

    @Test func decodeInvalidStringThrows() {
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(MIME.self, from: Data("\"invalid\"".utf8))
        }
    }

    @Test func allCasesContainsCommonTypes() {
        #expect(MIME.allCases.count == 20)
        #expect(MIME.allCases.contains(MIME.jpeg))
        #expect(MIME.allCases.contains(MIME.pdf))
        #expect(MIME.allCases.contains(MIME.mp3))
    }

    // MARK: - 扩展名映射

    @Test func extensionMapping() {
        #expect(MIME(ext: "jpg") == MIME.jpeg)
        #expect(MIME(ext: "JPG") == MIME.jpeg) // 扩展名大小写不敏感
        #expect(MIME(ext: "unknown") == nil)
        #expect(MIME.jpeg.toExt() == "jpeg")
        #expect(MIME.plainText.toExt() == "txt")
        #expect(MIME.any.toExt() == nil)
    }

    // MARK: - UTType

    @Test func utTypeConversion() {
        #expect(MIME.jpeg.uti == UTType.jpeg.identifier)
        #expect(MIME(utType: UTType.jpeg) == MIME.jpeg)
        #expect(MIME(utType: UTType.item) == nil)
        #expect(MIME.mime(from: ["com.adobe.pdf", "public.jpeg"]) == MIME.pdf)
        #expect(MIME.mime(from: ["invalid.uti"]) == nil)
    }

    @Test func wildcardUTTypes() {
        #expect(MIME.any.utType == .item)
        #expect(MIME.anyImage.utType == .image)
        #expect(MIME.anyVideo.utType == .movie)
        #expect(MIME.anyAudio.utType == .audio)
        #expect(MIME.anyText.utType == .text)
        #expect(MIME.anyApplication.utType == .data)
        #expect(MIME(type: "unknown", subtype: "*").utType == nil)
        // 通配符不应生成无意义的动态 UTI
        #expect(MIME.anyImage.utType?.isDynamic == false)
        #expect(MIME(type: "application", subtype: "x-unregistered-vendor-type").utType == nil)
    }

    @Test func conformsToUTType() {
        #expect(MIME.jpeg.conforms(to: UTType.image))
        #expect(!MIME.pdf.conforms(to: UTType.image))
        #expect(!MIME.any.conforms(to: UTType.image)) // utType 为 .item，不 conforms(to: .image)
    }
}
