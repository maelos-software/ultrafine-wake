func testDisplays(_ t: inout Runner) {
    for vendor in [0x9E6D, 0x1E6D] as [UInt32] {
        for (model, expected) in [
            (0x5B11, "UltraFine 5K (27MD5KA or 27MD5KB)"),
            (0x5B74, "UltraFine 5K (27MD5KL)"),
            (0x5B10, "UltraFine 4K (22MD4KA)"),
            (0x5B7B, "UltraFine 4K (24MD4KL)"),
        ] as [(UInt32, String)] {
            t.equal(UltraFine.name(vendor: vendor, model: model), expected, "name: \(expected), vendor \(vendor)")
        }
        for model in [0, 0x5B12, 0x7750] as [UInt32] {
            t.equal(UltraFine.name(vendor: vendor, model: model), nil, "name: none for LG model \(model), vendor \(vendor)")
        }
    }
    for vendor in [0, 0x0610, 0x10AC] as [UInt32] {
        t.equal(UltraFine.name(vendor: vendor, model: 0x5B11), nil,
                "name: none for vendor \(vendor) with the model number of an UltraFine")
    }
}
