// swift-tools-version: 5.9
import PackageDescription

let objcHeaders = [
    "BTAntiCaptureView.h", "BTBaseModel.h",
    "BTGlobalTools.h", "BTHandwriteView.h"
]
let objcSources = [
    "BTAntiCaptureView.m", "BTBaseModel.m",
    "BTGlobalTools.m", "BTHandwriteView.m"
]
let objcFiles = objcHeaders + objcSources

let package = Package(
    name: "BearTools",
    platforms: [.iOS(.v15), .macOS(.v13)],
    products: [
        .library(name: "BearTools", targets: ["BearTools"])
    ],
    targets: [
        .target(
            name: "BearToolsObjC",
            path: "BearTools",
            exclude: ["BearTools.h"],
            sources: objcSources,
            publicHeadersPath: "."
        ),
        .target(
            name: "BearTools",
            dependencies: ["BearToolsObjC"],
            path: "BearTools",
            exclude: objcFiles + ["BearTools.h"],
            resources: [.process("AppleDeviceMachines.json")]
        ),
        .testTarget(
            name: "BearToolsTests",
            dependencies: ["BearTools"],
            path: "BearToolsTests"
        )
    ]
)
